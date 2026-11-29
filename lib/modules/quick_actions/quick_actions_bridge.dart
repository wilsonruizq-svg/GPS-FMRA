import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Canal nativo: widget / atajos → Flutter + AlarmManager TTS.
class QuickActionsBridge {
  QuickActionsBridge._();
  static final QuickActionsBridge instance = QuickActionsBridge._();

  static const _channel = MethodChannel('gps_fmra/quick_actions');

  final _actionCtrl = StreamController<String>.broadcast();
  bool _listening = false;

  Stream<String> get actions => _actionCtrl.stream;

  void ensureListening() {
    if (_listening || kIsWeb) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onQuickAction') {
        final raw = '${call.arguments ?? ''}'.trim().toLowerCase();
        if (raw.isNotEmpty) _actionCtrl.add(raw);
      }
    });
  }

  Future<String?> takePendingAction() async {
    if (kIsWeb) return null;
    ensureListening();
    try {
      final raw = await _channel.invokeMethod<String>('getPendingQuickAction');
      final action = raw?.trim().toLowerCase();
      if (action == null || action.isEmpty) return null;
      return action;
    } catch (e) {
      debugPrint('QuickActionsBridge.takePendingAction: $e');
      return null;
    }
  }

  Future<void> scheduleDraftReminder({int? delayMs}) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('scheduleDraftReminder', {
        if (delayMs != null) 'delayMs': delayMs,
      });
    } catch (e) {
      debugPrint('QuickActionsBridge.scheduleDraftReminder: $e');
    }
  }

  Future<void> cancelDraftReminder() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('cancelDraftReminder');
    } catch (e) {
      debugPrint('QuickActionsBridge.cancelDraftReminder: $e');
    }
  }

  Future<void> speakDraftReminder({
    String text = 'Tienes una ubicación por editar',
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('speakDraftReminder', {'text': text});
    } catch (e) {
      debugPrint('QuickActionsBridge.speakDraftReminder: $e');
    }
  }

  /// Notificación inmediata tras Captura (tocar abre edición).
  Future<void> showDraftSavedNotification({
    String title = 'Ubicación guardada',
    String body = 'Toca para editar el nombre y el detalle',
  }) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('showDraftSavedNotification', {
        'title': title,
        'body': body,
      });
    } catch (e) {
      debugPrint('QuickActionsBridge.showDraftSavedNotification: $e');
    }
  }

  Future<void> cancelDraftNotification() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('cancelDraftNotification');
    } catch (e) {
      debugPrint('QuickActionsBridge.cancelDraftNotification: $e');
    }
  }

  /// Tras Captura en widget: regresa al escritorio (conducir sin distracción).
  Future<void> moveTaskToBack() async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('moveTaskToBack');
    } catch (e) {
      debugPrint('QuickActionsBridge.moveTaskToBack: $e');
    }
  }

  /// `pan` | `resize` — Realme: adjustPan evita que el IME se cierre al editar.
  Future<void> setSoftInputMode(String mode) async {
    if (kIsWeb) return;
    try {
      await _channel.invokeMethod<void>('setSoftInputMode', {'mode': mode});
    } catch (e) {
      debugPrint('QuickActionsBridge.setSoftInputMode: $e');
    }
  }
}
