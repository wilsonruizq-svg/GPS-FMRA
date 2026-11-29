import 'package:shared_preferences/shared_preferences.dart';

/// Marca on-device de capturas rápidas pendientes de editar (sin SQL).
///
/// Los lugares viven en `named_places`; este store guarda los IDs
/// `pending_edit` / draft para recordatorios y la UI de edición.
class PendingEditStore {
  PendingEditStore();

  static const prefsKey = 'gf77_pending_edit_place_ids';
  static const descriptionMarker = '__pending_edit__';

  Future<List<String>> listIds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(prefsKey) ?? const <String>[];
    return raw
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList(growable: false);
  }

  Future<bool> get hasPending async => (await listIds()).isNotEmpty;

  Future<void> add(String placeId) async {
    final id = placeId.trim();
    if (id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final next = {...await listIds(), id}.toList();
    await prefs.setStringList(prefsKey, next);
  }

  Future<void> remove(String placeId) async {
    final id = placeId.trim();
    if (id.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final next = (await listIds()).where((e) => e != id).toList();
    await prefs.setStringList(prefsKey, next);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(prefsKey);
  }

  /// Descripción mínima con marcador (lat/lng/time van en nombre + coords).
  static String draftDescription(DateTime whenUtc) {
    return '$descriptionMarker ${whenUtc.toUtc().toIso8601String()}';
  }

  static bool looksPending(String? description) {
    final d = description?.trim() ?? '';
    return d.startsWith(descriptionMarker);
  }

  static String stripMarker(String? description) {
    final d = description?.trim() ?? '';
    if (!d.startsWith(descriptionMarker)) return d;
    return d.substring(descriptionMarker.length).trim();
  }
}
