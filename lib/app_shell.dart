import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/l10n/app_strings.dart';
import 'core/theme/app_theme.dart';
import 'modules/chat/chat_alert_service.dart';
import 'modules/groups/exit_pin_service.dart';
import 'modules/groups/screens/groups_screen.dart';
import 'modules/groups/widgets/exit_pin_dialog.dart';
import 'modules/location/location_share_session.dart';
import 'modules/map/map_place_focus.dart';
import 'modules/map/screens/map_shell_screen.dart';
import 'modules/places/edit_named_place_dialog.dart';
import 'modules/places/named_places_service.dart';
import 'modules/quick_actions/pending_edit_store.dart';
import 'modules/quick_actions/quick_actions_bridge.dart';
import 'modules/quick_actions/quick_actions_controller.dart';
import 'modules/quick_actions/quick_capture_service.dart';
import 'modules/settings/screens/settings_screen.dart';

/// Navegación principal post-login: mapa, grupos, ajustes.
///
/// **No IndexedStack con MapLibre:** el platform view del mapa tapa Grupos
/// (AppBar sí se ve; la lista queda en blanco). Solo montamos la pestaña activa.
/// Publicación GPS: [LocationShareSession] en attach/detach (GF-65/GF-76);
/// el loop ya no espera al mapa para publicar live/historial.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = 0;
  final _exitPin = ExitPinService();
  bool _exitGateBusy = false;
  bool _quickBusy = false;
  StreamSubscription<String>? _quickSub;
  final _places = NamedPlacesService();
  final _pendingStore = PendingEditStore();
  final _capture = QuickCaptureService();

  static const _titles = [
    AppStrings.mapTitle,
    AppStrings.groupsTitle,
    AppStrings.settingsTitle,
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ChatAlertService.instance.setShellTabIndex(_index);
    unawaited(ChatAlertService.instance.start());
    LocationShareSession.instance.attach();
    MapPlaceFocus.revision.addListener(_onMapFocusRequested);
    final bridge = QuickActionsBridge.instance;
    bridge.ensureListening();
    _quickSub = bridge.actions.listen(_routeNativeQuickAction);
    unawaited(_consumeNativeQuickAction());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    MapPlaceFocus.revision.removeListener(_onMapFocusRequested);
    unawaited(_quickSub?.cancel());
    LocationShareSession.instance.detach();
    unawaited(ChatAlertService.instance.stop());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // GF-76: nunca pausar el loop GPS en Android al ir a background.
    // Solo reforzar keep-alive; detach solo al salir de AppShell (logout).
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(ChatAlertService.instance.onForeground());
        LocationShareSession.instance.onAppResumed();
        unawaited(_consumeNativeQuickAction());
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        LocationShareSession.instance.onAppBackgrounded();
      case AppLifecycleState.detached:
        break;
    }
  }

  void _onMapFocusRequested() {
    if (!mounted || !MapPlaceFocus.hasPending) return;
    if (_index != 0) {
      setState(() => _index = 0);
    }
    ChatAlertService.instance.setShellTabIndex(0);
    unawaited(ChatAlertService.instance.ensureRunning());
  }

  Future<void> _consumeNativeQuickAction() async {
    final raw = await QuickActionsBridge.instance.takePendingAction();
    if (raw == null || !mounted) return;
    await _routeNativeQuickAction(raw);
  }

  Future<void> _routeNativeQuickAction(String raw) async {
    final kind = QuickActionsController.parseKind(raw);
    if (kind == null || !mounted || _quickBusy) return;
    _quickBusy = true;
    try {
      switch (kind) {
        case QuickActionKind.sos:
          await _routeSosToMap();
        case QuickActionKind.capture:
          await _handleCaptureShortcut();
        case QuickActionKind.editDraft:
          await _handleEditDraft();
      }
    } finally {
      _quickBusy = false;
    }
  }

  Future<void> _routeSosToMap() async {
    if (!mounted) return;
    if (_index != 0) {
      setState(() => _index = 0);
      ChatAlertService.instance.setShellTabIndex(0);
      unawaited(ChatAlertService.instance.ensureRunning());
    }
    GpsFmraApp.messengerKey.currentState?.showSnackBar(
      const SnackBar(content: Text(AppStrings.quickSosFromShortcut)),
    );
    // MapShellScreen escucha y ejecuta el mismo flujo de confirmación SOS.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      QuickActionsController.requestSos();
    });
  }

  Future<void> _handleCaptureShortcut() async {
    if (!mounted) return;
    try {
      final result = await _capture.captureAndSaveDraft();
      if (!mounted) return;
      // Notificación inmediata (bandeja) — tocar abre edición.
      unawaited(
        QuickActionsBridge.instance.showDraftSavedNotification(
          title: AppStrings.quickCaptureNotifTitle,
          body: AppStrings.quickCaptureNotifBody,
        ),
      );
      GpsFmraApp.messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: const Text(AppStrings.quickCaptureSaved),
          action: SnackBarAction(
            label: AppStrings.quickEditAction,
            onPressed: () {
              unawaited(_handleEditDraft(placeId: result.place.id, speak: false));
            },
          ),
          duration: const Duration(seconds: 8),
        ),
      );
      // Abre edición al momento para no depender solo del recordatorio.
      await _handleEditDraft(placeId: result.place.id, speak: false);
    } catch (e) {
      if (!mounted) return;
      final msg = e is StateError ? e.message : AppStrings.quickCaptureError;
      GpsFmraApp.messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  Future<void> _handleEditDraft({
    String? placeId,
    bool speak = true,
  }) async {
    if (!mounted) return;
    if (speak) {
      unawaited(
        QuickActionsBridge.instance.speakDraftReminder(
          text: AppStrings.quickDraftReminderSpeak,
        ),
      );
    }

    NamedPlace? place;
    final explicit = placeId?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      place = await _places.getById(explicit);
    }
    if (place == null) {
      final ids = await _pendingStore.listIds();
      for (final id in ids) {
        place = await _places.getById(id);
        if (place != null) break;
      }
    }
    if (!mounted) return;
    if (place == null) {
      await _pendingStore.clear();
      await QuickActionsBridge.instance.cancelDraftReminder();
      GpsFmraApp.messengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text(AppStrings.quickEditDraftEmpty)),
      );
      return;
    }

    final updated = await showEditNamedPlaceDialog(
      context: context,
      place: place,
      places: _places,
      store: _pendingStore,
    );
    if (!mounted) return;
    if (updated != null) {
      unawaited(QuickActionsBridge.instance.cancelDraftNotification());
      GpsFmraApp.messengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text(AppStrings.mapSavePlaceSaved)),
      );
    }
  }

  void _onTabSelected(int i) {
    setState(() => _index = i);
    ChatAlertService.instance.setShellTabIndex(i);
    // GF-71: al entrar a Grupos, quitar aviso flotante de chat si aún visible.
    if (i == 1) {
      GpsFmraApp.messengerKey.currentState?.clearSnackBars();
    }
    // Mapa, Grupos y Ajustes: reconecta Realtime + poll (el mapa no montado no debe cortar alertas).
    unawaited(ChatAlertService.instance.ensureRunning());
  }

  void _openPlaceOnMap(NamedPlace place) {
    MapPlaceFocus.request(
      MapPlaceFocusRequest(
        lat: place.lat,
        lon: place.lon,
        placeId: place.id,
        name: place.name,
      ),
    );
    setState(() => _index = 0);
    ChatAlertService.instance.setShellTabIndex(0);
    unawaited(ChatAlertService.instance.ensureRunning());
  }

  Future<void> _onRootBack() async {
    if (_exitGateBusy) return;
    _exitGateBusy = true;
    try {
      final required = await _exitPin.isRequired();
      if (!mounted) return;
      if (!required) {
        await SystemNavigator.pop();
        return;
      }
      final ok = await showExitPinChallenge(
        context: context,
        purpose: ExitPinPurpose.leaveApp,
        service: _exitPin,
      );
      if (!mounted) return;
      if (ok) {
        await SystemNavigator.pop();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      _exitGateBusy = false;
    }
  }

  Widget _bodyForIndex() {
    switch (_index) {
      case 0:
        return const MapShellScreen();
      case 1:
        return GroupsScreen(onOpenPlaceOnMap: _openPlaceOnMap);
      case 2:
      default:
        return const SettingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _onRootBack();
      },
      child: Scaffold(
        // Mapa: sin AppBar (franja propia). Grupos: AppBar propia (Unirme/Crear).
        // Ajustes: título shell.
        appBar: _index == 0 || _index == 1
            ? null
            : AppBar(title: Text(_titles[_index])),
        // Una sola pestaña montada: evita que MapLibre tape Grupos/Ajustes.
        body: _bodyForIndex(),
        // GF-71b: tab Grupos sin badge ni «Grupos (N)» — contadores viven en
        // mapa (toolbar/DM) y pills de lista; bandeja Android aparte.
        bottomNavigationBar: Material(
          color: AppColors.deepBlue,
          elevation: 8,
          child: SafeArea(
            top: false,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: AppColors.onDeep.withValues(alpha: 0.14),
                  ),
                ),
              ),
              child: NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _onTabSelected,
                backgroundColor: AppColors.deepBlue,
                surfaceTintColor: Colors.transparent,
                indicatorColor: AppColors.signalCyan,
                elevation: 0,
                height: 72,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.map_outlined),
                    selectedIcon: Icon(Icons.map),
                    label: AppStrings.navMap,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.groups_outlined),
                    selectedIcon: Icon(Icons.groups),
                    label: AppStrings.navGroups,
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings),
                    label: AppStrings.navSettings,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
