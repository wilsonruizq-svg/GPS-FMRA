import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../groups/groups_service.dart';
import '../profiles/avatar_compress.dart';
import '../quick_actions/pending_edit_store.dart';
import '../quick_actions/quick_actions_bridge.dart';
import 'edit_place_session.dart';
import 'named_places_service.dart';

/// Edición de captura / lugar (mismos campos que «Guarda Ubicacion»).
///
/// v1.2.7 — fix agresivo teclado Realme:
/// - Oculta MapLibre (platform view) mientras la ruta está abierta.
/// - `adjustPan` + `decorFitsSystemWindows` (no immersive).
/// - TextFields aislados; el resto del form no puede robar foco.
/// - Si el IME cae con FocusNode vivo, se re-pide `TextInput.show`.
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

  var groupsList = <FamilyGroup>[];
  FamilyGroup? destinationGroup;
  var shareWithGroup =
      place.groupId != null && place.groupId!.trim().isNotEmpty;
  String? selectedCategoryId = place.categoryId;
  var categories = <PlaceCategory>[];
  Uint8List? existingPhotoBytes;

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

  if (!context.mounted) return null;

  EditPlaceSession.active.value = true;
  await QuickActionsBridge.instance.setSoftInputMode('pan');
  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: SystemUiOverlay.values,
  );

  try {
    return await Navigator.of(context, rootNavigator: true).push<NamedPlace>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _EditNamedPlacePage(
          place: place,
          service: service,
          pendingStore: pendingStore,
          initialGroups: groupsList,
          initialDestinationGroup: destinationGroup,
          initialShareWithGroup: shareWithGroup,
          initialCategoryId: selectedCategoryId,
          initialCategories: categories,
          existingPhotoBytes: existingPhotoBytes,
          loadCategories: loadCategories,
        ),
      ),
    );
  } finally {
    EditPlaceSession.active.value = false;
    await QuickActionsBridge.instance.setSoftInputMode('resize');
  }
}

typedef _LoadCategories = Future<List<PlaceCategory>> Function({
  required bool forGroup,
  FamilyGroup? group,
});

class _EditNamedPlacePage extends StatefulWidget {
  const _EditNamedPlacePage({
    required this.place,
    required this.service,
    required this.pendingStore,
    required this.initialGroups,
    required this.initialDestinationGroup,
    required this.initialShareWithGroup,
    required this.initialCategoryId,
    required this.initialCategories,
    required this.existingPhotoBytes,
    required this.loadCategories,
  });

  final NamedPlace place;
  final NamedPlacesService service;
  final PendingEditStore pendingStore;
  final List<FamilyGroup> initialGroups;
  final FamilyGroup? initialDestinationGroup;
  final bool initialShareWithGroup;
  final String? initialCategoryId;
  final List<PlaceCategory> initialCategories;
  final Uint8List? existingPhotoBytes;
  final _LoadCategories loadCategories;

  @override
  State<_EditNamedPlacePage> createState() => _EditNamedPlacePageState();
}

class _EditNamedPlacePageState extends State<_EditNamedPlacePage> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final FocusNode _nameFocus;
  late final FocusNode _descFocus;

  late List<FamilyGroup> _groupsList;
  FamilyGroup? _destinationGroup;
  late bool _shareWithGroup;
  String? _selectedCategoryId;
  late List<PlaceCategory> _categories;
  Uint8List? _photoBytes;
  late bool _clearExistingPhoto;
  var _saving = false;
  final _picker = ImagePicker();
  Timer? _imeKeepAlive;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.place.name);
    _descCtrl = TextEditingController(
      text: PendingEditStore.stripMarker(widget.place.description),
    );
    _nameFocus = FocusNode(debugLabel: 'edit_place_name');
    _descFocus = FocusNode(debugLabel: 'edit_place_desc');
    _nameFocus.addListener(_onFocusChanged);
    _descFocus.addListener(_onFocusChanged);
    _groupsList = List<FamilyGroup>.of(widget.initialGroups);
    _destinationGroup = widget.initialDestinationGroup;
    _shareWithGroup = widget.initialShareWithGroup;
    _selectedCategoryId = widget.initialCategoryId;
    _categories = List<PlaceCategory>.of(widget.initialCategories);
    _clearExistingPhoto = false;
  }

  void _onFocusChanged() {
    final alive = _nameFocus.hasFocus || _descFocus.hasFocus;
    _imeKeepAlive?.cancel();
    if (!alive) return;
    // Realme: a veces el FocusNode queda vivo pero el IMM se cerró.
    _imeKeepAlive = Timer(const Duration(milliseconds: 80), () {
      if (!mounted) return;
      if (_nameFocus.hasFocus || _descFocus.hasFocus) {
        SystemChannels.textInput.invokeMethod<void>('TextInput.show');
      }
    });
  }

  @override
  void dispose() {
    _imeKeepAlive?.cancel();
    _nameFocus.removeListener(_onFocusChanged);
    _descFocus.removeListener(_onFocusChanged);
    _nameFocus.dispose();
    _descFocus.dispose();
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 88,
      );
      if (file == null) return;
      final raw = await file.readAsBytes();
      final compressed = AvatarCompress.compress(raw);
      if (!mounted) return;
      setState(() {
        _photoBytes = compressed;
        _clearExistingPhoto = false;
      });
    } catch (e) {
      debugPrint('edit place photo: $e');
    }
  }

  Future<void> _switchShareMode(bool share) async {
    final list = await widget.loadCategories(
      forGroup: share,
      group: share
          ? (_destinationGroup ??
              (_groupsList.isNotEmpty ? _groupsList.first : null))
          : null,
    );
    if (!mounted) return;
    setState(() {
      _shareWithGroup = share;
      if (share) {
        _destinationGroup ??=
            _groupsList.isNotEmpty ? _groupsList.first : null;
      }
      _selectedCategoryId = null;
      _categories = list;
    });
  }

  Future<void> _save() async {
    if (_shareWithGroup && _destinationGroup == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.mapSavePlaceNeedGroup)),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final name =
          _nameCtrl.text.trim().isEmpty ? 'Mi ubicación' : _nameCtrl.text.trim();
      var updated = await widget.service.update(
        id: widget.place.id,
        name: name,
        description: _descCtrl.text.trim(),
        groupId: _shareWithGroup ? _destinationGroup?.id : null,
        clearGroup: !_shareWithGroup,
        categoryId: _selectedCategoryId,
        clearPendingEdit: true,
      );
      if (_photoBytes != null && _photoBytes!.isNotEmpty) {
        updated = await widget.service.attachPhoto(
          placeId: updated.id,
          jpegBytes: _photoBytes!,
        );
      }
      await widget.pendingStore.remove(widget.place.id);
      if (!(await widget.pendingStore.hasPending)) {
        await QuickActionsBridge.instance.cancelDraftReminder();
        await QuickActionsBridge.instance.cancelDraftNotification();
      }
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  ButtonStyle _pillStyle({required bool primary}) {
    final scheme = Theme.of(context).colorScheme;
    final pillShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(999),
    );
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

  Widget _actionPill({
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
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
    if (primary) {
      return FilledButton(
        style: _pillStyle(primary: true),
        onPressed: onPressed,
        child: child,
      );
    }
    return OutlinedButton(
      style: _pillStyle(primary: false),
      onPressed: onPressed,
      child: child,
    );
  }

  InputDecoration _fieldDecoration({String? hint, String? label}) {
    final fieldRadius = BorderRadius.circular(14);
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
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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

  /// Controles que no deben robar el foco del TextField (Realme).
  Widget _noFocus(Widget child) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreFocusable: false,
      descendantsAreTraversable: false,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final previewBytes = _photoBytes ??
        (_clearExistingPhoto ? null : widget.existingPhotoBytes);

    return Scaffold(
      backgroundColor: const Color(0xFFE8EEF4),
      // Con adjustPan el SO pan-ea; no pelear con viewInsets de Flutter.
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: const Color(0xFFE8EEF4),
        foregroundColor: AppColors.deepBlue,
        elevation: 0,
        title: Text(
          AppStrings.mapSavePlaceTitle,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.deepBlue,
              ),
        ),
        leading: _noFocus(
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Campos de texto: ÚNICO subtree que puede tomar foco.
                    _EditTextFields(
                      nameCtrl: _nameCtrl,
                      descCtrl: _descCtrl,
                      nameFocus: _nameFocus,
                      descFocus: _descFocus,
                      fieldDecoration: _fieldDecoration,
                    ),
                    const SizedBox(height: 10),
                    _noFocus(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            AppStrings.mapSavePlacePhoto,
                            style: Theme.of(context)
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
                                onPressed: () => setState(() {
                                  _photoBytes = null;
                                  _clearExistingPhoto = true;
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
                                child: _actionPill(
                                  onPressed: () => unawaited(
                                    _pickPhoto(ImageSource.gallery),
                                  ),
                                  icon: Icons.photo_outlined,
                                  label: AppStrings.mapSavePlacePhotoGallery,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _actionPill(
                                  onPressed: () => unawaited(
                                    _pickPhoto(ImageSource.camera),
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
                                  groupValue: _shareWithGroup,
                                  title: const Text(
                                    AppStrings.mapSavePlaceOnlyMe,
                                  ),
                                  onChanged: _saving
                                      ? null
                                      : (_) =>
                                          unawaited(_switchShareMode(false)),
                                ),
                              ),
                              Expanded(
                                child: RadioListTile<bool>(
                                  dense: true,
                                  visualDensity: VisualDensity.compact,
                                  contentPadding: EdgeInsets.zero,
                                  value: true,
                                  groupValue: _shareWithGroup,
                                  title: const Text(
                                    AppStrings.mapSavePlaceShareGroup,
                                  ),
                                  onChanged: _saving
                                      ? null
                                      : (_) =>
                                          unawaited(_switchShareMode(true)),
                                ),
                              ),
                            ],
                          ),
                          if (_shareWithGroup) ...[
                            if (_groupsList.isEmpty)
                              Text(
                                AppStrings.mapNoGroup,
                                style: Theme.of(context).textTheme.bodySmall,
                              )
                            else
                              DropdownButtonFormField<FamilyGroup>(
                                key: ValueKey(
                                  'edit-group-${_destinationGroup?.id ?? 'none'}',
                                ),
                                initialValue: _destinationGroup,
                                isDense: true,
                                decoration: _fieldDecoration(
                                  label: AppStrings.mapSavePlaceGroupLabel,
                                ),
                                items: [
                                  for (final g in _groupsList)
                                    DropdownMenuItem(
                                      value: g,
                                      child: Text(
                                        g.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: _saving
                                    ? null
                                    : (g) async {
                                        if (g == null) return;
                                        final list =
                                            await widget.loadCategories(
                                          forGroup: true,
                                          group: g,
                                        );
                                        if (!mounted) return;
                                        setState(() {
                                          _destinationGroup = g;
                                          _selectedCategoryId = null;
                                          _categories = list;
                                        });
                                      },
                              ),
                          ],
                          const SizedBox(height: 8),
                          DropdownButtonFormField<String?>(
                            key: ValueKey(
                              'edit-cat-'
                              '${_shareWithGroup ? _destinationGroup?.id : 'solo'}-'
                              '${_categories.length}',
                            ),
                            initialValue: _selectedCategoryId,
                            isDense: true,
                            decoration: _fieldDecoration(
                              label: AppStrings.mapSavePlaceCategoryLabel,
                              hint: AppStrings.mapSavePlaceCategoryHint,
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text(
                                  AppStrings.mapSavePlaceCategoryNone,
                                ),
                              ),
                              for (final c in _categories)
                                DropdownMenuItem<String?>(
                                  value: c.id,
                                  child: Text(c.name),
                                ),
                            ],
                            onChanged: _saving
                                ? null
                                : (v) =>
                                    setState(() => _selectedCategoryId = v),
                          ),
                          const SizedBox(height: 6),
                          _actionPill(
                            onPressed: _saving ||
                                    (_shareWithGroup &&
                                        _destinationGroup == null)
                                ? null
                                : () async {
                                    final controller =
                                        TextEditingController();
                                    final name = await showDialog<String>(
                                      context: context,
                                      builder: (dCtx) => AlertDialog(
                                        title: const Text(
                                          AppStrings.groupsCategoryCreateTitle,
                                        ),
                                        content: TextField(
                                          controller: controller,
                                          autofocus: true,
                                          maxLength: 40,
                                          decoration: const InputDecoration(
                                            labelText: AppStrings
                                                .groupsCategoryNameLabel,
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(dCtx),
                                            child:
                                                const Text(AppStrings.cancel),
                                          ),
                                          FilledButton(
                                            onPressed: () {
                                              final t =
                                                  controller.text.trim();
                                              if (t.isEmpty) return;
                                              Navigator.pop(dCtx, t);
                                            },
                                            child: const Text(
                                              AppStrings
                                                  .mapSavePlaceCategoryNew,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                    final trimmed = name?.trim() ?? '';
                                    controller.dispose();
                                    if (trimmed.isEmpty || !mounted) return;
                                    try {
                                      final created = await widget.service
                                          .createCategory(
                                        groupId: _shareWithGroup
                                            ? _destinationGroup?.id
                                            : null,
                                        name: trimmed,
                                      );
                                      if (!mounted) return;
                                      setState(() {
                                        _categories = [
                                          ..._categories,
                                          created,
                                        ]..sort(
                                            (a, b) => a.name
                                                .toLowerCase()
                                                .compareTo(
                                                  b.name.toLowerCase(),
                                                ),
                                          );
                                        _selectedCategoryId = created.id;
                                      });
                                    } catch (e) {
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(content: Text('$e')),
                                      );
                                    }
                                  },
                            icon: Icons.create_new_folder_outlined,
                            label: AppStrings.mapSavePlaceCategoryNew,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${widget.place.lat.toStringAsFixed(5)}, '
                            '${widget.place.lon.toStringAsFixed(5)}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: AppColors.midBlue),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: _noFocus(
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: _actionPill(
                        onPressed: _saving
                            ? null
                            : () => Navigator.of(context).pop(),
                        label: AppStrings.cancel,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _actionPill(
                        onPressed: _saving ? null : () => unawaited(_save()),
                        label: _saving ? '…' : AppStrings.mapSavePlaceSave,
                        primary: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// TextFields en State propio: no se recrean cuando el padre hace setState
/// (foto / categoría / radios).
class _EditTextFields extends StatelessWidget {
  const _EditTextFields({
    required this.nameCtrl,
    required this.descCtrl,
    required this.nameFocus,
    required this.descFocus,
    required this.fieldDecoration,
  });

  final TextEditingController nameCtrl;
  final TextEditingController descCtrl;
  final FocusNode nameFocus;
  final FocusNode descFocus;
  final InputDecoration Function({String? hint, String? label}) fieldDecoration;

  @override
  Widget build(BuildContext context) {
    final labelStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.deepBlue,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(AppStrings.mapSavePlaceNameLabel, style: labelStyle),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('edit-name-field'),
          controller: nameCtrl,
          focusNode: nameFocus,
          autofocus: false,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 80,
          scrollPadding: const EdgeInsets.only(bottom: 120),
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.deepBlue,
          ),
          decoration: fieldDecoration(hint: AppStrings.mapSavePlaceNameHint),
          onTap: () {
            SystemChannels.textInput.invokeMethod<void>('TextInput.show');
          },
          onEditingComplete: () {
            descFocus.requestFocus();
            SystemChannels.textInput.invokeMethod<void>('TextInput.show');
          },
        ),
        const SizedBox(height: 10),
        Text(AppStrings.mapSavePlaceDescLabel, style: labelStyle),
        const SizedBox(height: 6),
        TextField(
          key: const ValueKey('edit-desc-field'),
          controller: descCtrl,
          focusNode: descFocus,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.sentences,
          maxLines: 2,
          maxLength: 280,
          scrollPadding: const EdgeInsets.only(bottom: 120),
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.deepBlue,
          ),
          decoration: fieldDecoration(hint: AppStrings.mapSavePlaceDescHint),
          onTap: () {
            SystemChannels.textInput.invokeMethod<void>('TextInput.show');
          },
        ),
      ],
    );
  }
}
