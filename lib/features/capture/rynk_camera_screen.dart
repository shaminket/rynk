import 'dart:async';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/calendar/special_dates.dart';
import '../../core/filters/rynk_filters.dart';
import '../../core/services/camera_photo_baker.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/weekly_mission_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../shared/widgets/rynk_heart.dart';
import 'heart_crop_editor_screen.dart';
import 'moment_registration_screen.dart';

/// Cámara inmersiva de Rynk:
/// - Cero botones de filtros: 12 filtros + Original mediante deslizamiento vertical sobre el visor
///   (arriba: 6 filtros Hora & Paleta Rynk; abajo: 6 filtros Atmosféricos) con etiqueta flotante 1.2s.
/// - Vertical (celular y tablet): encuadre máximo sin barras negras, controles en píldora Dock macOS
///   y control de brillo/exposición invisible al tocar o mantener presionado sobre el visor.
/// - Horizontal en tablet: visor a la izquierda con proporción vertical fija 3:4 + panel lateral
///   morado oscuro profundo a la derecha al alcance del pulgar.
/// - Totalmente compatible con el PageView horizontal para volver a Inicio.
class RynkCameraScreen extends StatefulWidget {
  const RynkCameraScreen({
    super.key,
    required this.controller,
    this.returnPhotoOnly = false,
    this.isEmbedded = false,
    this.isActive = true,
    this.onBackToHome,
  });

  final RynkController controller;
  final bool returnPhotoOnly;
  final bool isEmbedded;
  final bool isActive;
  final VoidCallback? onBackToHome;

  @override
  State<RynkCameraScreen> createState() => _RynkCameraScreenState();
}

class _RynkCameraScreenState extends State<RynkCameraScreen> {
  static const _volumeShutterChannel =
      MethodChannel('com.shamynket.rynk/volume_shutter');

  List<CameraDescription> _cameras = [];
  CameraController? _cameraController;
  int _selectedCameraIndex = 0;
  bool _isInitializing = false;
  bool _isCapturing = false;
  bool _isLandscapeTabletLayout = false;
  bool _isSubRouteOpen = false;
  String? _errorMessage;

  FlashMode _flashMode = FlashMode.off;
  double _minExposure = -2.0;
  double _maxExposure = 2.0;
  double _currentExposure = 0.0;

  // Índice con signo: 0 = Original, +1..+6 = Hora & Paleta, -1..-6 = Atmosférica.
  int _filterSignedIndex = 0;
  RynkPhotoFilter get _selectedFilter =>
      RynkFilters.bySwipeIndex(_filterSignedIndex);

  // Etiqueta flotante ultra discreta al cambiar filtro (1.2s).
  bool _showFilterLabel = false;
  Timer? _filterLabelTimer;
  double _verticalDragAccum = 0.0;

  // Reloj en vivo para sello "Momento en vivo" y filtros con hora.
  DateTime _liveClock = DateTime.now();
  Timer? _clockTimer;

  // Enfoque + control de exposición invisible (vertical).
  Offset? _focusUiPoint;
  bool _showExposureOverlay = false;
  Timer? _exposureHideTimer;
  double _longPressStartY = 0.0;
  double _longPressStartExposure = 0.0;

  @override
  void initState() {
    super.initState();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      if (now.minute != _liveClock.minute || now.second != _liveClock.second) {
        setState(() => _liveClock = now);
      }
    });
    _setupVolumeShutterChannel();
    _syncVolumeShutterEnabled();
    if (widget.isActive) {
      _initCameras();
    }
  }

  void _setupVolumeShutterChannel() {
    _volumeShutterChannel.setMethodCallHandler((call) async {
      if (call.method == 'onVolumeShutterPressed' &&
          mounted &&
          widget.isActive &&
          !_isSubRouteOpen &&
          !_isCapturing) {
        await _capturePhoto(enforcePortraitRatio: _isLandscapeTabletLayout);
      }
    });
  }

  Future<void> _syncVolumeShutterEnabled({bool? overrideEnabled}) async {
    final enabled = overrideEnabled ?? (widget.isActive && !_isSubRouteOpen);
    try {
      await _volumeShutterChannel.invokeMethod<void>('setEnabled', enabled);
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant RynkCameraScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      _syncVolumeShutterEnabled();
      _initCameras();
    } else if (oldWidget.isActive && !widget.isActive) {
      _syncVolumeShutterEnabled(overrideEnabled: false);
      _releaseCamera();
    }
  }

  Future<void> _releaseCamera() async {
    final ctrl = _cameraController;
    _cameraController = null;
    if (mounted) {
      setState(() => _isInitializing = false);
    }
    await ctrl?.dispose();
  }

  Future<void> _initCameras() async {
    if (_cameraController != null || _isInitializing) return;
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });
    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (!mounted || !widget.isActive) {
        if (mounted) setState(() => _isInitializing = false);
        return;
      }
      if (_cameras.isEmpty) {
        setState(() {
          _errorMessage = 'No se encontró ninguna cámara en este dispositivo.';
          _isInitializing = false;
        });
        return;
      }
      await _startCamera(_selectedCameraIndex);
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'No se pudo iniciar la cámara: $e';
          _isInitializing = false;
        });
      }
    }
  }

  Future<void> _startCamera(int index) async {
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    await _cameraController?.dispose();
    _cameraController = null;

    if (!mounted || !widget.isActive) {
      if (mounted) setState(() => _isInitializing = false);
      return;
    }

    final controller = CameraController(
      _cameras[index],
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    try {
      await controller.initialize();
      final minExp = await controller.getMinExposureOffset();
      final maxExp = await controller.getMaxExposureOffset();
      await controller.setFlashMode(_flashMode);

      if (!mounted || !widget.isActive) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _minExposure = minExp;
        _maxExposure = maxExp;
        _currentExposure = 0.0;
        _isInitializing = false;
      });
    } catch (e) {
      await controller.dispose();
      if (mounted) {
        setState(() {
          _errorMessage = 'Permiso o error de cámara: $e';
          _isInitializing = false;
        });
      }
    }
  }

  Future<void> _toggleCamera() async {
    if (_cameras.length < 2) return;
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _startCamera(_selectedCameraIndex);
  }

  Future<void> _cycleFlash() async {
    final cam = _cameraController;
    if (cam == null) return;
    final next = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.always,
      _ => FlashMode.off,
    };
    try {
      await cam.setFlashMode(next);
      setState(() => _flashMode = next);
    } catch (_) {}
  }

  Future<void> _setExposure(double value) async {
    final cam = _cameraController;
    if (cam == null || _maxExposure <= _minExposure) return;
    final clamped = value.clamp(_minExposure, _maxExposure);
    setState(() => _currentExposure = clamped);
    try {
      await cam.setExposureOffset(clamped);
    } catch (_) {}
  }

  /// Cambia de filtro con deslizamiento vertical:
  /// - `stepUp = true` (deslizar de abajo hacia arriba): avanza hacia la Colección Hora & Paleta (+1..+6)
  /// - `stepUp = false` (deslizar de arriba hacia abajo): avanza hacia la Colección Atmosférica (-1..-6)
  void _stepFilter({required bool stepUp}) {
    FeedbackService.playCalendarHeartTap();
    final maxTime = RynkFilters.timePaletteFilters.length;
    final maxAtmo = RynkFilters.atmosphericFilters.length;

    int next = _filterSignedIndex + (stepUp ? 1 : -1);
    if (next > maxTime) {
      next = 0;
    } else if (next < -maxAtmo) {
      next = 0;
    }

    _filterLabelTimer?.cancel();
    setState(() {
      _filterSignedIndex = next;
      _showFilterLabel = true;
    });
    _filterLabelTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) {
        setState(() => _showFilterLabel = false);
      }
    });
  }

  void _scheduleHideExposure({Duration delay = const Duration(seconds: 1)}) {
    _exposureHideTimer?.cancel();
    _exposureHideTimer = Timer(delay, () {
      if (mounted) {
        setState(() => _showExposureOverlay = false);
      }
    });
  }

  Future<void> _handleTapToFocus(
    TapUpDetails details,
    Size viewfinderSize, {
    required bool showMicroExposure,
  }) async {
    final cam = _cameraController;
    if (cam == null || !cam.value.isInitialized) return;

    final local = details.localPosition;
    final nx = (local.dx / viewfinderSize.width).clamp(0.0, 1.0);
    final ny = (local.dy / viewfinderSize.height).clamp(0.0, 1.0);

    try {
      await cam.setFocusPoint(Offset(nx, ny));
      await cam.setExposurePoint(Offset(nx, ny));
    } catch (_) {}

    if (!mounted) return;
    _exposureHideTimer?.cancel();
    setState(() {
      _focusUiPoint = local;
      _showExposureOverlay = showMicroExposure;
    });
    _scheduleHideExposure(delay: const Duration(milliseconds: 1800));
  }

  void _handleLongPressStart(
    LongPressStartDetails details,
    Size viewfinderSize,
  ) {
    final cam = _cameraController;
    if (cam == null || !cam.value.isInitialized) return;
    HapticFeedback.lightImpact();

    final local = details.localPosition;
    final nx = (local.dx / viewfinderSize.width).clamp(0.0, 1.0);
    final ny = (local.dy / viewfinderSize.height).clamp(0.0, 1.0);
    cam.setFocusPoint(Offset(nx, ny)).catchError((_) {});
    cam.setExposurePoint(Offset(nx, ny)).catchError((_) {});

    _exposureHideTimer?.cancel();
    _longPressStartY = local.dy;
    _longPressStartExposure = _currentExposure;

    setState(() {
      _focusUiPoint = local;
      _showExposureOverlay = true;
    });
  }

  void _handleLongPressMove(LongPressMoveUpdateDetails details) {
    if (_maxExposure <= _minExposure) return;
    final deltaY = _longPressStartY - details.localPosition.dy;
    final range = _maxExposure - _minExposure;
    final nextExposure = _longPressStartExposure + (deltaY / 180.0) * range;
    _setExposure(nextExposure);
  }

  void _handleLongPressEnd(LongPressEndDetails details) {
    _scheduleHideExposure(delay: const Duration(seconds: 1));
  }

  void _handleClose() {
    if (widget.isEmbedded) {
      widget.onBackToHome?.call();
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _capturePhoto({required bool enforcePortraitRatio}) async {
    final cam = _cameraController;
    if (cam == null || !cam.value.isInitialized || _isCapturing) return;

    setState(() => _isCapturing = true);
    FeedbackService.playCameraShutter();
    try {
      final shot = await cam.takePicture();
      final captureTime = DateTime.now();
      if (_selectedFilter.id == 'atmo_noir_espacial') {
        await WeeklyMissionService.recordNoirFilterUsed(captureTime);
      }

      final bakedPath = await CameraPhotoBaker.bakeCapturedPhoto(
        sourcePath: shot.path,
        filter: _selectedFilter,
        capturedAt: captureTime,
        enforcePortraitRatio: enforcePortraitRatio,
      );

      if (!mounted) return;
      if (widget.returnPhotoOnly) {
        Navigator.of(context).pop<String>(bakedPath);
        return;
      }

      // Desactivamos temporalmente el disparo por volumen mientras se registra el momento.
      _isSubRouteOpen = true;
      await _syncVolumeShutterEnabled(overrideEnabled: false);
      if (!mounted) return;

      // El filtro, tinte, viñeta y sello de hora ya quedaron aplicados en la imagen guardada.
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => MomentRegistrationScreen(
            controller: widget.controller,
            sourcePhotoPath: bakedPath,
            isLiveMoment: true,
            filterId: 'natural',
            cropOffsetX: 0.0,
            cropOffsetY: 0.0,
            cropScale: 1.0,
          ),
        ),
      );
      _isSubRouteOpen = false;
      if (mounted) {
        await _syncVolumeShutterEnabled();
      }
      if (saved == true && mounted) {
        if (widget.isEmbedded) {
          widget.onBackToHome?.call();
        } else {
          Navigator.of(context).pop(true);
        }
      }
    } catch (e) {
      _isSubRouteOpen = false;
      if (mounted) {
        await _syncVolumeShutterEnabled();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al capturar foto: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _openGalleryFromCamera() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    _isSubRouteOpen = true;
    await _syncVolumeShutterEnabled(overrideEnabled: false);
    if (!mounted) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => HeartCropEditorScreen(
          controller: widget.controller,
          sourcePhotoPath: picked.path,
        ),
      ),
    );
    _isSubRouteOpen = false;
    if (mounted) {
      await _syncVolumeShutterEnabled();
    }
    if (saved == true && mounted) {
      if (widget.isEmbedded) {
        widget.onBackToHome?.call();
      } else {
        Navigator.of(context).pop(true);
      }
    }
  }

  @override
  void dispose() {
    _syncVolumeShutterEnabled(overrideEnabled: false);
    _volumeShutterChannel.setMethodCallHandler(null);
    _filterLabelTimer?.cancel();
    _exposureHideTimer?.cancel();
    _clockTimer?.cancel();
    _cameraController?.dispose();
    super.dispose();
  }

  IconData get _flashIcon => switch (_flashMode) {
        FlashMode.always => Icons.flash_on_rounded,
        FlashMode.auto => Icons.flash_auto_rounded,
        _ => Icons.flash_off_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final special = SpecialDatesCalendar.forDate(widget.controller.referenceNow);
    final accent =
        special?.accentColor ?? widget.controller.heartFramePalette.accent;
    final stampText =
        DateFormat('d MMM yyyy · HH:mm', 'es_MX').format(_liveClock);
    final liveHourText = DateFormat('HH:mm').format(_liveClock);

    final body = _errorMessage != null
        ? _buildErrorView()
        : LayoutBuilder(
            builder: (context, constraints) {
              final mq = MediaQuery.of(context);
              final isLandscapeTablet =
                  constraints.maxWidth > constraints.maxHeight &&
                      (mq.size.shortestSide >= 560 ||
                          constraints.maxWidth >= 760);
              _isLandscapeTabletLayout = isLandscapeTablet;

              if (isLandscapeTablet) {
                return _buildTabletLandscapeLayout(
                  accent: accent,
                  special: special,
                  stampText: stampText,
                  liveHourText: liveHourText,
                );
              }
              return _buildPortraitFullScreenLayout(
                accent: accent,
                special: special,
                stampText: stampText,
                liveHourText: liveHourText,
              );
            },
          );

    if (widget.isEmbedded) {
      return ColoredBox(
        color: RynkColors.pitchBlack,
        child: body,
      );
    }

    return Scaffold(
      backgroundColor: RynkColors.pitchBlack,
      body: body,
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_off_rounded,
              color: RynkColors.lavenderGlow,
              size: 48,
            ),
            const SizedBox(height: 14),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: RynkColors.textSecondary),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _handleClose,
              child: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }

  /// Versión Vertical (celular y tablet): visor de pantalla completa sin barras negras,
  /// Dock translúcido estilo macOS flotando abajo y brillo/exposición invisible.
  Widget _buildPortraitFullScreenLayout({
    required Color accent,
    required SpecialDateEvent? special,
    required String stampText,
    required String liveHourText,
  }) {
    final pad = MediaQuery.of(context).padding;
    final topPad = pad.top + 10.0;
    final bottomPad = pad.bottom + 18.0;

    return Stack(
      fit: StackFit.expand,
      children: [
        // Visor a pantalla completa (sin barras negras)
        _buildInteractiveViewfinder(
          accent: accent,
          liveHourText: liveHourText,
          enableInvisibleExposure: true,
        ),

        // Controles superiores flotantes (sin barra negra opaca)
        Positioned(
          top: topPad,
          left: 14,
          right: 14,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _GlassCircleButton(
                    icon: widget.isEmbedded
                        ? Icons.arrow_forward_rounded
                        : Icons.close_rounded,
                    tooltip:
                        widget.isEmbedded ? 'Volver al Astronauta' : 'Cerrar',
                    onTap: _handleClose,
                  ),
                  Expanded(
                    child: Center(
                      child: _LiveMomentBadge(
                        stampText: stampText,
                        accent: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
              if (special != null) ...[
                const SizedBox(height: 8),
                _SpecialDatePill(special: special, accent: accent),
              ],
            ],
          ),
        ),

        // Píldora flotante estilo Dock de macOS sobre el visor
        Positioned(
          left: 16,
          right: 16,
          bottom: bottomPad,
          child: Center(
            child: _buildMacOsCameraDock(accent: accent),
          ),
        ),
      ],
    );
  }

  /// Versión Horizontal en Tablet: visor a la izquierda con proporción vertical fija 3:4
  /// + panel lateral morado oscuro profundo a la derecha al alcance del pulgar.
  Widget _buildTabletLandscapeLayout({
    required Color accent,
    required SpecialDateEvent? special,
    required String stampText,
    required String liveHourText,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final topPad = MediaQuery.of(context).padding.top + 12.0;

    return Row(
      children: [
        // Lado izquierdo: visor con proporción vertical fija (3:4) idéntica a retrato
        Expanded(
          flex: 6,
          child: Container(
            color: RynkColors.pitchBlack,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            alignment: Alignment.center,
            child: AspectRatio(
              aspectRatio: CameraPhotoBaker.portraitAspectRatio,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildInteractiveViewfinder(
                      accent: accent,
                      liveHourText: liveHourText,
                      enableInvisibleExposure: false,
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 12,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _LiveMomentBadge(
                            stampText: stampText,
                            accent: accent,
                          ),
                          if (special != null) ...[
                            const SizedBox(height: 6),
                            _SpecialDatePill(special: special, accent: accent),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),

        // Lado derecho: panel lateral morado oscuro profundo / obsidiana
        Expanded(
          flex: 4,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(const Color(0xFF170B2B), scheme.primary, 0.16)!,
                  const Color(0xFF110821),
                  const Color(0xFF0C0618),
                ],
              ),
              border: Border(
                left: BorderSide(
                  color: scheme.secondary.withValues(alpha: 0.24),
                  width: 1.2,
                ),
              ),
            ),
            padding: EdgeInsets.fromLTRB(22, topPad, 22, 20),
            child: Column(
              children: [
                // Encabezado del panel lateral
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Cámara Rynk',
                      style: TextStyle(
                        color: scheme.secondary.withValues(alpha: 0.92),
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    _GlassCircleButton(
                      icon: widget.isEmbedded
                          ? Icons.arrow_forward_rounded
                          : Icons.close_rounded,
                      tooltip:
                          widget.isEmbedded ? 'Volver al Astronauta' : 'Cerrar',
                      onTap: _handleClose,
                    ),
                  ],
                ),

                const Spacer(),

                // Flash y cambio de cámara
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _SidePanelActionButton(
                      icon: _flashIcon,
                      label: switch (_flashMode) {
                        FlashMode.always => 'Flash Sí',
                        FlashMode.auto => 'Auto',
                        _ => 'Sin flash',
                      },
                      active: _flashMode != FlashMode.off,
                      accent: accent,
                      onTap: _cycleFlash,
                    ),
                    _SidePanelActionButton(
                      icon: Icons.cameraswitch_rounded,
                      label: 'Girar',
                      active: false,
                      accent: accent,
                      onTap: _toggleCamera,
                    ),
                  ],
                ),

                const SizedBox(height: 26),

                // Botón de disparo (corazón característico) en zona cómoda del pulgar
                _HeartShutterButton(
                  accent: accent,
                  isCapturing: _isCapturing,
                  size: 84,
                  onTap: () => _capturePhoto(enforcePortraitRatio: true),
                ),

                const SizedBox(height: 26),

                // Control discreto de brillo / exposición
                if (_maxExposure > _minExposure && _cameraController != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1238).withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: scheme.secondary.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.wb_sunny_outlined,
                          size: 16,
                          color: scheme.secondary,
                        ),
                        Expanded(
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 2.5,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14,
                              ),
                            ),
                            child: Slider(
                              value: _currentExposure.clamp(
                                _minExposure,
                                _maxExposure,
                              ),
                              min: _minExposure,
                              max: _maxExposure,
                              activeColor: accent,
                              inactiveColor:
                                  scheme.secondary.withValues(alpha: 0.20),
                              onChanged: _setExposure,
                            ),
                          ),
                        ),
                        Text(
                          _currentExposure.toStringAsFixed(1),
                          style: const TextStyle(
                            color: RynkColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),

                const Spacer(),

                // Acceso rápido a subir foto de galería
                if (!widget.returnPhotoOnly)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _openGalleryFromCamera,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: RynkColors.lavenderSoft,
                        backgroundColor:
                            const Color(0xFF21133C).withValues(alpha: 0.55),
                        side: BorderSide(
                          color: accent.withValues(alpha: 0.55),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text(
                        'Subir de galería',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Visor interactivo compartido (gesto vertical de 12 filtros, guía de corazón,
  /// sello de hora en vivo, etiqueta flotante 1.2s y enfoque/exposición invisible).
  Widget _buildInteractiveViewfinder({
    required Color accent,
    required String liveHourText,
    required bool enableInvisibleExposure,
  }) {
    final filter = _selectedFilter;

    return LayoutBuilder(
      builder: (context, box) {
        final vfSize = Size(box.maxWidth, box.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) => _handleTapToFocus(
            details,
            vfSize,
            showMicroExposure: enableInvisibleExposure,
          ),
          onLongPressStart: enableInvisibleExposure
              ? (details) => _handleLongPressStart(details, vfSize)
              : null,
          onLongPressMoveUpdate:
              enableInvisibleExposure ? _handleLongPressMove : null,
          onLongPressEnd: enableInvisibleExposure ? _handleLongPressEnd : null,
          onVerticalDragStart: (_) => _verticalDragAccum = 0.0,
          onVerticalDragUpdate: (details) {
            _verticalDragAccum += details.delta.dy;
          },
          onVerticalDragEnd: (details) {
            final vy = details.primaryVelocity ?? 0.0;
            if (vy < -180 || _verticalDragAccum < -40) {
              _stepFilter(stepUp: true);
            } else if (vy > 180 || _verticalDragAccum > 40) {
              _stepFilter(stepUp: false);
            }
            _verticalDragAccum = 0.0;
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Feed de cámara con filtro en tiempo real
              if (!widget.isActive)
                const ColoredBox(
                  color: RynkColors.obsidian,
                  child: Center(
                    child: MetallicPurpleHeart(size: 54),
                  ),
                )
              else if (_isInitializing || _cameraController == null)
                const ColoredBox(
                  color: RynkColors.obsidian,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: RynkColors.purpleBright,
                    ),
                  ),
                )
              else
                _buildProportionalCameraPreview(
                  controller: _cameraController!,
                  colorFilter: filter.colorFilter,
                ),

              // Tinte suave del filtro activo
              if (filter.tintColor != null && filter.tintOpacity > 0)
                IgnorePointer(
                  child: ColoredBox(
                    color: filter.tintColor!
                        .withValues(alpha: filter.tintOpacity),
                  ),
                ),

              // Viñeta cinematográfica (Eclipse)
              if (filter.hasVignette)
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.78,
                        stops: const [0.35, 0.72, 1.0],
                        colors: [
                          Colors.transparent,
                          const Color(0xFF070510).withValues(alpha: 0.38),
                          const Color(0xFF04030A).withValues(alpha: 0.84),
                        ],
                      ),
                    ),
                  ),
                ),

              // Guía de corazón en tiempo real
              IgnorePointer(
                child: CustomPaint(
                  painter: RynkHeartGuidePainter(accentColor: accent),
                ),
              ),

              // Sello discreto de hora en vivo (Colección Hora & Paleta Rynk)
              if (filter.showTimeStamp)
                IgnorePointer(
                  child: Align(
                    alignment: const Alignment(0, 0.44),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A0716).withValues(alpha: 0.56),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: (filter.tintColor ?? RynkColors.lavenderSoft)
                              .withValues(alpha: 0.58),
                        ),
                      ),
                      child: Text(
                        liveHourText,
                        style: const TextStyle(
                          color: Color(0xFFF5F3FF),
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2.0,
                        ),
                      ),
                    ),
                  ),
                ),

              // Etiqueta flotante ultra discreta del filtro (1.2s y desaparece)
              IgnorePointer(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _showFilterLabel ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0B0816)
                                .withValues(alpha: 0.68),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: (filter.tintColor ?? accent)
                                  .withValues(alpha: 0.52),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (filter.showTimeStamp) ...[
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 14,
                                  color: filter.tintColor ??
                                      RynkColors.lavenderSoft,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                filter.name,
                                style: const TextStyle(
                                  color: RynkColors.lavenderSoft,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Enfoque + micro-indicador vertical invisible de exposición (vertical)
              if (enableInvisibleExposure && _focusUiPoint != null)
                _buildInvisibleExposureOverlay(
                  point: _focusUiPoint!,
                  viewfinderSize: vfSize,
                  accent: accent,
                ),
            ],
          ),
        );
      },
    );
  }

  /// Renderiza el visor respetando siempre la proporción real del sensor (`previewSize`)
  /// tanto en vertical como en horizontal, recortando con `BoxFit.cover` dentro de `ClipRect`
  /// para evitar cualquier estiramiento o aplastamiento.
  Widget _buildProportionalCameraPreview({
    required CameraController controller,
    required ColorFilter colorFilter,
  }) {
    final previewSize = controller.value.previewSize;
    final isLandscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final rawW = previewSize?.width ?? 1280.0;
    final rawH = previewSize?.height ?? 720.0;
    final longSide = rawW >= rawH ? rawW : rawH;
    final shortSide = rawW >= rawH ? rawH : rawW;
    final displayW = isLandscape ? longSide : shortSide;
    final displayH = isLandscape ? shortSide : longSide;

    return ClipRect(
      child: ColorFiltered(
        colorFilter: colorFilter,
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: displayW,
            height: displayH,
            child: CameraPreview(controller),
          ),
        ),
      ),
    );
  }

  /// Retícula de enfoque + micro-barra vertical de exposición junto al punto tocado.
  /// Desaparece automáticamente 1 segundo después de soltar el dedo.
  Widget _buildInvisibleExposureOverlay({
    required Offset point,
    required Size viewfinderSize,
    required Color accent,
  }) {
    final showOnLeft = point.dx > viewfinderSize.width * 0.72;
    const barHeight = 112.0;
    final left = (showOnLeft ? point.dx - 54 : point.dx + 32)
        .clamp(12.0, viewfinderSize.width - 42.0);
    final top = (point.dy - barHeight / 2)
        .clamp(76.0, viewfinderSize.height - barHeight - 130.0);

    final range = (_maxExposure - _minExposure).abs();
    final normalized = range > 0
        ? ((_currentExposure - _minExposure) / range).clamp(0.0, 1.0)
        : 0.5;

    return Positioned.fill(
      child: AnimatedOpacity(
        opacity: _showExposureOverlay ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 220),
        child: Stack(
          children: [
            // Aro de enfoque en el punto tocado
            Positioned(
              left: point.dx - 24,
              top: point.dy - 24,
              child: IgnorePointer(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: RynkColors.lavenderSoft.withValues(alpha: 0.82),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),

            // Micro-indicador vertical interactivo de exposición junto al punto de toque
            if (_maxExposure > _minExposure && _cameraController != null)
              Positioned(
                left: left,
                top: top,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (_) => _exposureHideTimer?.cancel(),
                  onVerticalDragUpdate: (d) {
                    final delta = -d.delta.dy / barHeight;
                    _setExposure(_currentExposure + delta * range);
                  },
                  onVerticalDragEnd: (_) =>
                      _scheduleHideExposure(delay: const Duration(seconds: 1)),
                  child: Container(
                    width: 28,
                    height: barHeight,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A0716).withValues(alpha: 0.58),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.wb_sunny_outlined,
                          size: 13,
                          color: RynkColors.lavenderSoft,
                        ),
                        const SizedBox(height: 6),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (ctx, trackBox) {
                              final fillH =
                                  (trackBox.maxHeight * normalized).clamp(
                                2.0,
                                trackBox.maxHeight,
                              );
                              return Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  width: 3,
                                  height: trackBox.maxHeight,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  alignment: Alignment.bottomCenter,
                                  child: Container(
                                    width: 3,
                                    height: fillH,
                                    decoration: BoxDecoration(
                                      color: accent,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Píldora translúcida estilo Dock de macOS (glassmorphism en negro/morado)
  /// flotando sobre el visor en modo vertical.
  Widget _buildMacOsCameraDock({required Color accent}) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(36);

    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.52),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: accent.withValues(alpha: 0.24),
            blurRadius: 20,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Color.lerp(const Color(0xFF0B0816), scheme.primary, 0.16)!
                  .withValues(alpha: 0.74),
              borderRadius: radius,
              border: Border.all(
                color: scheme.secondary.withValues(alpha: 0.30),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!widget.returnPhotoOnly) ...[
                  _DockIconButton(
                    icon: Icons.photo_library_outlined,
                    tooltip: 'Subir de galería',
                    onTap: _openGalleryFromCamera,
                  ),
                  const SizedBox(width: 8),
                ],
                _DockIconButton(
                  icon: _flashIcon,
                  tooltip: 'Flash',
                  active: _flashMode != FlashMode.off,
                  accent: accent,
                  onTap: _cycleFlash,
                ),
                const SizedBox(width: 14),
                _HeartShutterButton(
                  accent: accent,
                  isCapturing: _isCapturing,
                  size: 72,
                  onTap: () => _capturePhoto(enforcePortraitRatio: false),
                ),
                const SizedBox(width: 14),
                _DockIconButton(
                  icon: Icons.cameraswitch_rounded,
                  tooltip: 'Cambiar cámara',
                  onTap: _toggleCamera,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeartShutterButton extends StatelessWidget {
  const _HeartShutterButton({
    required this.accent,
    required this.isCapturing,
    required this.size,
    required this.onTap,
  });

  final Color accent;
  final bool isCapturing;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: RynkColors.lavenderSoft,
            width: 3.2,
          ),
          gradient: RadialGradient(
            colors: [
              accent.withValues(alpha: 0.55),
              const Color(0xFF140A29).withValues(alpha: 0.75),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: 0.45),
              blurRadius: 16,
            ),
          ],
        ),
        child: Center(
          child: isCapturing
              ? const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                )
              : MetallicPurpleHeart(size: size * 0.48),
        ),
      ),
    );
  }
}

class _DockIconButton extends StatelessWidget {
  const _DockIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.accent = RynkColors.purpleBright,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool active;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? accent.withValues(alpha: 0.34)
                : Colors.white.withValues(alpha: 0.08),
            border: Border.all(
              color: active
                  ? RynkColors.lavenderSoft.withValues(alpha: 0.65)
                  : Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Icon(
            icon,
            color: active ? RynkColors.lavenderSoft : RynkColors.textPrimary,
            size: 22,
          ),
        ),
      ),
    );
  }
}

class _SidePanelActionButton extends StatelessWidget {
  const _SidePanelActionButton({
    required this.icon,
    required this.label,
    required this.active,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 82,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: active
              ? accent.withValues(alpha: 0.30)
              : const Color(0xFF21133C).withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: active
                ? RynkColors.lavenderSoft.withValues(alpha: 0.65)
                : RynkColors.lavenderGlow.withValues(alpha: 0.22),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: RynkColors.lavenderSoft,
              size: 22,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: RynkColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: const Color(0xFF0D081B).withValues(alpha: 0.56),
            child: InkWell(
              onTap: onTap,
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: RynkColors.lavenderGlow.withValues(alpha: 0.30),
                  ),
                ),
                child: Icon(
                  icon,
                  color: RynkColors.lavenderSoft,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveMomentBadge extends StatelessWidget {
  const _LiveMomentBadge({
    required this.stampText,
    required this.accent,
  });

  final String stampText;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF0C0719).withValues(alpha: 0.62),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: accent.withValues(alpha: 0.65)),
          ),
          child: Text(
            '✦ MOMENTO EN VIVO · $stampText',
            style: const TextStyle(
              color: RynkColors.lavenderSoft,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _SpecialDatePill extends StatelessWidget {
  const _SpecialDatePill({
    required this.special,
    required this.accent,
  });

  final SpecialDateEvent special;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: RynkColors.pitchBlack.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent),
      ),
      child: Text(
        special.isAnniversaryMode
            ? 'MODO ANIVERSARIO SHAMYNKET ✦'
            : special.frameLabel,
        style: const TextStyle(
          color: RynkColors.lavenderSoft,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
