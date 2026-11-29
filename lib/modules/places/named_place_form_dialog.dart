import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../groups/groups_service.dart';
import '../profiles/avatar_compress.dart';
import 'named_places_service.dart';

/// Resultado del diálogo Guarda / Editar ubicación (misma UI).
class NamedPlaceFormResult {
  const NamedPlaceFormResult({
    required this.name,
    required this.description,
    required this.shareWithGroup,
    this.groupId,
    this.categoryId,
    this.photoJpeg,
    this.removePhoto = false,
  });

  final String name;
  final String description;
  final bool shareWithGroup;
  final String? groupId;
  final String? categoryId;
  final Uint8List? photoJpeg;

  /// Edición: el usuario quitó la foto ya guardada (y no eligió otra).
  final bool removePhoto;
}

Future<void> _waitFrames(int count) async {
  for (var i = 0; i < count; i++) {
    final done = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!done.isCompleted) done.complete();
    });
    WidgetsBinding.instance.scheduleFrame();
    await done.future;
  }
}

Future<void> _waitAfterDialogClosed() async {
  await _waitFrames(3);
  await Future<void>.delayed(const Duration(milliseconds: 80));
  await _waitFrames(1);
}

/// Diálogo único de «Guarda Ubicacion» / edición.
///
/// Controllers fuera del [StatefulBuilder]; el guardado lo hace el caller
/// **después** de cerrar (pop `'save'`). Sin hacks IME.
Future<NamedPlaceFormResult?> showNamedPlaceFormDialog({
  required BuildContext context,
  required List<FamilyGroup> groups,
  NamedPlacesService? places,
  FamilyGroup? initialGroup,
  String? initialName,
  String? initialDescription,
  String? initialCategoryId,
  bool? initialShareWithGroup,
  String title = AppStrings.mapSavePlaceTitle,
  bool showPhoto = true,
  String? initialPhotoUrl,
  String? coordinatesText,
}) async {
  final service = places ?? NamedPlacesService();
  final nameText = initialName?.trim();
  final nameController = TextEditingController(
    text: nameText != null && nameText.isNotEmpty ? nameText : '',
  );
  final descController = TextEditingController(
    text: initialDescription ?? '',
  );

  FamilyGroup? destinationGroup = initialGroup;
  if (destinationGroup == null && groups.isNotEmpty) {
    destinationGroup = groups.first;
  } else if (destinationGroup != null && groups.isNotEmpty) {
    FamilyGroup? match;
    for (final g in groups) {
      if (g.id == destinationGroup.id) {
        match = g;
        break;
      }
    }
    destinationGroup = match ?? groups.first;
  }

  var shareWithGroup =
      initialShareWithGroup ?? (destinationGroup != null);
  if (initialShareWithGroup == false) {
    shareWithGroup = false;
  }

  Uint8List? photoBytes;
  final existingPhotoUrl =
      (initialPhotoUrl != null && initialPhotoUrl.trim().isNotEmpty)
          ? initialPhotoUrl.trim()
          : null;
  var removeExistingPhoto = false;
  String? selectedCategoryId = initialCategoryId;
  List<PlaceCategory> categories = const [];
  var categoriesLoaded = false;
  final picker = ImagePicker();
  var scheduledCatLoad = false;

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
      setLocal(() => photoBytes = compressed);
    } catch (e) {
      debugPrint('place photo pick: $e');
    }
  }

  Future<void> ensureCategories(
    void Function(void Function()) setLocal,
  ) async {
    if (categoriesLoaded) return;
    try {
      final List<PlaceCategory> list;
      if (shareWithGroup) {
        final groupIdForCats = destinationGroup?.id;
        if (groupIdForCats == null) {
          setLocal(() => categoriesLoaded = true);
          return;
        }
        list = await service.listCategories(groupIdForCats);
      } else {
        list = await service.listPersonalCategories();
      }
      setLocal(() {
        categories = list;
        categoriesLoaded = true;
        final sel = selectedCategoryId;
        if (sel != null && !list.any((c) => c.id == sel)) {
          selectedCategoryId = null;
        }
      });
    } catch (e) {
      debugPrint('load place categories: $e');
      setLocal(() => categoriesLoaded = true);
    }
  }

  void selectDestinationGroup(
    FamilyGroup? group,
    void Function(void Function()) setLocal,
  ) {
    if (group == null) return;
    setLocal(() {
      destinationGroup = group;
      selectedCategoryId = null;
      categories = const [];
      categoriesLoaded = false;
      scheduledCatLoad = false;
    });
    unawaited(ensureCategories(setLocal));
  }

  Future<PlaceCategory?> promptCreateCategory({String? groupId}) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.groupsCategoryCreateTitle),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: AppStrings.groupsCategoryNameLabel,
            hintText: AppStrings.groupsCategoryNameHint,
          ),
          maxLength: 40,
          onSubmitted: (v) {
            final t = v.trim();
            if (t.isNotEmpty) {
              Navigator.of(ctx, rootNavigator: true).pop(t);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () {
              final t = controller.text.trim();
              if (t.isEmpty) return;
              Navigator.of(ctx, rootNavigator: true).pop(t);
            },
            child: const Text(AppStrings.mapSavePlaceCategoryNew),
          ),
        ],
      ),
    );

    final trimmed = name?.trim() ?? '';
    await _waitAfterDialogClosed();
    controller.dispose();
    if (trimmed.isEmpty) return null;

    try {
      return await service.createCategory(groupId: groupId, name: trimmed);
    } catch (e) {
      debugPrint('create place category: $e');
      return null;
    }
  }

  final action = await showDialog<String>(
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
            final child = icon == null
                ? Text(label)
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 18),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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

          return AlertDialog(
            backgroundColor: const Color(0xFFE8EEF4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            actionsPadding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            title: Text(
              title,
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
                    controller: nameController,
                    label: AppStrings.mapSavePlaceNameLabel,
                    hint: AppStrings.mapSavePlaceNameHint,
                    maxLength: 80,
                    autofocus: true,
                  ),
                  const SizedBox(height: 10),
                  labeledField(
                    controller: descController,
                    label: AppStrings.mapSavePlaceDescLabel,
                    hint: AppStrings.mapSavePlaceDescHint,
                    maxLines: 2,
                    maxLength: 280,
                  ),
                  if (showPhoto) ...[
                    const SizedBox(height: 10),
                    Text(
                      AppStrings.mapSavePlacePhoto,
                      style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                          ),
                    ),
                    if (photoBytes != null ||
                        (existingPhotoUrl != null && !removeExistingPhoto)) ...[
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: photoBytes != null
                            ? Image.memory(
                                photoBytes!,
                                height: 88,
                                fit: BoxFit.cover,
                              )
                            : Image.network(
                                existingPhotoUrl!,
                                height: 88,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => const SizedBox(
                                  height: 88,
                                  child: Center(
                                    child: Icon(Icons.broken_image_outlined),
                                  ),
                                ),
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
                            removeExistingPhoto = true;
                          }),
                          child: const Text(AppStrings.mapSavePlacePhotoClear),
                        ),
                      ),
                    ] else
                      const SizedBox(height: 6),
                    if (photoBytes != null ||
                        (existingPhotoUrl != null && !removeExistingPhoto))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          AppStrings.placeEditPhotoChange,
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                color: AppColors.midBlue,
                              ),
                        ),
                      ),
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
                  ],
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
                          onChanged: (_) {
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
                          onChanged: (_) {
                            setLocal(() {
                              shareWithGroup = true;
                              destinationGroup ??=
                                  groups.isNotEmpty ? groups.first : null;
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
                    if (groups.isEmpty)
                      Text(
                        AppStrings.mapNoGroup,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      )
                    else
                      DropdownButtonFormField<FamilyGroup>(
                        key: ValueKey(
                          'save-group-${destinationGroup?.id ?? 'none'}',
                        ),
                        initialValue: destinationGroup,
                        isDense: true,
                        decoration: fieldDecoration(
                          label: AppStrings.mapSavePlaceGroupLabel,
                        ),
                        items: [
                          for (final g in groups)
                            DropdownMenuItem<FamilyGroup>(
                              value: g,
                              child: Text(
                                g.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (g) =>
                            selectDestinationGroup(g, setLocal),
                      ),
                  ],
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    // Re-crear al terminar la carga: la categoría precargada
                    // solo es válida cuando ya está entre los items.
                    key: ValueKey(
                      'cat-${shareWithGroup ? destinationGroup?.id : 'solo'}-'
                      '$categoriesLoaded-${selectedCategoryId ?? 'none'}',
                    ),
                    initialValue: categoriesLoaded ? selectedCategoryId : null,
                    isDense: true,
                    decoration: fieldDecoration(
                      label: AppStrings.mapSavePlaceCategoryLabel,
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
                    onChanged: (v) =>
                        setLocal(() => selectedCategoryId = v),
                  ),
                  const SizedBox(height: 6),
                  actionPill(
                    onPressed: shareWithGroup && destinationGroup == null
                        ? null
                        : () async {
                            final created = await promptCreateCategory(
                              groupId: shareWithGroup
                                  ? destinationGroup?.id
                                  : null,
                            );
                            await _waitFrames(2);
                            if (created == null || !ctx.mounted) {
                              return;
                            }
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
                          },
                    icon: Icons.create_new_folder_outlined,
                    label: AppStrings.mapSavePlaceCategoryNew,
                  ),
                  if (coordinatesText != null &&
                      coordinatesText.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      AppStrings.placeEditCoordinates,
                      style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.deepBlue,
                          ),
                    ),
                    const SizedBox(height: 2),
                    SelectableText(
                      coordinatesText.trim(),
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                            color: AppColors.midBlue,
                          ),
                    ),
                  ],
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
                        onPressed: () =>
                            Navigator.of(ctx, rootNavigator: true).pop(),
                        label: AppStrings.cancel,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: actionPill(
                        onPressed: () => Navigator.of(
                          ctx,
                          rootNavigator: true,
                        ).pop('save'),
                        label: AppStrings.mapSavePlaceSave,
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

  final name = nameController.text.trim();
  final description = descController.text.trim();
  final photoJpeg = photoBytes;
  final wantRemovePhoto =
      photoJpeg == null && existingPhotoUrl != null && removeExistingPhoto;
  final wantGroup = shareWithGroup;
  final groupIdForSave = shareWithGroup ? destinationGroup?.id : null;
  final categoryIdForSave = selectedCategoryId;

  await _waitAfterDialogClosed();
  nameController.dispose();
  descController.dispose();

  if (action != 'save') return null;

  return NamedPlaceFormResult(
    name: name.isEmpty ? 'Mi ubicación' : name,
    description: description,
    shareWithGroup: wantGroup,
    groupId: groupIdForSave,
    categoryId: categoryIdForSave,
    photoJpeg: photoJpeg,
    removePhoto: wantRemovePhoto,
  );
}
