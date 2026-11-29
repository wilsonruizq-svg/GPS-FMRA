import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../quick_actions/pending_edit_store.dart';
import '../quick_actions/quick_actions_bridge.dart';
import 'named_places_service.dart';

/// Diálogo de edición reutilizable (capturas rápidas / lugares propios).
Future<NamedPlace?> showEditNamedPlaceDialog({
  required BuildContext context,
  required NamedPlace place,
  NamedPlacesService? places,
  PendingEditStore? store,
}) async {
  final service = places ?? NamedPlacesService();
  final pendingStore = store ?? PendingEditStore();
  final nameCtrl = TextEditingController(text: place.name);
  final descCtrl = TextEditingController(
    text: PendingEditStore.stripMarker(place.description),
  );
  var saving = false;

  final saved = await showDialog<NamedPlace>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            backgroundColor: const Color(0xFFE8EEF4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            title: Text(
              AppStrings.quickEditPlaceTitle,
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
                    decoration: const InputDecoration(
                      hintText: AppStrings.mapSavePlaceNameHint,
                      filled: true,
                      fillColor: Colors.white,
                      counterText: '',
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
                    decoration: const InputDecoration(
                      hintText: AppStrings.mapSavePlaceDescHint,
                      filled: true,
                      fillColor: Colors.white,
                      counterText: '',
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
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(ctx),
                child: const Text(AppStrings.cancel),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.deepBlue,
                ),
                onPressed: saving
                    ? null
                    : () async {
                        final name = nameCtrl.text.trim();
                        if (name.isEmpty) return;
                        setLocal(() => saving = true);
                        try {
                          final updated = await service.update(
                            id: place.id,
                            name: name,
                            description: descCtrl.text.trim(),
                            clearPendingEdit: true,
                          );
                          await pendingStore.remove(place.id);
                          if (!(await pendingStore.hasPending)) {
                            await QuickActionsBridge.instance
                                .cancelDraftReminder();
                            await QuickActionsBridge.instance
                                .cancelDraftNotification();
                          }
                          if (ctx.mounted) Navigator.pop(ctx, updated);
                        } catch (e) {
                          setLocal(() => saving = false);
                          if (!ctx.mounted) return;
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            SnackBar(content: Text('$e')),
                          );
                        }
                      },
                child: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(AppStrings.mapSavePlaceSave),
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
