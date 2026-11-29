import 'package:flutter/foundation.dart';

/// Builds de diagnóstico GF-77: líneas filtrables en logcat con `GF77DIAG`.
void gf77Diag(String message) {
  debugPrint('GF77DIAG ${DateTime.now().toIso8601String()} $message');
}
