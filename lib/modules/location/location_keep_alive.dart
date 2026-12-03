import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../groups/groups_service.dart';

/// GF-38: keep-alive discreto cuando el OS ya concedió GPS.
///
/// Límites (sin device owner):
/// - GPS sistema OFF → sin fix.
/// - “Forzar detención” en Android mata el proceso → no hay bypass.
/// - No hay UI en Ajustes que delate rastreo.
class LocationKeepAlive {
  LocationKeepAlive._();

  static const _channel = MethodChannel('gps_fmra/keep_alive');
  static const _prefsBatteryAsked = 'gf38_battery_opt_asked_v1';

  /// Notificación FGS / canal (neutro).
  static const fgsTitle = 'GPS-FMRA';
  static const fgsBody = 'En línea';
  static const fgsChannel = 'GPS-FMRA';

  /// Arranca el servicio nativo sticky (además del FGS de Geolocator).
  static Future<void> startNativeKeepAlive() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('startKeepAlive');
    } catch (e) {
      debugPrint('LocationKeepAlive.startNative: $e');
    }
  }

  static Future<void> stopNativeKeepAlive() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('stopKeepAlive');
    } catch (e) {
      debugPrint('LocationKeepAlive.stopNative: $e');
    }
  }

  /// GF-79: una sola vez para **cualquier** usuario (ColorOS mata el FGS
  /// si la batería está restringida). Antes solo admin (GF-38); eso dejaba
  /// a integrantes con pin congelado en segundo plano.
  ///
  /// Sin fila permanente en Ajustes (sigue stealth). No spamea: prefs.
  /// [groups] se conserva por compatibilidad de llamadas; ya no filtra.
  static Future<void> maybeRequestBatteryExemptionOnce({
    GroupsService? groups,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefsBatteryAsked) == true) return;
      await prefs.setBool(_prefsBatteryAsked, true);
      final status = await Permission.ignoreBatteryOptimizations.status;
      if (status.isGranted) return;
      await Permission.ignoreBatteryOptimizations.request();
    } catch (e) {
      debugPrint('LocationKeepAlive.battery: $e');
    }
  }

  /// Desde el botón «Configurar» de la guía GF-79: pide batería aunque el
  /// flag ya se hubiera marcado (p. ej. admin previo), si aún no está granted.
  static Future<void> requestBatteryExemptionFromUser() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsBatteryAsked, true);
      final status = await Permission.ignoreBatteryOptimizations.status;
      if (status.isGranted) return;
      await Permission.ignoreBatteryOptimizations.request();
    } catch (e) {
      debugPrint('LocationKeepAlive.batteryUser: $e');
    }
  }
}
