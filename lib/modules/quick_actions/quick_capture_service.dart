import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../places/named_places_service.dart';
import 'pending_edit_store.dart';
import 'quick_actions_bridge.dart';

class QuickCaptureResult {
  const QuickCaptureResult({
    required this.place,
    required this.lat,
    required this.lon,
  });

  final NamedPlace place;
  final double lat;
  final double lon;
}

/// Captura GPS actual y guarda borrador «Solo yo» para editar después.
class QuickCaptureService {
  QuickCaptureService({
    NamedPlacesService? places,
    PendingEditStore? store,
    QuickActionsBridge? bridge,
  })  : _places = places ?? NamedPlacesService(),
        _store = store ?? PendingEditStore(),
        _bridge = bridge ?? QuickActionsBridge.instance;

  final NamedPlacesService _places;
  final PendingEditStore _store;
  final QuickActionsBridge _bridge;

  Future<QuickCaptureResult> captureAndSaveDraft() async {
    final pos = await _readFix();
    final now = DateTime.now();
    final name = _draftName(now);
    final place = await _places.create(
      name: name,
      lat: pos.latitude,
      lon: pos.longitude,
      groupId: null,
      description: PendingEditStore.draftDescription(now.toUtc()),
    );
    await _store.add(place.id);
    await _bridge.scheduleDraftReminder();
    return QuickCaptureResult(
      place: place,
      lat: pos.latitude,
      lon: pos.longitude,
    );
  }

  Future<Position> _readFix() async {
    final serviceOn = await Geolocator.isLocationServiceEnabled();
    if (!serviceOn) {
      throw StateError('Activa el GPS del teléfono para capturar.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError('Sin permiso de ubicación para capturar.');
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
    } catch (e) {
      debugPrint('QuickCaptureService lastKnown fallback: $e');
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      rethrow;
    }
  }

  String _draftName(DateTime local) {
    final dd = local.day.toString().padLeft(2, '0');
    final mm = local.month.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return 'Captura $dd/$mm $hh:$min';
  }
}
