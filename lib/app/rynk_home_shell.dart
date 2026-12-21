import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/copy/sarcastic_copy.dart';
import '../core/services/christmas_gift_service.dart';
import '../core/services/dock_prefs_service.dart';
import '../core/services/feedback_service.dart';
import '../core/services/home_widget_service.dart';
import '../core/services/onboarding_service.dart';
import '../core/services/shake_detector_service.dart';
import '../core/state/rynk_controller.dart';
import '../core/theme/rynk_theme.dart';
import '../features/astronaut/astronaut_home_screen.dart';
import '../features/calendar/streak_calendar_screen.dart';
import '../features/capture/rynk_camera_screen.dart';
import '../features/constellation/annual_gift_teaser_dialog.dart';
import '../features/gallery/gallery_screen.dart';
import '../features/gallery/moment_viewer_screen.dart';
import '../features/onboarding/rynk_onboarding_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/wrapped/wrapped_screen.dart';
import '../shared/widgets/constellation_backdrop.dart';
import '../shared/widgets/rynk_dock.dart';
import '../shared/widgets/widget_pin_sheet.dart';

/// Contenedor principal de Rynk con navegación en cruz de 4 direcciones fluidas:
/// - Horizontal (`PageView` horizontal, `initialPage: 1`):
///   0 (Izquierda): Cámara · 1 (Centro): Columna Vertical · 2 (Derecha): Galería.
/// - Vertical (`PageView` vertical en la columna central, `initialPage: 1`):
///   0 (Arriba): Resúmenes (RynkWeek / RynkMonth / Rynkear) · 1 (Centro): Inicio · 2 (Abajo): Calendario.
/// - Botón Atrás de Android (`PopScope`): desde cualquiera de las 4 pantallas periféricas
///   o Configuración regresa primero de forma fluida a Inicio antes de preguntar si salir.
class RynkHomeShell extends StatefulWidget {
  const RynkHomeShell({
    super.key,
    required this.controller,
  });

  final RynkController controller;

  @override
  State<RynkHomeShell> createState() => _RynkHomeShellState();
}

class _RynkHomeShellState extends State<RynkHomeShell>
    with WidgetsBindingObserver {
  static const _widgetChannel =
      MethodChannel('com.shamynket.rynk/widget_launch');

  static const _dockItems = [
    RynkDockItem(
      icon: Icons.rocket_launch_outlined,
      selectedIcon: Icons.rocket_launch_rounded,
      label: 'Inicio',
    ),
    RynkDockItem(
      icon: Icons.favorite_border_rounded,
      selectedIcon: Icons.favorite_rounded,
      label: 'Galería',
    ),
    RynkDockItem(
      icon: Icons.calendar_month_outlined,
      selectedIcon: Icons.calendar_month_rounded,
      label: 'Calendario',
    ),
    RynkDockItem(
      icon: Icons.tune_outlined,
      selectedIcon: Icons.tune_rounded,
      label: 'Ajustes',
    ),
  ];

  // Horizontal: 0 = Cámara, 1 = Columna Central, 2 = Galería
  late final PageController _pageController;
  // Vertical (dentro de columna central): 0 = Resúmenes (Rynkear), 1 = Inicio, 2 = Calendario
  late final PageController _verticalPageController;

  int _currentHorizontalPage = 1;
  int _currentVerticalPage = 1;
  bool _cameraPageActive = false;

  bool _settingsOpen = false;
  final List<int> _navHistory = []; // 0=Inicio, 1=Galería, 2=Calendario, 3=Ajustes, 4=Resúmenes

  bool _checkedAnnualTeaser = false;
  bool _checkedWidgetInviteOnLaunch = false;
  bool _widgetInviteModalOpen = false;
  int _lastObservedMomentEventId = 0;
  bool _exitDialogOpen = false;
  bool _timeTravelOpen = false;
  bool? _manualExpandedOverride;
  DockDisplayMode? _lastObservedMode;
  late final ShakeDetectorService _shakeDetector;

  bool get _isOnHomeOrGallery =>
      !_settingsOpen &&
      ((_currentHorizontalPage == 1 && _currentVerticalPage == 1) ||
          _currentHorizontalPage == 2);

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 1);
    _verticalPageController = PageController(initialPage: 1);
    _pageController.addListener(_onPageScroll);
    _lastObservedMomentEventId = widget.controller.momentSavedEventId;
    widget.controller.addListener(_onControllerChangedForWidgetInvite);
    WidgetsBinding.instance.addObserver(this);
    _setupWidgetLaunchListener();
    _shakeDetector = ShakeDetectorService(onShake: _handleShakeToTimeTravel);
    _shakeDetector.start();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final handledWidgetAction = await _consumePendingWidgetAction();
      if (!handledWidgetAction) {
        await _maybeShowAnnualTeaser();
        await _maybeShowPeriodicWidgetInvite();
      }
    });
  }

  void _onControllerChangedForWidgetInvite() {
    final currentId = widget.controller.momentSavedEventId;
    if (currentId > _lastObservedMomentEventId) {
      _lastObservedMomentEventId = currentId;
      if (widget.controller.moments.length == 1) {
        Future<void>.delayed(const Duration(milliseconds: 1400), () async {
          if (!mounted || _widgetInviteModalOpen) return;
          final shouldShow = await HomeWidgetService.shouldShowWidgetInvite(
            totalMoments: widget.controller.moments.length,
            afterFirstMemory: true,
          );
          if (shouldShow && mounted && !_widgetInviteModalOpen) {
            _widgetInviteModalOpen = true;
            try {
              await showWidgetPinCenterSheet(
                context,
                controller: widget.controller,
                isInvitation: true,
              );
            } finally {
              _widgetInviteModalOpen = false;
            }
          }
        });
      }
    }
  }

  void _onPageScroll() {
    if (!_pageController.hasClients) return;
    final page = _pageController.page ?? 1.0;
    final shouldBeActive = !_settingsOpen && page < 0.85;
    if (shouldBeActive != _cameraPageActive && mounted) {
      setState(() => _cameraPageActive = shouldBeActive);
    }
  }

  void _setupWidgetLaunchListener() {
    _widgetChannel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetAction' && call.arguments is String) {
        _handleWidgetAction(call.arguments as String);
      }
    });
  }

  Future<void> _handleShakeToTimeTravel() async {
    if (!mounted || !_isOnHomeOrGallery || _timeTravelOpen) return;
    if (widget.controller.isLoading ||
        widget.controller.welcomeExperience.type ==
            WelcomeExperienceType.firstTimeOnboarding) {
      return;
    }
    if (ModalRoute.of(context)?.isCurrent != true) return;

    final randomMoment = widget.controller.pickRandomRevealedMoment();
    if (randomMoment == null) return;

    _timeTravelOpen = true;
    HapticFeedback.mediumImpact();
    FeedbackService.playAchievementUnlocked();
    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MomentViewerScreen(
            moment: randomMoment,
            controller: widget.controller,
          ),
        ),
      );
    } finally {
      _timeTravelOpen = false;
    }
  }

  void _handleWidgetAction(String action) {
    if (!mounted) return;
    if (action == 'capture_live') {
      _openLiveCamera();
      return;
    }
    if (action == 'open_calendar') {
      _openCalendarSmoothly();
      return;
    }
    if (action == 'open_gallery') {
      _animateToCrossPosition(2, targetVerticalPage: 1);
      return;
    }
    if (action.startsWith('open_moment:')) {
      final memoryId = action.substring('open_moment:'.length).trim();
      if (memoryId.isNotEmpty) {
        _openMomentById(memoryId);
      }
    }
  }

  void _openMomentById(String memoryId) {
    final target = widget.controller.findMomentById(memoryId);
    if (target != null && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MomentViewerScreen(
            moment: target,
            controller: widget.controller,
          ),
        ),
      );
    }
  }

  Future<bool> _consumePendingWidgetAction() async {
    try {
      final action =
          await _widgetChannel.invokeMethod<String>('consumePendingAction');
      if (action != null && action.isNotEmpty && mounted) {
        if (action.startsWith('open_moment:') && widget.controller.isLoading) {
          await Future<void>.delayed(const Duration(milliseconds: 450));
        }
        if (mounted) {
          _handleWidgetAction(action);
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  Future<void> _maybeShowPeriodicWidgetInvite() async {
    if (_checkedWidgetInviteOnLaunch || _widgetInviteModalOpen || !mounted) {
      return;
    }
    if (widget.controller.isLoading ||
        widget.controller.welcomeExperience.type ==
            WelcomeExperienceType.firstTimeOnboarding) {
      return;
    }
    _checkedWidgetInviteOnLaunch = true;
    final shouldShow = await HomeWidgetService.shouldShowWidgetInvite(
      totalMoments: widget.controller.moments.length,
    );
    if (shouldShow && mounted && !_widgetInviteModalOpen) {
      _widgetInviteModalOpen = true;
      try {
        await showWidgetPinCenterSheet(
          context,
          controller: widget.controller,
          isInvitation: true,
        );
      } finally {
        _widgetInviteModalOpen = false;
      }
    }
  }

  Future<void> _maybeShowAnnualTeaser() async {
    if (_checkedAnnualTeaser || !mounted) return;
    _checkedAnnualTeaser = true;
    final year = widget.controller.referenceNow.year;
    final alreadyShown = await ChristmasGiftService.hasSeenTeaserForYear(year);
    if (!alreadyShown && mounted) {
      await ChristmasGiftService.markTeaserShownForYear(year);
      if (mounted) {
        await showAnnualGiftTeaserModal(context, year: year);
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.reconcilePendingInBackground();
    }
  }

  @override
  void dispose() {
    _shakeDetector.dispose();
    widget.controller.removeListener(_onControllerChangedForWidgetInvite);
    _pageController.removeListener(_onPageScroll);
    _pageController.dispose();
    _verticalPageController.dispose();
    _widgetChannel.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  int get _activeDockIndex {
    if (_settingsOpen) return 3; // Ajustes
    if (_currentHorizontalPage == 2) return 1; // Galería
    if (_currentHorizontalPage == 1 && _currentVerticalPage == 2) {
      return 2; // Calendario
    }
    return 0; // Inicio (o Resúmenes)
  }

  void _pushHistory(int currentTab) {
    if (_navHistory.isEmpty || _navHistory.last != currentTab) {
      _navHistory.add(currentTab);
      if (_navHistory.length > 12) {
        _navHistory.removeAt(0);
      }
    }
  }

  void _animateToVerticalPage(int vPage) {
    if (_verticalPageController.hasClients) {
      _verticalPageController.animateToPage(
        vPage,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } else {
      setState(() => _currentVerticalPage = vPage);
    }
  }

  void _animateToCrossPosition(int hPage, {int targetVerticalPage = 1}) {
    if (_settingsOpen) {
      setState(() {
        _settingsOpen = false;
        _currentHorizontalPage = hPage;
        _currentVerticalPage = hPage == 1 ? targetVerticalPage : 1;
        _cameraPageActive = hPage == 0;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(hPage);
        }
        if (hPage == 1 && _verticalPageController.hasClients) {
          _verticalPageController.jumpToPage(targetVerticalPage);
        }
      });
      return;
    }

    if (hPage == 0 && !_cameraPageActive) {
      setState(() => _cameraPageActive = true);
    }

    // Si cambiamos horizontalmente fuera del centro, recentramos el eje vertical a Inicio (1)
    if (hPage != 1 && _currentVerticalPage != 1) {
      setState(() => _currentVerticalPage = 1);
      if (_verticalPageController.hasClients) {
        _verticalPageController.jumpToPage(1);
      }
    }

    if (_currentHorizontalPage == hPage) {
      if (hPage == 1) {
        _animateToVerticalPage(targetVerticalPage);
      }
      return;
    }

    if (_pageController.hasClients) {
      _pageController
          .animateToPage(
        hPage,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      )
          .then((_) {
        if (!mounted) return;
        if (hPage == 1 && _currentVerticalPage != targetVerticalPage) {
          _animateToVerticalPage(targetVerticalPage);
        }
      });
    } else {
      setState(() {
        _currentHorizontalPage = hPage;
        if (hPage == 1) _currentVerticalPage = targetVerticalPage;
      });
    }
  }

  void _openLiveCamera() {
    _animateToCrossPosition(0, targetVerticalPage: 1);
  }

  void _openSummariesSmoothly() {
    final prev = _activeDockIndex;
    _pushHistory(prev);
    _animateToCrossPosition(1, targetVerticalPage: 0);
  }

  void _openCalendarSmoothly() {
    final prev = _activeDockIndex;
    if (prev != 2) _pushHistory(prev);
    _animateToCrossPosition(1, targetVerticalPage: 2);
  }

  void _returnToHomeVertical() {
    _animateToVerticalPage(1);
  }

  void _selectDockTab(int dockIndex) {
    final prev = _activeDockIndex;
    if (dockIndex == 0) {
      if (prev != 0 || _currentVerticalPage != 1) _pushHistory(prev);
      _animateToCrossPosition(1, targetVerticalPage: 1);
      return;
    }
    if (dockIndex == 1) {
      if (prev != 1) _pushHistory(prev);
      _animateToCrossPosition(2, targetVerticalPage: 1);
      return;
    }
    if (dockIndex == 2) {
      _openCalendarSmoothly();
      return;
    }
    // Ajustes (3)
    if (_settingsOpen) return;
    _pushHistory(prev);
    setState(() {
      _settingsOpen = true;
      _cameraPageActive = false;
    });
  }

  void _navigateBack() {
    if (_settingsOpen) {
      final previous = _navHistory.isNotEmpty ? _navHistory.removeLast() : 0;
      if (previous == 1) {
        _animateToCrossPosition(2, targetVerticalPage: 1);
      } else if (previous == 2) {
        _animateToCrossPosition(1, targetVerticalPage: 2);
      } else if (previous == 4) {
        _animateToCrossPosition(1, targetVerticalPage: 0);
      } else {
        _animateToCrossPosition(1, targetVerticalPage: 1);
      }
      return;
    }

    // Desde Resúmenes (vertical 0) o Calendario (vertical 2), regresar primero a Inicio (vertical 1)
    if (_currentHorizontalPage == 1 && _currentVerticalPage != 1) {
      _returnToHomeVertical();
      return;
    }

    // Desde Cámara (horizontal 0) o Galería (horizontal 2), regresar primero a Inicio (horizontal 1)
    if (_currentHorizontalPage != 1) {
      _animateToCrossPosition(1, targetVerticalPage: 1);
    }
  }

  Future<void> _handleSystemBack() async {
    if (_settingsOpen ||
        _currentHorizontalPage != 1 ||
        _currentVerticalPage != 1) {
      _navigateBack();
      return;
    }

    if (_exitDialogOpen || !mounted) return;
    _exitDialogOpen = true;
    final message = SarcasticCopy.randomExitPrompt();

    try {
      final shouldExit = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: RynkColors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(
              color: RynkColors.purpleBright.withValues(alpha: 0.65),
            ),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.rocket_launch_rounded,
                color: RynkColors.lavenderSoft,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '¿Abandonando la misión?',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
          content: Text(
            message,
            style: const TextStyle(
              color: RynkColors.textSecondary,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(
                'Salir de Rynk',
                style: TextStyle(color: RynkColors.textMuted),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Me quedo aquí'),
            ),
          ],
        ),
      );

      if (shouldExit == true) {
        SystemNavigator.pop();
      }
    } finally {
      _exitDialogOpen = false;
    }
  }

  bool _resolveDockExpanded({
    required DockDisplayMode mode,
    required bool isLandscape,
  }) {
    if (_manualExpandedOverride != null) {
      return _manualExpandedOverride!;
    }
    return switch (mode) {
      DockDisplayMode.alwaysExpanded => true,
      DockDisplayMode.alwaysCompact => false,
      DockDisplayMode.expandedLandscapeOnly => isLandscape,
      DockDisplayMode.expandedPortraitOnly => !isLandscape,
      DockDisplayMode.hidden => false,
    };
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleSystemBack();
      },
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          if (!widget.controller.isLoading &&
              widget.controller.welcomeExperience.type ==
                  WelcomeExperienceType.firstTimeOnboarding) {
            return RynkOnboardingScreen(
              controller: widget.controller,
              onFinished: widget.controller.completeWelcomeExperience,
            );
          }

          final dockSettings = widget.controller.dockSettings;
          if (_lastObservedMode != dockSettings.mode) {
            _lastObservedMode = dockSettings.mode;
            _manualExpandedOverride = null;
          }
          // Ocultamos el Dock en Cámara para experiencia inmersiva limpia
          final dockVisible = dockSettings.mode != DockDisplayMode.hidden &&
              !(!_settingsOpen && _currentHorizontalPage == 0);

          return LayoutBuilder(
            builder: (context, constraints) {
              final mq = MediaQuery.of(context);
              final isTablet =
                  mq.size.shortestSide >= 600 || constraints.maxWidth >= 720;
              final isLandscape = constraints.maxWidth > constraints.maxHeight;
              final isExpanded = _resolveDockExpanded(
                mode: dockSettings.mode,
                isLandscape: isLandscape,
              );

              final leftDockInset =
                  (dockVisible && isTablet) ? (isExpanded ? 156.0 : 86.0) : 0.0;
              final bottomDockInset = (dockVisible && !isTablet) ? 84.0 : 0.0;

              final isCameraPage =
                  !_settingsOpen && _currentHorizontalPage == 0;

              return Scaffold(
                backgroundColor: RynkColors.pitchBlack,
                body: ConstellationBackdrop(
                  specialEvent: widget.controller.todayEvent,
                  child: SafeArea(
                    top: !isCameraPage,
                    bottom: !isCameraPage,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        AnimatedPadding(
                          duration: const Duration(milliseconds: 240),
                          curve: Curves.easeOutCubic,
                          padding: EdgeInsets.only(
                            left: leftDockInset,
                            bottom: bottomDockInset,
                          ),
                          child: widget.controller.isLoading
                              ? const Center(child: CircularProgressIndicator())
                              : _settingsOpen
                                  ? SettingsScreen(
                                      controller: widget.controller,
                                      onBackToHome:
                                          dockVisible ? null : _navigateBack,
                                    )
                                  : PageView(
                                      key: const PageStorageKey<String>(
                                        'rynk_horizontal_cross_shell',
                                      ),
                                      controller: _pageController,
                                      // El deslizamiento horizontal Cámara <-> Galería solo actúa en Inicio (vertical 1)
                                      // para no interferir con tarjetas 16:9 de Rynkear ni con el Calendario.
                                      physics: _currentVerticalPage == 1
                                          ? const BouncingScrollPhysics()
                                          : const NeverScrollableScrollPhysics(),
                                      onPageChanged: (page) {
                                        setState(() {
                                          _currentHorizontalPage = page;
                                          _cameraPageActive = page == 0;
                                        });
                                      },
                                      children: [
                                        // Izquierda (0): Cámara en vivo
                                        RynkCameraScreen(
                                          controller: widget.controller,
                                          isEmbedded: true,
                                          isActive: _cameraPageActive,
                                          onBackToHome: () =>
                                              _animateToCrossPosition(
                                            1,
                                            targetVerticalPage: 1,
                                          ),
                                        ),
                                        // Centro (1): PageView vertical de 3 páginas (initialPage: 1)
                                        // 0 (Arriba): RynkWeek / RynkMonth / Rynkear
                                        // 1 (Centro): Astronauta (Inicio)
                                        // 2 (Abajo): Calendario vertical infinito
                                        PageView(
                                          key: const PageStorageKey<String>(
                                            'rynk_vertical_cross_shell',
                                          ),
                                          controller: _verticalPageController,
                                          scrollDirection: Axis.vertical,
                                          physics:
                                              const BouncingScrollPhysics(),
                                          onPageChanged: (vPage) {
                                            if (vPage != _currentVerticalPage) {
                                              setState(
                                                () =>
                                                    _currentVerticalPage = vPage,
                                              );
                                            }
                                          },
                                          children: [
                                            RynkSummariesScreen(
                                              controller: widget.controller,
                                              isEmbedded: true,
                                              onBackToHome:
                                                  _returnToHomeVertical,
                                            ),
                                            AstronautHomeScreen(
                                              controller: widget.controller,
                                              onOpenCapture: () =>
                                                  _animateToCrossPosition(
                                                0,
                                                targetVerticalPage: 1,
                                              ),
                                              onOpenGallery: () =>
                                                  _animateToCrossPosition(
                                                2,
                                                targetVerticalPage: 1,
                                              ),
                                              onOpenCalendar:
                                                  _openCalendarSmoothly,
                                              onOpenSettings: () =>
                                                  _selectDockTab(3),
                                              onOpenSummaries:
                                                  _openSummariesSmoothly,
                                            ),
                                            StreakCalendarScreen(
                                              controller: widget.controller,
                                              onOpenCapture: _openLiveCamera,
                                              onBackToHome: dockVisible
                                                  ? null
                                                  : _returnToHomeVertical,
                                              onPullDownToHome:
                                                  _returnToHomeVertical,
                                            ),
                                          ],
                                        ),
                                        // Derecha (2): Galería de Corazones
                                        GalleryScreen(
                                          controller: widget.controller,
                                          onOpenCapture: () =>
                                              _animateToCrossPosition(
                                            0,
                                            targetVerticalPage: 1,
                                          ),
                                          onOpenWrapped: _openSummariesSmoothly,
                                          onBackToHome: () =>
                                              _animateToCrossPosition(
                                            1,
                                            targetVerticalPage: 1,
                                          ),
                                        ),
                                      ],
                                    ),
                        ),
                        if (dockVisible && isTablet)
                          Positioned(
                            left: 16,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: RynkFloatingDock(
                                items: _dockItems,
                                selectedIndex: _activeDockIndex,
                                onSelected: _selectDockTab,
                                isVertical: true,
                                isExpanded: isExpanded,
                                showToggleButton:
                                    !dockSettings.hideToggleButton,
                                onToggleExpand: () {
                                  setState(() {
                                    _manualExpandedOverride = !isExpanded;
                                  });
                                },
                              ),
                            ),
                          ),
                        if (dockVisible && !isTablet)
                          Positioned(
                            left: 16,
                            right: 16,
                            bottom: 14,
                            child: Center(
                              child: RynkFloatingDock(
                                items: _dockItems,
                                selectedIndex: _activeDockIndex,
                                onSelected: _selectDockTab,
                                isVertical: false,
                                isExpanded: isExpanded,
                                showToggleButton: false,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
