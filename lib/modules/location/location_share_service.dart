import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/supabase/supabase_bootstrap.dart';
import '../groups/groups_service.dart';
import 'consent_service.dart';

/// Última ubicación conocida de un miembro (fila en `location_updates`).
class MemberLocation {
  const MemberLocation({
    required this.userId,
    required this.lat,
    required this.lon,
    required this.recordedAt,
    this.accuracyM,
  });

  final String userId;
  final double lat;
  final double lon;
  final DateTime recordedAt;
  final double? accuracyM;

  factory MemberLocation.fromMap(Map<String, dynamic> map) {
    return MemberLocation(
      userId: map['user_id'] as String,
      lat: (map['lat'] as num).toDouble(),
      lon: (map['lon'] as num).toDouble(),
      accuracyM: (map['accuracy_m'] as num?)?.toDouble(),
      recordedAt: DateTime.parse(map['recorded_at'] as String).toUtc(),
    );
  }
}

/// Punto de historial (tabla `location_history`).
class HistoryPoint {
  const HistoryPoint({
    required this.id,
    required this.userId,
    required this.lat,
    required this.lon,
    required this.recordedAt,
    this.accuracyM,
    this.displayName,
  });

  final String id;
  final String userId;
  final double lat;
  final double lon;
  final DateTime recordedAt;
  final double? accuracyM;
  final String? displayName;

  factory HistoryPoint.fromMap(Map<String, dynamic> map) {
    return HistoryPoint(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      lat: (map['lat'] as num).toDouble(),
      lon: (map['lon'] as num).toDouble(),
      accuracyM: (map['accuracy_m'] as num?)?.toDouble(),
      recordedAt: DateTime.parse(map['recorded_at'] as String).toUtc(),
      displayName: map['display_name'] as String?,
    );
  }

  String get label {
    final n = displayName?.trim();
    if (n != null && n.isNotEmpty) return n;
    return 'Integrante';
  }
}

/// Publica GPS propio (con consentimiento) y lee ubicaciones visibles vía RLS/RPC.
class LocationShareService {
  LocationShareService({
    this._client,
    ConsentService? consent,
  }) : _consent = consent ?? ConsentService();

  final SupabaseClient? _client;
  final ConsentService _consent;

  SupabaseClient get _sb => _client ?? supabase;

  /// GF-18/GF-76: historial — intervalo base 5 min; movimiento grande antes.
  static const historyMinInterval = Duration(minutes: 5);
  /// Tras el intervalo, omitir si casi no se movió (~8 m).
  static const historyStaticMaxMeters = 8.0;
  /// Dentro del intervalo: igual grabar si viajó ≥ esto (trayecto).
  static const historySignificantMoveMeters = 50.0;

  static DateTime? _lastHistoryAtUtc;
  static double? _lastHistoryLat;
  static double? _lastHistoryLon;

  String get _uid {
    final id = _sb.auth.currentUser?.id;
    if (id == null) throw StateError('No hay sesión activa.');
    return id;
  }

  /// Distancia aproximada en metros (haversine).
  static double historyDistanceMeters({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }

  /// true si conviene append a `location_history`.
  ///
  /// Reglas GF-76:
  /// - Primer punto de sesión → sí.
  /// - Movimiento ≥ [historySignificantMoveMeters] → sí (aunque < 5 min).
  /// - Tras ≥ 5 min → sí solo si se movió > [historyStaticMaxMeters].
  static bool shouldAppendHistorySample({
    required double lat,
    required double lon,
    DateTime? nowUtc,
  }) {
    final now = nowUtc ?? DateTime.now().toUtc();
    final lastAt = _lastHistoryAtUtc;
    final lastLat = _lastHistoryLat;
    final lastLon = _lastHistoryLon;
    if (lastAt == null || lastLat == null || lastLon == null) {
      return true;
    }
    final meters = historyDistanceMeters(
      lat1: lastLat,
      lon1: lastLon,
      lat2: lat,
      lon2: lon,
    );
    if (meters >= historySignificantMoveMeters) {
      return true;
    }
    if (now.difference(lastAt) < historyMinInterval) {
      return false;
    }
    return meters > historyStaticMaxMeters;
  }

  /// Solo tests: limpia el throttle en memoria de la sesión.
  @visibleForTesting
  static void resetHistorySampleMemoryForTest() {
    _lastHistoryAtUtc = null;
    _lastHistoryLat = null;
    _lastHistoryLon = null;
  }

  /// Solo tests: fija el último punto de historial en memoria.
  @visibleForTesting
  static void rememberHistorySampleForTest({
    required double lat,
    required double lon,
    required DateTime atUtc,
  }) {
    _rememberHistorySample(lat: lat, lon: lon, atUtc: atUtc);
  }

  static void _rememberHistorySample({
    required double lat,
    required double lon,
    required DateTime atUtc,
  }) {
    _lastHistoryAtUtc = atUtc;
    _lastHistoryLat = lat;
    _lastHistoryLon = lon;
  }

  /// True si puede publicar: sin pausa global en Ajustes.
  /// GF-67/GF-74: activa consentimiento en **todos** los grupos con membresía
  /// activa (creados y unidos), no solo el del dropdown del mapa.
  /// Sin wizard (GF-38). Un fallo en un grupo no bloquea los demás.
  Future<bool> ensurePublishForAllMemberships({
    GroupsService? groups,
  }) async {
    final paused = await _consent.isGloballyPaused();
    if (paused) return false;

    final ids = await _activeMembershipGroupIds(groups: groups);
    if (ids.isEmpty) return false;

    try {
      await _consent.acceptForAllMyGroups(ids);
    } catch (_) {
      // Best-effort: acceptForAllMyGroups ya aísla por grupo.
    }
    // Publicar live sigue OK (1 fila / user_id); la visibilidad peer depende
    // de location_consents que acabamos de intentar activar en todos.
    return true;
  }

  /// IDs de grupos con membresía activa (fuente primaria: memberships).
  /// Fallback a [GroupsService.listMyGroups] si el select directo falla.
  Future<List<String>> _activeMembershipGroupIds({
    GroupsService? groups,
  }) async {
    try {
      final memberships = await _sb
          .from('group_memberships')
          .select('group_id')
          .eq('user_id', _uid)
          .eq('status', 'active');
      final ids = (memberships as List)
          .map((e) => ((e as Map)['group_id'] as String?)?.trim() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
      if (ids.isNotEmpty) return ids;
    } catch (_) {
      // Fallback abajo.
    }
    try {
      final list = await (groups ?? GroupsService()).listMyGroups();
      return list.map((g) => g.id).where((id) => id.trim().isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  /// True si puede publicar. Asegura consent del [groupId] y, GF-67/74, de
  /// todos los demás grupos con membresía (RLS peers / `can_view_location`).
  Future<bool> canPublishForGroup(String groupId) async {
    final ok = await ensurePublishForAllMemberships();
    if (ok) return true;
    // Fallback: al menos el grupo pedido (p. ej. memberships vacío por red).
    final paused = await _consent.isGloballyPaused();
    if (paused) return false;
    try {
      await _consent.acceptShareWithGroup(groupId);
    } catch (_) {}
    return true;
  }

  /// Upsert de la ubicación actual (si Ajustes no tiene pausa global).
  /// También intenta append a `location_history` (best-effort; no tumba el live).
  /// GF-18: máx. 1 punto / 5 min y skip si coords ≈ último historial.
  /// GF-80: insert por grupo (no batch) + fallback legacy sin `group_id` si
  /// el SQL group_scope aún no está APPLY; errores ya no se tragan en silencio
  /// (debugPrint). El mapa en vivo sigue OK si falla el historial.
  Future<void> publishPosition(Position pos) async {
    final now = DateTime.now().toUtc();
    final payload = {
      'user_id': _uid,
      'lat': pos.latitude,
      'lon': pos.longitude,
      'accuracy_m': pos.accuracy.isFinite ? pos.accuracy : null,
      'recorded_at': now.toIso8601String(),
      'is_mocked': pos.isMocked,
    };
    await _sb.from('location_updates').upsert(
      payload,
      onConflict: 'user_id',
    );

    if (!shouldAppendHistorySample(
      lat: pos.latitude,
      lon: pos.longitude,
      nowUtc: now,
    )) {
      return;
    }

    final wrote = await _appendHistorySamples(pos, now);
    if (wrote) {
      _rememberHistorySample(
        lat: pos.latitude,
        lon: pos.longitude,
        atUtc: now,
      );
    }
  }

  /// Escribe filas de historial. True si al menos una insertó.
  Future<bool> _appendHistorySamples(Position pos, DateTime nowUtc) async {
    final accuracy = pos.accuracy.isFinite ? pos.accuracy : null;
    final recordedAt = nowUtc.toIso8601String();
    final base = <String, dynamic>{
      'user_id': _uid,
      'lat': pos.latitude,
      'lon': pos.longitude,
      'accuracy_m': accuracy,
      'recorded_at': recordedAt,
    };

    final groupIds = await _activeMembershipGroupIds();
    var anyOk = false;

    if (groupIds.isNotEmpty) {
      for (final gid in groupIds) {
        try {
          await _sb.from('location_history').insert({
            ...base,
            'group_id': gid,
          });
          anyOk = true;
        } catch (e) {
          debugPrint('location_history insert group=$gid: $e');
        }
      }
      if (anyOk) return true;
    }

    // Legacy / sin membresías resueltas / columna group_id ausente:
    // una fila global para no dejar el historial vacío mientras Wilson APPLY.
    try {
      await _sb.from('location_history').insert(base);
      return true;
    } catch (e) {
      debugPrint('location_history insert legacy: $e');
      return false;
    }
  }

  /// Ventana de consulta historial (GF-80): últimos 5 días en UI/RPC.
  /// El almacenamiento en tabla no se purga (largo plazo).
  static const historyQueryHours = 5 * 24; // 120
  static const historyQueryLimit = 2000;
  static const historyQueryHoursMax = 5 * 24; // 120
  static const historyQueryLimitMax = 5000;

  /// Historial reciente **propio** (auth.uid) del grupo.
  Future<List<HistoryPoint>> fetchOwnHistory({
    required String groupId,
    int hours = historyQueryHours,
    int limit = historyQueryLimit,
  }) async {
    final uid = _uid;
    return fetchMemberHistory(
      groupId: groupId,
      userId: uid,
      hours: hours,
      limit: limit,
      forceOwnOnlyFallback: true,
    );
  }

  /// Historial de un integrante. Admin: cualquiera del grupo.
  /// Miembro: solo [userId] == auth.uid() (RPC rechaza el resto).
  Future<List<HistoryPoint>> fetchMemberHistory({
    required String groupId,
    required String userId,
    int hours = historyQueryHours,
    int limit = historyQueryLimit,
    bool forceOwnOnlyFallback = false,
  }) async {
    final uid = _uid;
    final target = userId.trim();
    if (target.isEmpty) return const [];

    try {
      final rows = await _sb.rpc(
        'list_member_location_history',
        params: {
          'p_group_id': groupId,
          'p_user_id': target,
          'p_hours': hours,
          'p_limit': limit,
        },
      );
      return _mapHistoryRows(rows, onlyUserId: target);
    } catch (_) {
      // Sin APPLY admin: solo propio (own-only).
      if (forceOwnOnlyFallback ||
          target.trim().toLowerCase() == uid.trim().toLowerCase()) {
        try {
          final rows = await _sb.rpc(
            'list_own_location_history',
            params: {
              'p_group_id': groupId,
              'p_hours': hours,
              'p_limit': limit,
            },
          );
          return _mapHistoryRows(rows, onlyUserId: uid);
        } catch (_) {
          try {
            final rows = await _sb.rpc(
              'list_group_location_history',
              params: {
                'p_group_id': groupId,
                'p_hours': hours,
                'p_limit': limit,
              },
            );
            return _mapHistoryRows(rows, onlyUserId: uid);
          } catch (_) {
            return _fetchOwnHistoryDirect(
              groupId: groupId,
              hours: hours,
              limit: limit,
            );
          }
        }
      }
      rethrow;
    }
  }

  /// @deprecated Usar [fetchOwnHistory] / [fetchMemberHistory].
  Future<List<HistoryPoint>> fetchGroupHistory({
    required String groupId,
    int hours = historyQueryHours,
    int limit = historyQueryLimit,
  }) =>
      fetchOwnHistory(groupId: groupId, hours: hours, limit: limit);

  Future<List<HistoryPoint>> _fetchOwnHistoryDirect({
    required String groupId,
    required int hours,
    required int limit,
  }) async {
    final uid = _uid;
    final since = DateTime.now().toUtc().subtract(
          Duration(hours: hours.clamp(1, historyQueryHoursMax)),
        );
    final lim = limit.clamp(1, historyQueryLimitMax);

    Future<List<HistoryPoint>> run({required bool filterGroup}) async {
      var query = _sb
          .from('location_history')
          .select('id, user_id, lat, lon, accuracy_m, recorded_at')
          .eq('user_id', uid)
          .gte('recorded_at', since.toIso8601String());
      if (filterGroup && groupId.isNotEmpty) {
        query = query.eq('group_id', groupId);
      }
      final rows = await query.order('recorded_at', ascending: false).limit(lim);
      return _mapHistoryRows(rows, onlyUserId: uid);
    }

    try {
      // Prefer scoped; si la columna/RPC group_id no está APPLY, cae a legacy.
      if (groupId.isNotEmpty) {
        try {
          return await run(filterGroup: true);
        } catch (e) {
          debugPrint('history direct group filter: $e');
        }
      }
      return await run(filterGroup: false);
    } catch (e) {
      debugPrint('history direct: $e');
      return const [];
    }
  }

  List<HistoryPoint> _mapHistoryRows(
    dynamic rows, {
    required String onlyUserId,
  }) {
    if (rows is! List) return const [];
    final mine = onlyUserId.trim().toLowerCase();
    return rows
        .map(
          (e) => HistoryPoint.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .where((p) => p.userId.trim().toLowerCase() == mine)
        .toList();
  }

  /// Ubicaciones visibles del grupo (RPC `list_group_locations`).
  /// Fallback a SELECT directo filtrado por [memberIds] si el RPC aún no
  /// está aplicado en el proyecto.
  Future<List<MemberLocation>> fetchGroupLocations({
    required String groupId,
    required List<String> memberIds,
  }) async {
    try {
      final rows = await _sb.rpc(
        'list_group_locations',
        params: {'p_group_id': groupId},
      );
      return _mapRows(rows);
    } catch (_) {
      return fetchVisibleLocations(memberIds);
    }
  }

  /// Carga ubicaciones de los [userIds] visibles. RLS + `can_view_location`
  /// ocultan a quienes no tienen consentimiento activo.
  Future<List<MemberLocation>> fetchVisibleLocations(
    List<String> userIds,
  ) async {
    if (userIds.isEmpty) return const [];

    final rows = await _sb
        .from('location_updates')
        .select('user_id, lat, lon, accuracy_m, recorded_at')
        .inFilter('user_id', userIds);

    return _mapRows(rows);
  }

  List<MemberLocation> _mapRows(dynamic rows) {
    if (rows is! List) return const [];
    return rows
        .map(
          (e) => MemberLocation.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  /// Suscripción Realtime a `location_updates` (RLS aplica a los eventos).
  /// Devuelve el canal; el caller debe `unsubscribe` / `removeChannel`.
  RealtimeChannel subscribeLocationUpdates({
    required void Function(MemberLocation location) onChange,
    required void Function(String userId) onDelete,
  }) {
    final channel = _sb.channel(
      'location_updates_${_uid}_${DateTime.now().millisecondsSinceEpoch}',
    );

    channel.onPostgresChanges(
      event: PostgresChangeEvent.insert,
      schema: 'public',
      table: 'location_updates',
      callback: (payload) {
        final loc = _fromPayload(payload.newRecord);
        if (loc != null) onChange(loc);
      },
    );
    channel.onPostgresChanges(
      event: PostgresChangeEvent.update,
      schema: 'public',
      table: 'location_updates',
      callback: (payload) {
        final loc = _fromPayload(payload.newRecord);
        if (loc != null) onChange(loc);
      },
    );
    channel.onPostgresChanges(
      event: PostgresChangeEvent.delete,
      schema: 'public',
      table: 'location_updates',
      callback: (payload) {
        final id = payload.oldRecord['user_id'] as String?;
        if (id != null) onDelete(id);
      },
    );

    channel.subscribe();
    return channel;
  }

  MemberLocation? _fromPayload(Map<String, dynamic> record) {
    if (record.isEmpty || record['user_id'] == null) return null;
    try {
      return MemberLocation.fromMap(record);
    } catch (_) {
      return null;
    }
  }
}
