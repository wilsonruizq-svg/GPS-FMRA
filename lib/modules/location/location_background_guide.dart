import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/app_strings.dart';
import 'location_keep_alive.dart';
import 'location_share_session.dart';

/// GF-79: guía **única** para «Permitir siempre» + batería sin restricciones.
///
/// Nunca se llama desde heartbeat / `publishFromFix`. Solo desde UI
/// ([AppShell]) o el botón del diálogo — así no vuelve el bucle de
/// permiso de v1.2.6.
class LocationBackgroundGuide {
  LocationBackgroundGuide._();

  static const _prefsGuided = 'gf79_bg_location_guided_v1';

  static bool _dialogVisible = false;

  /// True si Android tiene whileInUse (no always) y aún no se guió.
  static Future<bool> needsGuide() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefsGuided) == true) return false;
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markGuided() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsGuided, true);
    } catch (_) {}
  }

  /// Pedido **solo** tras tocar «Configurar» en el diálogo.
  /// Marca prefs antes de cualquier UI del SO para no reentrar en bucle.
  static Future<void> applyFromUserAction() async {
    await markGuided();
    if (defaultTargetPlatform != TargetPlatform.android) return;

    try {
      var status = await Permission.locationAlways.status;
      if (!status.isGranted) {
        status = await Permission.locationAlways.request();
      }
      if (!status.isGranted) {
        await openAppSettings();
      }
    } catch (e) {
      debugPrint('LocationBackgroundGuide.always: $e');
      try {
        await openAppSettings();
      } catch (_) {}
    }

    await LocationKeepAlive.requestBatteryExemptionFromUser();
    await LocationKeepAlive.startNativeKeepAlive();
    LocationShareSession.instance.restartLoop();
  }

  /// Diálogo ES una vez. [context] debe ser el de [AppShell] montado.
  static Future<void> maybeShow(BuildContext context) async {
    if (!context.mounted || _dialogVisible) return;
    if (!await needsGuide()) return;
    if (!context.mounted) return;

    _dialogVisible = true;
    try {
      final action = await showDialog<_GuideAction>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          return AlertDialog(
            title: const Text(AppStrings.bgLocationGuideTitle),
            content: const Text(AppStrings.bgLocationGuideBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(_GuideAction.later),
                child: const Text(AppStrings.bgLocationGuideLater),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(_GuideAction.configure),
                child: const Text(AppStrings.bgLocationGuideConfigure),
              ),
            ],
          );
        },
      );

      if (action == _GuideAction.configure) {
        await applyFromUserAction();
      } else {
        // «Ahora no»: no insistir en cada resume.
        await markGuided();
      }
    } finally {
      _dialogVisible = false;
    }
  }
}

enum _GuideAction { later, configure }
