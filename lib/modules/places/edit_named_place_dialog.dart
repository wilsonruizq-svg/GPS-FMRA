import 'package:flutter/material.dart';

import '../../core/diag/gf77_diag.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import 'named_places_service.dart';

/// Editar título/detalle de un lugar ya guardado.
///
/// diagB: pantalla completa propia (`Navigator.push`) en lugar de diálogo,
/// para aislar si el cierre del teclado depende del diálogo sobre el mapa.
Future<NamedPlace?> showEditNamedPlaceDialog({
  required BuildContext context,
  required NamedPlace place,
  NamedPlacesService? places,
}) {
  gf77Diag('editPage push');
  return Navigator.of(context, rootNavigator: true).push<NamedPlace>(
    MaterialPageRoute<NamedPlace>(
      fullscreenDialog: true,
      builder: (_) => _EditNamedPlacePage(
        place: place,
        service: places ?? NamedPlacesService(),
      ),
    ),
  );
}

class _EditNamedPlacePage extends StatefulWidget {
  const _EditNamedPlacePage({required this.place, required this.service});

  final NamedPlace place;
  final NamedPlacesService service;

  @override
  State<_EditNamedPlacePage> createState() => _EditNamedPlacePageState();
}

class _EditNamedPlacePageState extends State<_EditNamedPlacePage> {
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.place.name);
  late final TextEditingController _descCtrl =
      TextEditingController(text: widget.place.description ?? '');
  var _saving = false;

  @override
  void dispose() {
    gf77Diag('editPage dispose');
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({String? hint}) {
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
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: fieldRadius,
        borderSide: const BorderSide(color: AppColors.signalCyan, width: 1.4),
      ),
      counterText: '',
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final name =
          _nameCtrl.text.trim().isEmpty ? 'Mi ubicación' : _nameCtrl.text.trim();
      final updated = await widget.service.update(
        id: widget.place.id,
        name: name,
        description: _descCtrl.text.trim(),
        categoryId: widget.place.categoryId,
        groupId: widget.place.groupId,
      );
      if (mounted) Navigator.of(context).pop(updated);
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
    gf77Diag(
      'editPage build imeBottom=${MediaQuery.viewInsetsOf(context).bottom}',
    );
    final labelStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: AppColors.deepBlue,
        );
    const fieldStyle = TextStyle(
      fontWeight: FontWeight.w600,
      color: AppColors.deepBlue,
    );
    return Scaffold(
      backgroundColor: const Color(0xFFE8EEF4),
      appBar: AppBar(
        title: const Text(AppStrings.placeEditTitle),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? '…' : AppStrings.mapSavePlaceSave),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(AppStrings.mapSavePlaceNameLabel, style: labelStyle),
          const SizedBox(height: 6),
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            style: fieldStyle,
            decoration:
                _fieldDecoration(hint: AppStrings.mapSavePlaceNameHint),
          ),
          const SizedBox(height: 10),
          Text(AppStrings.mapSavePlaceDescLabel, style: labelStyle),
          const SizedBox(height: 6),
          TextField(
            controller: _descCtrl,
            maxLines: 3,
            maxLength: 280,
            textCapitalization: TextCapitalization.sentences,
            style: fieldStyle,
            decoration:
                _fieldDecoration(hint: AppStrings.mapSavePlaceDescHint),
          ),
          const SizedBox(height: 8),
          Text(
            '${widget.place.lat.toStringAsFixed(5)}, '
            '${widget.place.lon.toStringAsFixed(5)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.midBlue,
                ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.deepBlue,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
            ),
            onPressed: _saving ? null : _save,
            child: Text(_saving ? '…' : AppStrings.mapSavePlaceSave),
          ),
        ],
      ),
    );
  }
}
