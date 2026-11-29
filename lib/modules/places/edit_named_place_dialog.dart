import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../groups/groups_service.dart';
import 'named_places_service.dart';

/// Editar un lugar ya guardado (título, detalle, categoría, solo yo / grupo).
///
/// Mismo patrón estable que «Guarda Ubicacion»: `showDialog` + `AlertDialog`.
/// Controllers y FocusNode viven en un [StatefulWidget] propio (no se
/// recrean en rebuilds). Sin hacks IME (fullscreen, adjustPan, etc.).
Future<NamedPlace?> showEditNamedPlaceDialog({
  required BuildContext context,
  required NamedPlace place,
  NamedPlacesService? places,
  List<FamilyGroup> groups = const [],
}) {
  return showDialog<NamedPlace>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    builder: (ctx) => _EditNamedPlaceDialog(
      place: place,
      places: places ?? NamedPlacesService(),
      groups: groups,
    ),
  );
}

class _EditNamedPlaceDialog extends StatefulWidget {
  const _EditNamedPlaceDialog({
    required this.place,
    required this.places,
    required this.groups,
  });

  final NamedPlace place;
  final NamedPlacesService places;
  final List<FamilyGroup> groups;

  @override
  State<_EditNamedPlaceDialog> createState() => _EditNamedPlaceDialogState();
}

class _EditNamedPlaceDialogState extends State<_EditNamedPlaceDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final FocusNode _nameFocus;
  late final FocusNode _descFocus;

  late bool _shareWithGroup;
  FamilyGroup? _destinationGroup;
  String? _selectedCategoryId;
  List<PlaceCategory> _categories = const [];
  bool _categoriesLoaded = false;
  bool _saving = false;

  NamedPlace get _place => widget.place;
  NamedPlacesService get _places => widget.places;
  List<FamilyGroup> get _groups => widget.groups;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: _place.name);
    _descCtrl = TextEditingController(text: _place.description ?? '');
    _nameFocus = FocusNode(debugLabel: 'edit_place_name');
    _descFocus = FocusNode(debugLabel: 'edit_place_desc');

    final gid = _place.groupId?.trim();
    _shareWithGroup = gid != null && gid.isNotEmpty;
    if (_shareWithGroup) {
      FamilyGroup? match;
      for (final g in _groups) {
        if (g.id == gid) {
          match = g;
          break;
        }
      }
      _destinationGroup = match ?? (_groups.isNotEmpty ? _groups.first : null);
    }
    _selectedCategoryId = _place.categoryId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_ensureCategories());
      if (!_nameFocus.hasFocus) {
        _nameFocus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _nameFocus.dispose();
    _descFocus.dispose();
    super.dispose();
  }

  Future<void> _ensureCategories() async {
    if (_categoriesLoaded) return;
    try {
      final List<PlaceCategory> list;
      if (_shareWithGroup) {
        final gid = _destinationGroup?.id;
        list = (gid == null || gid.isEmpty)
            ? const []
            : await _places.listCategories(gid);
      } else {
        list = await _places.listPersonalCategories();
      }
      if (!mounted) return;
      setState(() {
        _categories = list;
        _categoriesLoaded = true;
        final sel = _selectedCategoryId;
        if (sel != null && !list.any((c) => c.id == sel)) {
          _selectedCategoryId = null;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _categories = const [];
        _categoriesLoaded = true;
      });
    }
  }

  void _selectShareWithGroup(bool share) {
    setState(() {
      _shareWithGroup = share;
      if (share) {
        _destinationGroup ??= _groups.isNotEmpty ? _groups.first : null;
      }
      _selectedCategoryId = null;
      _categories = const [];
      _categoriesLoaded = false;
    });
    unawaited(_ensureCategories());
  }

  void _selectDestinationGroup(FamilyGroup? g) {
    setState(() {
      _destinationGroup = g;
      _selectedCategoryId = null;
      _categories = const [];
      _categoriesLoaded = false;
    });
    unawaited(_ensureCategories());
  }

  Future<PlaceCategory?> _promptCreateCategory() async {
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
    controller.dispose();
    if (trimmed.isEmpty || !mounted) return null;

    try {
      final created = await _places.createCategory(
        groupId: _shareWithGroup ? _destinationGroup?.id : null,
        name: trimmed,
      );
      return created;
    } catch (e) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
      return null;
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_shareWithGroup &&
        (_destinationGroup == null || _destinationGroup!.id.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.mapSavePlaceNeedGroup)),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final name =
          _nameCtrl.text.trim().isEmpty ? 'Mi ubicación' : _nameCtrl.text.trim();
      final wantGroup = _shareWithGroup;
      final groupId = wantGroup ? _destinationGroup?.id : null;
      final updated = await _places.update(
        id: _place.id,
        name: name,
        description: _descCtrl.text.trim(),
        categoryId: _selectedCategoryId,
        groupId: groupId,
        clearGroup: !wantGroup,
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop(updated);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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

    InputDecoration fieldDecoration({String? hint, String? label}) {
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
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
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
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.deepBlue,
                  ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nameCtrl,
              focusNode: _nameFocus,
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
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.deepBlue,
                  ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _descCtrl,
              focusNode: _descFocus,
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
            Row(
              children: [
                Expanded(
                  child: RadioListTile<bool>(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: EdgeInsets.zero,
                    value: false,
                    groupValue: _shareWithGroup,
                    title: const Text(AppStrings.mapSavePlaceOnlyMe),
                    onChanged: _saving
                        ? null
                        : (_) => _selectShareWithGroup(false),
                  ),
                ),
                Expanded(
                  child: RadioListTile<bool>(
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: EdgeInsets.zero,
                    value: true,
                    groupValue: _shareWithGroup,
                    title: const Text(AppStrings.mapSavePlaceShareGroup),
                    onChanged: _saving
                        ? null
                        : (_) => _selectShareWithGroup(true),
                  ),
                ),
              ],
            ),
            if (_shareWithGroup) ...[
              const SizedBox(height: 2),
              if (_groups.isEmpty)
                Text(
                  AppStrings.mapNoGroup,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                )
              else
                DropdownButtonFormField<FamilyGroup>(
                  key: ValueKey(
                    'edit-group-${_destinationGroup?.id ?? 'none'}',
                  ),
                  initialValue: _destinationGroup,
                  isDense: true,
                  decoration: fieldDecoration(
                    label: AppStrings.mapSavePlaceGroupLabel,
                  ),
                  items: [
                    for (final g in _groups)
                      DropdownMenuItem<FamilyGroup>(
                        value: g,
                        child: Text(
                          g.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: _saving ? null : _selectDestinationGroup,
                ),
            ],
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              key: ValueKey(
                'edit-cat-${_shareWithGroup ? _destinationGroup?.id : 'solo'}-'
                '${_selectedCategoryId ?? 'none'}',
              ),
              initialValue: _selectedCategoryId,
              isDense: true,
              decoration: fieldDecoration(
                label: AppStrings.mapSavePlaceCategoryLabel,
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text(AppStrings.mapSavePlaceCategoryNone),
                ),
                for (final c in _categories)
                  DropdownMenuItem<String?>(
                    value: c.id,
                    child: Text(c.name),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (v) => setState(() => _selectedCategoryId = v),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              style: pillStyle(primary: false),
              onPressed: _saving ||
                      (_shareWithGroup && _destinationGroup == null)
                  ? null
                  : () async {
                      final created = await _promptCreateCategory();
                      if (created == null || !mounted) return;
                      setState(() {
                        _categories = [..._categories, created]
                          ..sort(
                            (a, b) => a.name.toLowerCase().compareTo(
                                  b.name.toLowerCase(),
                                ),
                          );
                        _selectedCategoryId = created.id;
                        _categoriesLoaded = true;
                      });
                    },
              icon: const Icon(Icons.create_new_folder_outlined, size: 18),
              label: const Text(AppStrings.mapSavePlaceCategoryNew),
            ),
            const SizedBox(height: 8),
            Text(
              '${_place.lat.toStringAsFixed(5)}, '
              '${_place.lon.toStringAsFixed(5)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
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
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context, rootNavigator: true).pop(),
                  child: const Text(AppStrings.cancel),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: pillStyle(primary: true),
                  onPressed: _saving ? null : () => unawaited(_save()),
                  child: Text(
                    _saving ? '…' : AppStrings.mapSavePlaceSave,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
