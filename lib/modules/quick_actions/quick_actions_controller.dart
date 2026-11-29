import 'package:flutter/foundation.dart';

/// Bus in-app: widget/atajo → AppShell / Mapa (mismo patrón que [MapPlaceFocus]).
enum QuickActionKind { sos, capture, editDraft }

class QuickActionRequest {
  const QuickActionRequest(this.kind, {this.placeId});

  final QuickActionKind kind;
  final String? placeId;
}

abstract final class QuickActionsController {
  static QuickActionRequest? _pending;
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void request(QuickActionRequest value) {
    _pending = value;
    revision.value++;
  }

  static void requestSos() => request(const QuickActionRequest(QuickActionKind.sos));

  static void requestCapture() =>
      request(const QuickActionRequest(QuickActionKind.capture));

  static void requestEditDraft({String? placeId}) => request(
        QuickActionRequest(QuickActionKind.editDraft, placeId: placeId),
      );

  static bool get hasPending => _pending != null;

  static QuickActionRequest? take() {
    final v = _pending;
    _pending = null;
    return v;
  }

  /// Consume solo si el pendiente es [kind]; deja otros kinds intactos.
  static QuickActionRequest? takeIf(QuickActionKind kind) {
    final v = _pending;
    if (v == null || v.kind != kind) return null;
    _pending = null;
    return v;
  }

  static QuickActionKind? parseKind(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'sos':
      case 'emergency':
        return QuickActionKind.sos;
      case 'capture':
      case 'captura':
      case 'guardar':
      case 'place':
        return QuickActionKind.capture;
      case 'edit_draft':
      case 'edit':
      case 'draft':
        return QuickActionKind.editDraft;
      default:
        return null;
    }
  }
}
