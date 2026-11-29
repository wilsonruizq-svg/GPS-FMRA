import 'dart:async';

import 'package:flutter/foundation.dart';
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
/// Usa Scaffold + resizeToAvoidBottomInset para que el teclado no cierre
/// el formulario (fallo típico de AlertDialog + adjustResize en Realme).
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
  Uint8List? photoBytes;
  Uint8List? existingPhotoBytes;
  var clearExistingPhoto = false;
  var saving = false;
  final picker = ImagePicker();

  // Precargar todo ANTES de abrir (evita rebuilds que tiran el teclado).
  try {
    groupsList = await groupsService.listMyGroups();
  } catch (e) {
    debugPrint('edit place listMyGroups: $e');
  }
  if (shareWithGroup) {
    final gid = place.groupId?.trim();
    destinationGroup = groupsList.cast<FamilyGroup?>().firstWhere(
          (g) => g?.id == gid,
          orElse: () => groupsList.isNotEmpty ? groupsList.first : null,
        );
    if (destinationGroup == null) shareWithGroup = false;
  } else if (groupsList.isNotEmpty) {
    destinationGroup = groupsList.first;
  }

  Future<List<PlaceCategory>> loadCategories({
    required bool forGroup,
    FamilyGroup? group,
  }) async {
    try {
      if (forGroup) {
        final gid = group?.id;
        if (gid == null) return const [];
        return await service.listCategories(gid);
      }
      return await service.listPersonalCategories();
    } catch (e) {
      debugPrint('edit place categories: $e');
      return const [];
    }
  }

  categories = await loadCategories(
    forGroup: shareWithGroup,
    group: destinationGroup,
  );
  if (selectedCategoryId != null &&
      !categories.any((c) => c.id == selectedCategoryId)) {
    selectedCategoryId = null;
  }

  try {
    existingPhotoBytes = await service.downloadPhotoBytes(place);
  } catch (_) {}

  if (!context.mounted) {
    nameCtrl.dispose();
    descCtrl.dispose();
    return null;
  }

  final saved = await showGeneralDialog<NamedPlace>(
    context: context,
    barrierDismissible: false,
    barrierLabel: AppStrings.quickEditPlaceTitle,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, animation, secondaryAnimation) {
      return SafeArea(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          resizeToAvoidBottomInset: true,
          body: AnimatedBuilder(
            animation: animation,
            builder: (ctx, child) => FadeTransition(
              opacity: animation,
              child: child,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Material(
                  color: const Color(0xFFE8EEF4),
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: StatefulBuilder(
                    builder: (ctx, setLocal) {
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
                        required Key fieldKey,
                        required TextEditingController controller,
                        required String label,
                        required String hint,
                        int maxLines = 1,
                        int? maxLength,
                      }) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              label,
                              style: Theme.of(ctx)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.deepBlue,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            TextField(
                              key: fieldKey,
                              controller: controller,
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

                      Future<void> pickPhoto(ImageSource source) async {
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

                      Future<void> switchShareMode(bool share) async {
                        final list = await loadCategories(
                          forGroup: share,
                          group: share
                              ? (destinationGroup ??
                                  (groupsList.isNotEmpty
                                      ? groupsList.first
                                      : null))
                              : null,
                        );
                        setLocal(() {
                          shareWithGroup = share;
                          if (share) {
                            destinationGroup ??= groupsList.isNotEmpty
                                ? groupsList.first
                                : null;
                          }
                          selectedCategoryId = null;
                          categories = list;
                        });
                      }

                      final previewBytes = photoBytes ??
                          (clearExistingPhoto ? null : existingPhotoBytes);

                      return ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(ctx).height * 0.9,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                              child: Text(
                                AppStrings.mapSavePlaceTitle,
                                textAlign: TextAlign.center,
                                style: Theme.of(ctx)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.deepBlue,
                                    ),
                              ),
                            ),
                            Flexible(
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  10,
                                  16,
                                  8,
                                ),
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.manual,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    labeledField(
                                      fieldKey: const ValueKey('edit-name'),
                                      controller: nameCtrl,
                                      label: AppStrings.mapSavePlaceNameLabel,
                                      hint: AppStrings.mapSavePlaceNameHint,
                                      maxLength: 80,
                                    ),
                                    const SizedBox(height: 10),
                                    labeledField(
                                      fieldKey: const ValueKey('edit-desc'),
                                      controller: descCtrl,
                                      label: AppStrings.mapSavePlaceDescLabel,
                                      hint: AppStrings.mapSavePlaceDescHint,
                                      maxLines: 2,
                                      maxLength: 280,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      AppStrings.mapSavePlacePhoto,
                                      style: Theme.of(ctx)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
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
                                          onPressed: () => setLocal(() {
                                            photoBytes = null;
                                            clearExistingPhoto = true;
                                          }),
                                          child: const Text(
                                            AppStrings.mapSavePlacePhotoClear,
                                          ),
                                        ),
                                      ),
                                    ] else
                                      const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: actionPill(
                                            onPressed: () => unawaited(
                                              pickPhoto(ImageSource.gallery),
                                            ),
                                            icon: Icons.photo_outlined,
                                            label: AppStrings
                                                .mapSavePlacePhotoGallery,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: actionPill(
                                            onPressed: () => unawaited(
                                              pickPhoto(ImageSource.camera),
                                            ),
                                            icon: Icons.photo_camera_outlined,
                                            label: AppStrings
                                                .mapSavePlacePhotoCamera,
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
                                            visualDensity:
                                                VisualDensity.compact,
                                            contentPadding: EdgeInsets.zero,
                                            value: false,
                                            groupValue: shareWithGroup,
                                            title: const Text(
                                              AppStrings.mapSavePlaceOnlyMe,
                                            ),
                                            onChanged: saving
                                                ? null
                                                : (_) => unawaited(
                                                      switchShareMode(false),
                                                    ),
                                          ),
                                        ),
                                        Expanded(
                                          child: RadioListTile<bool>(
                                            dense: true,
                                            visualDensity:
                                                VisualDensity.compact,
                                            contentPadding: EdgeInsets.zero,
                                            value: true,
                                            groupValue: shareWithGroup,
                                            title: const Text(
                                              AppStrings
                                                  .mapSavePlaceShareGroup,
                                            ),
                                            onChanged: saving
                                                ? null
                                                : (_) => unawaited(
                                                      switchShareMode(true),
                                                    ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (shareWithGroup) ...[
                                      if (groupsList.isEmpty)
                                        Text(
                                          AppStrings.mapNoGroup,
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .bodySmall,
                                        )
                                      else
                                        DropdownButtonFormField<FamilyGroup>(
                                          key: ValueKey(
                                            'edit-group-'
                                            '${destinationGroup?.id ?? 'none'}',
                                          ),
                                          initialValue: destinationGroup,
                                          isDense: true,
                                          decoration: fieldDecoration(
                                            label: AppStrings
                                                .mapSavePlaceGroupLabel,
                                          ),
                                          items: [
                                            for (final g in groupsList)
                                              DropdownMenuItem(
                                                value: g,
                                                child: Text(
                                                  g.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                          ],
                                          onChanged: saving
                                              ? null
                                              : (g) async {
                                                  if (g == null) return;
                                                  final list =
                                                      await loadCategories(
                                                    forGroup: true,
                                                    group: g,
                                                  );
                                                  setLocal(() {
                                                    destinationGroup = g;
                                                    selectedCategoryId = null;
                                                    categories = list;
                                                  });
                                                },
                                        ),
                                    ],
                                    const SizedBox(height: 8),
                                    DropdownButtonFormField<String?>(
                                      key: ValueKey(
                                        'edit-cat-'
                                        '${shareWithGroup ? destinationGroup?.id : 'solo'}-'
                                        '${categories.length}',
                                      ),
                                      initialValue: selectedCategoryId,
                                      isDense: true,
                                      decoration: fieldDecoration(
                                        label: AppStrings
                                            .mapSavePlaceCategoryLabel,
                                        hint: AppStrings
                                            .mapSavePlaceCategoryHint,
                                      ),
                                      items: [
                                        const DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text(
                                            AppStrings
                                                .mapSavePlaceCategoryNone,
                                          ),
                                        ),
                                        for (final c in categories)
                                          DropdownMenuItem<String?>(
                                            value: c.id,
                                            child: Text(c.name),
                                          ),
                                      ],
                                      onChanged: saving
                                          ? null
                                          : (v) => setLocal(
                                                () => selectedCategoryId = v,
                                              ),
                                    ),
                                    const SizedBox(height: 6),
                                    actionPill(
                                      onPressed: saving ||
                                              (shareWithGroup &&
                                                  destinationGroup == null)
                                          ? null
                                          : () async {
                                              final controller =
                                                  TextEditingController();
                                              final name =
                                                  await showDialog<String>(
                                                context: ctx,
                                                builder: (dCtx) => AlertDialog(
                                                  title: const Text(
                                                    AppStrings
                                                        .groupsCategoryCreateTitle,
                                                  ),
                                                  content: TextField(
                                                    controller: controller,
                                                    autofocus: true,
                                                    maxLength: 40,
                                                    decoration:
                                                        const InputDecoration(
                                                      labelText: AppStrings
                                                          .groupsCategoryNameLabel,
                                                    ),
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed: () =>
                                                          Navigator.pop(dCtx),
                                                      child: const Text(
                                                        AppStrings.cancel,
                                                      ),
                                                    ),
                                                    FilledButton(
                                                      onPressed: () {
                                                        final t = controller
                                                            .text
                                                            .trim();
                                                        if (t.isEmpty) return;
                                                        Navigator.pop(
                                                          dCtx,
                                                          t,
                                                        );
                                                      },
                                                      child: const Text(
                                                        AppStrings
                                                            .mapSavePlaceCategoryNew,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                              final trimmed =
                                                  name?.trim() ?? '';
                                              controller.dispose();
                                              if (trimmed.isEmpty ||
                                                  !ctx.mounted) {
                                                return;
                                              }
                                              try {
                                                final created =
                                                    await service
                                                        .createCategory(
                                                  groupId: shareWithGroup
                                                      ? destinationGroup?.id
                                                      : null,
                                                  name: trimmed,
                                                );
                                                setLocal(() {
                                                  categories = [
                                                    ...categories,
                                                    created,
                                                  ]..sort(
                                                      (a, b) => a.name
                                                          .toLowerCase()
                                                          .compareTo(
                                                            b.name
                                                                .toLowerCase(),
                                                          ),
                                                    );
                                                  selectedCategoryId =
                                                      created.id;
                                                });
                                              } catch (e) {
                                                if (!ctx.mounted) return;
                                                ScaffoldMessenger.of(ctx)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text('$e'),
                                                  ),
                                                );
                                              }
                                            },
                                      icon: Icons.create_new_folder_outlined,
                                      label:
                                          AppStrings.mapSavePlaceCategoryNew,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${place.lat.toStringAsFixed(5)}, '
                                      '${place.lon.toStringAsFixed(5)}',
                                      style: Theme.of(ctx)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: AppColors.midBlue),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: actionPill(
                                      onPressed: saving
                                          ? null
                                          : () => Navigator.of(ctx).pop(),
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
                                                  destinationGroup == null) {
                                                ScaffoldMessenger.of(ctx)
                                                    .showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      AppStrings
                                                          .mapSavePlaceNeedGroup,
                                                    ),
                                                  ),
                                                );
                                                return;
                                              }
                                              setLocal(() => saving = true);
                                              try {
                                                final name =
                                                    nameCtrl.text.trim().isEmpty
                                                        ? 'Mi ubicación'
                                                        : nameCtrl.text.trim();
                                                var updated =
                                                    await service.update(
                                                  id: place.id,
                                                  name: name,
                                                  description:
                                                      descCtrl.text.trim(),
                                                  groupId: shareWithGroup
                                                      ? destinationGroup?.id
                                                      : null,
                                                  clearGroup: !shareWithGroup,
                                                  categoryId:
                                                      selectedCategoryId,
                                                  clearPendingEdit: true,
                                                );
                                                if (photoBytes != null &&
                                                    photoBytes!.isNotEmpty) {
                                                  updated = await service
                                                      .attachPhoto(
                                                    placeId: updated.id,
                                                    jpegBytes: photoBytes!,
                                                  );
                                                }
                                                await pendingStore
                                                    .remove(place.id);
                                                if (!(await pendingStore
                                                    .hasPending)) {
                                                  await QuickActionsBridge
                                                      .instance
                                                      .cancelDraftReminder();
                                                  await QuickActionsBridge
                                                      .instance
                                                      .cancelDraftNotification();
                                                }
                                                if (ctx.mounted) {
                                                  Navigator.of(ctx)
                                                      .pop(updated);
                                                }
                                              } catch (e) {
                                                setLocal(() => saving = false);
                                                if (!ctx.mounted) return;
                                                ScaffoldMessenger.of(ctx)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text('$e'),
                                                  ),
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
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  nameCtrl.dispose();
  descCtrl.dispose();
  return saved;
}
