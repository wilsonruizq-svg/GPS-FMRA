import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../groups/groups_service.dart';
import '../quick_actions/pending_edit_store.dart';
import '../quick_actions/quick_actions_bridge.dart';
import 'named_place_form_dialog.dart';
import 'named_places_service.dart';

/// Editar un lugar ya guardado.
///
/// Usa **el mismo** [showNamedPlaceFormDialog] que «Guarda Ubicacion»
/// (controllers fuera del StatefulBuilder; persistencia después del pop).
/// Sin hacks IME.
Future<NamedPlace?> showEditNamedPlaceDialog({
  required BuildContext context,
  required NamedPlace place,
  NamedPlacesService? places,
  List<FamilyGroup> groups = const [],
}) async {
  final service = places ?? NamedPlacesService();

  FamilyGroup? initialGroup;
  final gid = place.groupId?.trim();
  if (gid != null && gid.isNotEmpty) {
    for (final g in groups) {
      if (g.id == gid) {
        initialGroup = g;
        break;
      }
    }
    initialGroup ??= groups.isNotEmpty ? groups.first : null;
  }

  final form = await showNamedPlaceFormDialog(
    context: context,
    places: service,
    groups: groups,
    initialGroup: initialGroup,
    initialName: place.name,
    initialDescription: PendingEditStore.stripMarker(place.description),
    initialCategoryId: place.categoryId,
    initialShareWithGroup: place.isShared,
    title: AppStrings.placeEditTitle,
    showPhoto: true,
    initialPhotoUrl: place.hasPhoto
        ? service.publicPhotoUrl(place.photoPath, cacheBust: true)
        : null,
    coordinatesText: '${place.lat.toStringAsFixed(5)}, '
        '${place.lon.toStringAsFixed(5)}',
  );
  if (form == null) return null;

  if (form.shareWithGroup &&
      (form.groupId == null || form.groupId!.trim().isEmpty)) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.mapSavePlaceNeedGroup)),
      );
    }
    return null;
  }

  var updated = await service.update(
    id: place.id,
    name: form.name,
    description: form.description,
    categoryId: form.categoryId,
    groupId: form.groupId,
    clearGroup: !form.shareWithGroup,
  );

  final photo = form.photoJpeg;
  if (photo != null && photo.isNotEmpty) {
    try {
      updated = await service.attachPhoto(placeId: updated.id, jpegBytes: photo);
    } catch (_) {
      // Título/grupo ya guardados; foto opcional.
    }
  } else if (form.removePhoto && place.hasPhoto) {
    try {
      updated = await service.removePhoto(placeId: updated.id);
    } catch (_) {
      // Título/grupo ya guardados; foto opcional.
    }
  }

  await _clearPendingDraft(place.id);
  return updated;
}

/// Una captura del widget deja de recordarse en cuanto se guarda su edición.
Future<void> _clearPendingDraft(String placeId) async {
  try {
    final store = PendingEditStore();
    final ids = await store.listIds();
    if (!ids.contains(placeId)) return;
    await store.remove(placeId);
    if (await store.hasPending) return;
    final bridge = QuickActionsBridge.instance;
    await bridge.cancelDraftReminder();
    await bridge.cancelDraftNotification();
  } catch (_) {}
}
