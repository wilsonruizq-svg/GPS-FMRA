import 'package:flutter/material.dart';

import '../../core/diag/gf77_diag.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import 'named_places_service.dart';

/// Editar título/detalle de un lugar ya guardado.
///
/// Mismo patrón estable que «Guarda Ubicacion» en la base 378744b:
/// `showDialog` + `AlertDialog` + `StatefulBuilder` (sin fullscreen / IME hacks).
Future<NamedPlace?> showEditNamedPlaceDialog({
  required BuildContext context,
  required NamedPlace place,
  NamedPlacesService? places,
}) async {
  final service = places ?? NamedPlacesService();
  final nameCtrl = TextEditingController(text: place.name);
  final descCtrl = TextEditingController(text: place.description ?? '');
  var saving = false;

  final saved = await showDialog<NamedPlace>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setLocal) {
          gf77Diag(
            'editDialog build imeBottom=${MediaQuery.viewInsetsOf(ctx).bottom}',
          );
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              );
            }
            return OutlinedButton.styleFrom(
              shape: pillShape,
              foregroundColor: AppColors.deepBlue,
              backgroundColor: Colors.white,
              side: BorderSide(color: scheme.outlineVariant),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            );
          }

          InputDecoration fieldDecoration({String? hint}) {
            final border = OutlineInputBorder(
              borderRadius: fieldRadius,
              borderSide: BorderSide(
                color: AppColors.signalCyan.withValues(alpha: 0.55),
                width: 1,
              ),
            );
            return InputDecoration(
              isDense: true,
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

          return AlertDialog(
            backgroundColor: const Color(0xFFE8EEF4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            contentPadding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            actionsPadding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            title: Text(
              AppStrings.placeEditTitle,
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
                  Text(
                    AppStrings.mapSavePlaceNameLabel,
                    style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                        ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: nameCtrl,
                    autofocus: true,
                    maxLength: 80,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.deepBlue,
                    ),
                    decoration: fieldDecoration(
                      hint: AppStrings.mapSavePlaceNameHint,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppStrings.mapSavePlaceDescLabel,
                    style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.deepBlue,
                        ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: descCtrl,
                    maxLines: 3,
                    maxLength: 280,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.deepBlue,
                    ),
                    decoration: fieldDecoration(
                      hint: AppStrings.mapSavePlaceDescHint,
                    ),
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
                      child: OutlinedButton(
                        style: pillStyle(primary: false),
                        onPressed: saving
                            ? null
                            : () => Navigator.of(ctx, rootNavigator: true).pop(),
                        child: const Text(AppStrings.cancel),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        style: pillStyle(primary: true),
                        onPressed: saving
                            ? null
                            : () async {
                                setLocal(() => saving = true);
                                try {
                                  final name = nameCtrl.text.trim().isEmpty
                                      ? 'Mi ubicación'
                                      : nameCtrl.text.trim();
                                  final updated = await service.update(
                                    id: place.id,
                                    name: name,
                                    description: descCtrl.text.trim(),
                                    categoryId: place.categoryId,
                                    groupId: place.groupId,
                                  );
                                  if (ctx.mounted) {
                                    Navigator.of(ctx, rootNavigator: true)
                                        .pop(updated);
                                  }
                                } catch (e) {
                                  setLocal(() => saving = false);
                                  if (!ctx.mounted) return;
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(content: Text('$e')),
                                  );
                                }
                              },
                        child: Text(
                          saving ? '…' : AppStrings.mapSavePlaceSave,
                        ),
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
