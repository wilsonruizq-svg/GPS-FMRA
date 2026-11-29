import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../groups/groups_service.dart';
import '../profiles/avatar_compress.dart';
import '../quick_actions/pending_edit_store.dart';
import '../quick_actions/quick_actions_bridge.dart';
import 'named_places_service.dart';

/// Edición de lugar con la misma UI que «Guarda Ubicacion» (mapa).
///
/// v1.2.8: se revirtieron hacks IME globales de 1.2.6/1.2.7 (adjustPan,
/// decorFitsSystemWindows, fullscreen, TextInput.show) porque rompían
/// también «Guarda Ubicacion» en Realme. Este diálogo vuelve al patrón
/// AlertDialog de v1.2.4 (= mismo que guardar en mapa).
Future<NamedPlace?> showEditNamedPlaceDialog({
  required BuildContext context,
  required NamedPlace place,
  NamedPlacesService? places,
  PendingEditStore? store,
  GroupsService? groups,
}) async {
  final service = places ?? NamedPlacesService();
  final pendingStore = store ?? PendingEditStore();
  final groupsService = groups ?? GroupsService();

  final nameCtrl = TextEditingController(text: place.name);
  final descCtrl = TextEditingController(
    text: PendingEditStore.stripMarker(place.description),
  );

  var groupsList = <FamilyGroup>[];
  FamilyGroup? destinationGroup;
  var shareWithGroup =
      place.groupId != null && place.groupId!.trim().isNotEmpty;
  String? selectedCategoryId = place.categoryId;
  var categories = <PlaceCategory>[];
  var categoriesLoaded = false;
  var scheduledCatLoad = false;
  var groupsLoaded = false;
  var saving = false;
  Uint8List? photoBytes;
  Uint8List? existingPhotoBytes;
  var clearExistingPhoto = false;
  final picker = ImagePicker();

  // Precarga foto actual (best-effort).
  unawaited(() async {
    final bytes = await service.downloadPhotoBytes(place);
    if (bytes != null && bytes.isNotEmpty) {
      existingPhotoBytes = bytes;
    }
  }());

  try {
    groupsList = await groupsService.listMyGroups();
  } catch (e) {
    debugPrint('edit place listMyGroups: $e');
  }
  groupsLoaded = true;
  if (shareWithGroup) {
    final gid = place.groupId?.trim();
    destinationGroup = groupsList.cast<FamilyGroup?>().firstWhere(
          (g) => g?.id == gid,
          orElse: () => groupsList.isNotEmpty ? groupsList.first : null,
        );
    if (destinationGroup == null) {
      shareWithGroup = false;
    }
  } else if (groupsList.isNotEmpty) {
    destinationGroup = groupsList.first;
  }

  Future<void> pickPhoto(
    ImageSource source,
    void Function(void Function()) setLocal,
  ) async {
    try {
      final file = await picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 88,
      );
      if (file == null) return;
      final raw = await file.readAsBytes();
      final compressed = AvatarCompress.compress(raw);
      setLocal(() {
        photoBytes = compressed;
        clearExistingPhoto = false;
      });
    } catch (e) {
      debugPrint('edit place photo: $e');
    }
  }

  Future<void> ensureCategories(
    void Function(void Function()) setLocal,
  ) async {
    try {
      final List<PlaceCategory> list;
      if (shareWithGroup) {
        final gid = destinationGroup?.id;
        if (gid == null) {
          setLocal(() {
            categories = const [];
            categoriesLoaded = true;
          });
          return;
        }
        list = await service.listCategories(gid);
      } else {
        list = await service.listPersonalCategories();
      }
      setLocal(() {
        categories = list;
        categoriesLoaded = true;
        if (selectedCategoryId != null &&
            !list.any((c) => c.id == selectedCategoryId)) {
          selectedCategoryId = null;
        }
      });
    } catch (e) {
      debugPrint('edit place categories: $e');
      setLocal(() {
        categories = const [];
        categoriesLoaded = true;
      });
    }
  }

  Future<PlaceCategory?> promptCreateCategory(
    BuildContext hostContext,
  ) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: hostContext,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.groupsCategoryCreateTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: AppStrings.groupsCategoryNameLabel,
            hintText: AppStrings.groupsCategoryNameHint,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              final t = controller.text.trim();
              if (t.isEmpty) return;
              Navigator.pop(ctx, t);
            },
            child: const Text(AppStrings.mapSavePlaceCategoryNew),
          ),
        ],
      ),
    );
    final trimmed = name?.trim() ?? '';
    await Future<void>.delayed(const Duration(milliseconds: 50));
    controller.dispose();
    if (trimmed.isEmpty) return null;
    return service.createCategory(
      groupId: shareWithGroup ? destinationGroup?.id : null,
      name: trimmed,
    );
  }

  final saved = await showDialog<NamedPlace>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setLocal) {
          if (!categoriesLoaded && !scheduledCatLoad) {
            scheduledCatLoad = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              unawaited(ensureCategories(setLocal));
            });
          }

          final scheme = Theme.of(ctx).colorScheme;
          final fieldRadius = BorderRadius.circular(14);
          final pillShape = RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          );

          ButtonStyle pillStyle({required bool primary}) {
            if (primary) {
              return FilledButton.styleFrom(
                shape: pillShape,
                backgroundColor: AppColors.deepBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              );
            }
            return OutlinedButton.styleFrom(
              shape: pillShape,
              foregroundColor: AppColors.deepBlue,
              backgroundColor: Colors.white,
              side: BorderSide(color: scheme.outlineVariant),
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 12,
              ),
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            );
          }

          Widget actionPill({
            required VoidCallback? onPressed,
            required String label,
            IconData? icon,
            bool primary = false,
          }) {
            final child = Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            );
            if (primary) {
              return FilledButton(
                style: pillStyle(primary: true),
                onPressed: onPressed,
                child: child,
              );
            }
            return OutlinedButton(
              style: pillStyle(primary: false),
              onPressed: onPressed,
              child: child,
            );
          }

          InputDecoration fieldDecoration({
            String? hint,
            String? label,
          }) {
            final border = OutlineInputBorder(
              borderRadius: fieldRadius,
              borderSide: BorderSide(
                color: AppColors.signalCyan.withValues(alpha: 0.55),
                width: 1,
              ),
            );
            return InputDecoration(
              isDense: true,
              labelText: label,
              hintText: hint,
              hintStyle: TextStyle(
                color: AppColors.midBlue.withValues(alpha: 0.75),
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
              labelStyle: TextStyle(
                color: AppColors.midBlue.withValues(alpha: 0.9),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 12,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: OutlineInputBorder(
                borderRadius: fieldRadius,
                borderSide: const BorderSide(
                  color: AppColors.signalCyan,
                  width: 1.4,
                ),
              ),
              counterText: '',
            );
          }

          Widget labeledField({
            required TextEditingController controller,
            required String label,
            required String hint,
            int maxLines = 1,
            int? maxLength,
            bool autofocus = false,
          }) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  label,
                  style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.deepBlue,
                      ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: controller,
                  autofocus: autofocus,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: maxLines,
                  maxLength: maxLength,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.deepBlue,
                  ),
                  decoration: fieldDecoration(hint: hint),
                ),
              ],
            );
          }

          final previewBytes = photoBytes ??
              (clearExistingPhoto ? null : existingPhotoBytes);

          return AlertDialog(
            backgroundColor: const Color(0xFFE8EEF4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            actionsPadding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            title: Text(
              AppStrings.mapSavePlaceTitle,
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.deepBlue,
                  ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  labeledField(
                    controller: nameCtrl,
                    label: AppStrings.mapSavePlaceNameLabel,
                    hint: AppStrings.mapSavePlaceNameHint,
                    maxLength: 80,
                    autofocus: true,
                  ),
                  const SizedBox(height: 10),
                  labeledField(
                    controller: descCtrl,
                    label: AppStrings.mapSavePlaceDescLabel,
                    hint: AppStrings.mapSavePlaceDescHint,
                    maxLines: 2,
                    maxLength: 280,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppStrings.mapSavePlacePhoto,
                    style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                        ),
                  ),
                  if (previewBytes != null) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.memory(
                        previewBytes,
                        height: 88,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => setLocal(() {
                          photoBytes = null;
                          clearExistingPhoto = true;
                        }),
                        child: const Text(AppStrings.mapSavePlacePhotoClear),
                      ),
                    ),
                  ] else
                    const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: actionPill(
                          onPressed: () => unawaited(
                            pickPhoto(ImageSource.gallery, setLocal),
                          ),
                          icon: Icons.photo_outlined,
                          label: AppStrings.mapSavePlacePhotoGallery,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: actionPill(
                          onPressed: () => unawaited(
                            pickPhoto(ImageSource.camera, setLocal),
                          ),
                          icon: Icons.photo_camera_outlined,
                          label: AppStrings.mapSavePlacePhotoCamera,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: RadioListTile<bool>(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          contentPadding: EdgeInsets.zero,
                          value: false,
                          groupValue: shareWithGroup,
                          title: const Text(AppStrings.mapSavePlaceOnlyMe),
                          onChanged: saving
                              ? null
                              : (_) {
                                  setLocal(() {
                                    shareWithGroup = false;
                                    selectedCategoryId = null;
                                    categories = const [];
                                    categoriesLoaded = false;
                                    scheduledCatLoad = false;
                                  });
                                  unawaited(ensureCategories(setLocal));
                                },
                        ),
                      ),
                      Expanded(
                        child: RadioListTile<bool>(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          contentPadding: EdgeInsets.zero,
                          value: true,
                          groupValue: shareWithGroup,
                          title: const Text(
                            AppStrings.mapSavePlaceShareGroup,
                          ),
                          onChanged: saving || !groupsLoaded
                              ? null
                              : (_) {
                                  setLocal(() {
                                    shareWithGroup = true;
                                    destinationGroup ??=
                                        groupsList.isNotEmpty
                                            ? groupsList.first
                                            : null;
                                    selectedCategoryId = null;
                                    categories = const [];
                                    categoriesLoaded = false;
                                    scheduledCatLoad = false;
                                  });
                                  unawaited(ensureCategories(setLocal));
                                },
                        ),
                      ),
                    ],
                  ),
                  if (shareWithGroup) ...[
                    const SizedBox(height: 2),
                    if (groupsList.isEmpty)
                      Text(
                        AppStrings.mapNoGroup,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      )
                    else
                      DropdownButtonFormField<FamilyGroup>(
                        key: ValueKey(
                          'edit-group-${destinationGroup?.id ?? 'none'}',
                        ),
                        initialValue: destinationGroup,
                        isDense: true,
                        decoration: fieldDecoration(
                          label: AppStrings.mapSavePlaceGroupLabel,
                        ),
                        items: [
                          for (final g in groupsList)
                            DropdownMenuItem<FamilyGroup>(
                              value: g,
                              child: Text(
                                g.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: saving
                            ? null
                            : (g) {
                                if (g == null) return;
                                setLocal(() {
                                  destinationGroup = g;
                                  selectedCategoryId = null;
                                  categories = const [];
                                  categoriesLoaded = false;
                                  scheduledCatLoad = false;
                                });
                                unawaited(ensureCategories(setLocal));
                              },
                      ),
                  ],
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    key: ValueKey(
                      'edit-cat-${shareWithGroup ? destinationGroup?.id : 'solo'}-'
                      '${selectedCategoryId ?? 'none'}-'
                      '${categories.length}',
                    ),
                    initialValue: selectedCategoryId,
                    isDense: true,
                    decoration: fieldDecoration(
                      label: AppStrings.mapSavePlaceCategoryLabel,
                      hint: AppStrings.mapSavePlaceCategoryHint,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text(AppStrings.mapSavePlaceCategoryNone),
                      ),
                      for (final c in categories)
                        DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text(c.name),
                        ),
                    ],
                    onChanged: saving
                        ? null
                        : (v) => setLocal(() => selectedCategoryId = v),
                  ),
                  if (!categoriesLoaded)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  actionPill(
                    onPressed: saving ||
                            (shareWithGroup && destinationGroup == null)
                        ? null
                        : () async {
                            try {
                              final created =
                                  await promptCreateCategory(ctx);
                              if (created == null || !ctx.mounted) return;
                              setLocal(() {
                                categories = [...categories, created]
                                  ..sort(
                                    (a, b) => a.name.toLowerCase().compareTo(
                                          b.name.toLowerCase(),
                                        ),
                                  );
                                selectedCategoryId = created.id;
                                categoriesLoaded = true;
                              });
                            } catch (e) {
                              if (!ctx.mounted) return;
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text('$e')),
                              );
                            }
                          },
                    icon: Icons.create_new_folder_outlined,
                    label: AppStrings.mapSavePlaceCategoryNew,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${place.lat.toStringAsFixed(5)}, '
                    '${place.lon.toStringAsFixed(5)}',
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: AppColors.midBlue,
                        ),
                  ),
                ],
              ),
            ),
            actions: [
              SizedBox(
                width: double.maxFinite,
                child: Row(
                  children: [
                    Expanded(
                      child: actionPill(
                        onPressed: saving
                            ? null
                            : () => Navigator.of(
                                  ctx,
                                  rootNavigator: true,
                                ).pop(),
                        label: AppStrings.cancel,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: actionPill(
                        onPressed: saving
                            ? null
                            : () async {
                                if (shareWithGroup &&
                                    (destinationGroup == null ||
                                        destinationGroup!.id.isEmpty)) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        AppStrings.mapSavePlaceNeedGroup,
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                setLocal(() => saving = true);
                                try {
                                  final name = nameCtrl.text.trim().isEmpty
                                      ? 'Mi ubicación'
                                      : nameCtrl.text.trim();
                                  var updated = await service.update(
                                    id: place.id,
                                    name: name,
                                    description: descCtrl.text.trim(),
                                    groupId: shareWithGroup
                                        ? destinationGroup?.id
                                        : null,
                                    clearGroup: !shareWithGroup,
                                    categoryId: selectedCategoryId,
                                    clearPendingEdit: true,
                                  );
                                  if (photoBytes != null &&
                                      photoBytes!.isNotEmpty) {
                                    updated = await service.attachPhoto(
                                      placeId: updated.id,
                                      jpegBytes: photoBytes!,
                                    );
                                  }
                                  await pendingStore.remove(place.id);
                                  if (!(await pendingStore.hasPending)) {
                                    await QuickActionsBridge.instance
                                        .cancelDraftReminder();
                                    await QuickActionsBridge.instance
                                        .cancelDraftNotification();
                                  }
                                  if (ctx.mounted) {
                                    Navigator.of(
                                      ctx,
                                      rootNavigator: true,
                                    ).pop(updated);
                                  }
                                } catch (e) {
                                  setLocal(() => saving = false);
                                  if (!ctx.mounted) return;
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text('$e')),
                                  );
                                }
                              },
                        label: saving
                            ? '…'
                            : AppStrings.mapSavePlaceSave,
                        primary: true,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      );
    },
  );

  nameCtrl.dispose();
  descCtrl.dispose();
  return saved;
}
