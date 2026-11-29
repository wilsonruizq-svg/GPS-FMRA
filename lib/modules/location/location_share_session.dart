import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/diag/gf77_diag.dart';
import '../../core/supabase/supabase_bootstrap.dart';
import 'location_fix_filter.dart';
import 'location_keep_alive.dart';
import 'location_share_service.dart';

/// Publicación GPS al servidor mientras la sesión en [AppShell] está activa.
///
/// GF-65: el stream ya no vive en [MapShellScreen]; cambiar pestaña no detiene
/// los fixes hacia `location_updates` si hay consentimiento ON.
///
/// GF-67: el dropdown del mapa solo elige qué grupo se **muestra** (pines de
/// otros). La propia posición se publica una vez (`location_updates` por
/// user_id) y el consentimiento RLS se activa en **todos** los grupos donde
/// el usuario es miembro (share activo), no solo en el seleccionado.
///
/// GF-76: el loop arranca en [attach] con membresías (no espera al mapa).
/// Sin grupo de UI aún se publica live + historial. Background: pide upgrade
/// a permiso "siempre" cuando el OS lo permite (manifiesto background).
class LocationShareSession {
  LocationShareSession._();

  static final LocationShareSession instance = LocationShareSession._();

  static const _publishHeartbeat = Duration(seconds: 3);
  /// GF-74: cache corto; el timer de consents cubre Grupo W aunque el
  /// dropdown del mapa se quede en el grupo creado (Grupo M).
  static const _consentCacheTtl = Duration(seconds: 20);
  static const _consentRefreshInterval = Duration(seconds: 20);

  final _locationShare = LocationShareService();
  final _fixFilter = const LocationFixFilter();

  /// Último fix propio aceptado (mapa u otros listeners).
  final ValueNotifier<MemberLocation?> selfFix = ValueNotifier(null);

  /// Grupo seleccionado en el mapa (UI / pines ajenos). No bloquea publicación.
  String? _mapGroupId;
  Timer? _publishTimer;
  Timer? _consentTimer;
  StreamSubscription<Position>? _positionSub;
  bool _publishing = false;
  Position? _lastAcceptedFix;
  Position? _lastPublishedFix;
  DateTime? _lastPublishedAt;
  bool? _cachedCanPublish;
  DateTime? _cachedCanPublishAt;
  bool _sessionActive = false;
  bool _bootstrapping = false;

  void attach() {
    _sessionActive = true;
    // GF-76: no esperar a que el mapa llame setActiveGroup.
    unawaited(_bootstrapPublishLoop());
  }

  void detach() {
    _sessionActive = false;
    stopLoop();
    selfFix.value = null;
  }

  /// Marca el grupo del mapa (UI / pines ajenos). No detiene el loop si el
  /// grupo es null: la publicación sigue con membresías (GF-76).
  void setActiveGroup(String? groupId) {
    final id = groupId?.trim();
    final normalized = (id == null || id.isEmpty) ? null : id;
    final changed = _mapGroupId != normalized;
    _mapGroupId = normalized;
    if (!_sessionActive) return;

    if (_positionSub == null) {
      unawaited(_bootstrapPublishLoop());
      return;
    }
    if (changed) {
      _cachedCanPublish = null;
      _cachedCanPublishAt = null;
      unawaited(_refreshAllGroupConsents());
    }
  }

  void onAppResumed() {
    if (!_sessionActive) return;
    _cachedCanPublish = null;
    _cachedCanPublishAt = null;
    if (_positionSub == null) {
      unawaited(_bootstrapPublishLoop());
      return;
    }
    unawaited(LocationKeepAlive.startNativeKeepAlive());
    unawaited(publishFromFix(force: true));
  }

  /// App minimizada / pantalla off: **no** detiene stream ni timers.
  /// Reafirma FGS nativo para que ColorOS no mate el proceso.
  void onAppBackgrounded() {
    if (!_sessionActive) return;
    unawaited(LocationKeepAlive.startNativeKeepAlive());
    if (_positionSub == null) {
      unawaited(_bootstrapPublishLoop());
    }
  }

  /// GF-74: tras crear/unirse a un grupo, refresca consents de **todas**
  /// las membresías (el dropdown del mapa no debe ser el único camino).
  void notifyMembershipsChanged() {
    _cachedCanPublish = null;
    _cachedCanPublishAt = null;
    if (!_sessionActive) return;
    unawaited(_refreshAllGroupConsents());
    if (_positionSub == null) {
      unawaited(_bootstrapPublishLoop());
    } else {
      unawaited(publishFromFix(force: true));
    }
  }

  void stopLoop() {
    _publishTimer?.cancel();
    _publishTimer = null;
    _consentTimer?.cancel();
    _consentTimer = null;
    unawaited(_positionSub?.cancel());
    _positionSub = null;
  }

  /// Arranca stream + heartbeat si hay sesión y (idealmente) membresías.
  Future<void> _bootstrapPublishLoop() async {
    if (!_sessionActive || _bootstrapping) return;
    if (_positionSub != null) {
      unawaited(publishFromFix(force: true));
      return;
    }
    _bootstrapping = true;
    try {
      // Best-effort: activa consents aunque el mapa aún no eligió grupo.
      await _refreshAllGroupConsents();
      if (!_sessionActive) return;
      restartLoop();
    } finally {
      _bootstrapping = false;
    }
  }

  void restartLoop() {
    stopLoop();
    _lastAcceptedFix = null;
    _lastPublishedFix = null;
    _lastPublishedAt = null;
    _cachedCanPublish = null;
    _cachedCanPublishAt = null;

    if (!_sessionActive) return;

    // GF-67/74: consent en todos los grupos con membresía.
    unawaited(_refreshAllGroupConsents());

    unawaited(
      _ensureOsPermission(allowPrompt: true).then((granted) {
        if (!granted || !_sessionActive) return;
        unawaited(LocationKeepAlive.startNativeKeepAlive());
        unawaited(LocationKeepAlive.maybeRequestBatteryExemptionOnce());
        _positionSub = Geolocator.getPositionStream(
          locationSettings: _trackingSettings(),
        ).listen(
          _onPositionFix,
          onError: (_) {},
          cancelOnError: false,
        );
      }),
    );

    unawaited(publishFromFix(force: true));
    _publishTimer = Timer.periodic(_publishHeartbeat, (_) {
      unawaited(publishFromFix(force: true));
    });
    // Independiente del dropdown: mantiene location_consents en Grupo W
    // aunque el mapa del sharer se quede en Grupo M.
    _consentTimer = Timer.periodic(_consentRefreshInterval, (_) {
      unawaited(_refreshAllGroupConsents());
    });
  }

  Future<void> _refreshAllGroupConsents() async {
    try {
      await _locationShare.ensurePublishForAllMemberships();
    } catch (_) {}
  }

  LocationSettings _trackingSettings() {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        // 0: el FGS debe entregar fixes aunque esté quieto (timers Dart
        // a menudo se congelan en background OEM).
        distanceFilter: 0,
        intervalDuration: const Duration(seconds: 3),
        // GF-76: permitir fixes un poco más viejos en background OEM.
        maxUpdateAge: const Duration(seconds: 60),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: LocationKeepAlive.fgsTitle,
          notificationText: LocationKeepAlive.fgsBody,
          notificationChannelName: LocationKeepAlive.fgsChannel,
          notificationIcon: AndroidResource(
            name: 'ic_launcher',
            defType: 'mipmap',
          ),
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return AppleSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
        activityType: ActivityType.otherNavigation,
        pauseLocationUpdatesAutomatically: false,
        allowBackgroundLocationUpdates: true,
        showBackgroundLocationIndicator: false,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 0,
    );
  }

  /// whileInUse o always. Si solo whileInUse, intenta upgrade a always
  /// (requiere ACCESS_BACKGROUND_LOCATION en manifiesto).
  ///
  /// Solo [restartLoop] pide al SO: el diálogo de permisos pausa la Activity,
  /// y desde heartbeat/resume eso se convierte en un bucle pausa→resume.
  Future<bool> _ensureOsPermission({bool allowPrompt = false}) async {
    var permission = await Geolocator.checkPermission();
    if (!allowPrompt) {
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    }
    if (permission == LocationPermission.denied) {
      gf77Diag('session requestPermission (from=denied)');
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.whileInUse) {
      // Segunda petición: en Android 10+ ofrece "Permitir todo el tiempo".
      gf77Diag('session requestPermission (from=whileInUse, upgrade always)');
      try {
        permission = await Geolocator.requestPermission();
      } catch (e) {
        gf77Diag('session requestPermission error $e');
      }
      gf77Diag('session requestPermission result=$permission');
    }
    // Producto: continuous background. whileInUse aún permite FGS, pero
    // always es el objetivo; no bloqueamos publicación si solo whileInUse.
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }

  void _onPositionFix(Position pos) {
    if (!_fixFilter.accept(pos, previous: _lastAcceptedFix)) return;
    _lastAcceptedFix = pos;
    _emitSelf(pos);
    unawaited(publishFromFix(force: false));
  }

  void _emitSelf(Position pos) {
    final uid = _myUid();
    if (uid.isEmpty) return;
    selfFix.value = MemberLocation(
      userId: uid,
      lat: pos.latitude,
      lon: pos.longitude,
      recordedAt: DateTime.now().toUtc(),
      accuracyM: pos.accuracy.isFinite ? pos.accuracy : null,
    );
  }

  String _myUid() =>
      (supabase.auth.currentUser?.id ?? '').trim().toLowerCase();

  Future<bool> _canPublishCached() async {
    final now = DateTime.now().toUtc();
    final cachedAt = _cachedCanPublishAt;
    if (_cachedCanPublish != null &&
        cachedAt != null &&
        now.difference(cachedAt) < _consentCacheTtl) {
      return _cachedCanPublish!;
    }
    try {
      // GF-76: no depende del grupo del mapa; all-memberships basta.
      final allowed = await _locationShare
          .ensurePublishForAllMemberships()
          .timeout(const Duration(seconds: 15), onTimeout: () => false);
      // Fallback: si hay grupo de mapa, intenta al menos ese.
      final ok = allowed ||
          (_mapGroupId != null &&
              await _locationShare
                  .canPublishForGroup(_mapGroupId!)
                  .timeout(const Duration(seconds: 10), onTimeout: () => false));
      _cachedCanPublish = ok;
      _cachedCanPublishAt = now;
      return ok;
    } catch (_) {
      return _cachedCanPublish ?? false;
    }
  }

  Future<void> publishFromFix({required bool force}) async {
    if (_publishing || !_sessionActive) return;

    final granted = await _ensureOsPermission();
    if (!granted) return;

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    Position? pos = _lastAcceptedFix;
    final acceptedAge = pos == null
        ? null
        : DateTime.now().toUtc().difference(
            pos.timestamp.isUtc ? pos.timestamp : pos.timestamp.toUtc(),
          );
    final needsFresh =
        pos == null ||
        (force &&
            (acceptedAge == null || acceptedAge > const Duration(seconds: 15)));

    if (needsFresh) {
      try {
        final fresh = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );
        if (_fixFilter.accept(fresh, previous: _lastAcceptedFix)) {
          pos = fresh;
          _lastAcceptedFix = fresh;
          _emitSelf(fresh);
        }
      } catch (_) {}
    }

    if (pos == null) return;
    if (!_fixFilter.shouldPublish(
      pos,
      lastPublished: _lastPublishedFix,
      lastPublishedAt: _lastPublishedAt,
    )) {
      return;
    }

    final allowed = await _canPublishCached();
    if (!allowed) return;

    _publishing = true;
    try {
      // Un solo upsert por user_id; visibilidad por grupo = location_consents.
      // Historial: insert cliente + trigger SQL (GF-76) con dedupe.
      await _locationShare
          .publishPosition(pos)
          .timeout(const Duration(seconds: 10));
      _lastPublishedFix = pos;
      _lastPublishedAt = DateTime.now().toUtc();
      _emitSelf(pos);
    } catch (_) {
      // El siguiente heartbeat / stream reintenta.
    } finally {
      _publishing = false;
    }
  }
}
