import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/services/feedback_service.dart';
import '../../core/theme/rynk_theme.dart';
import '../../data/models/moment_model.dart';
import '../../shared/widgets/constellation_backdrop.dart';
import '../../shared/widgets/rynk_heart.dart';

/// Reproductor Timelapse a pantalla completa ("Tu vida en segundos"):
/// recorre automáticamente todas las fotos reveladas de un mes (`RynkMonth`) o año (`Rynkear`)
/// en formato de corazón a ~0.4 s por foto con transiciones suaves, fecha en la esquina y pausa/cierre.
class TimelapsePlayerScreen extends StatefulWidget {
  const TimelapsePlayerScreen({
    super.key,
    required this.title,
    required this.moments,
    required this.heartFrameColor,
  });

  final String title;
  final List<Moment> moments;
  final Color heartFrameColor;

  @override
  State<TimelapsePlayerScreen> createState() => _TimelapsePlayerScreenState();
}

class _TimelapsePlayerScreenState extends State<TimelapsePlayerScreen> {
  static const Duration _frameDuration = Duration(milliseconds: 400);

  late final List<Moment> _orderedMoments;
  int _currentIndex = 0;
  bool _isPaused = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _orderedMoments = List<Moment>.from(widget.moments)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    if (_orderedMoments.length <= 1) return;
    _timer = Timer.periodic(_frameDuration, (_) {
      if (!mounted || _isPaused) return;
      setState(() {
        _currentIndex = (_currentIndex + 1) % _orderedMoments.length;
      });
    });
  }

  void _togglePause() {
    FeedbackService.playCalendarHeartTap();
    setState(() => _isPaused = !_isPaused);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = _orderedMoments[_currentIndex];
    final dateStr = DateFormat("d 'de' MMM yyyy", 'es_MX')
        .format(current.createdAt);
    final progress = (_currentIndex + 1) / _orderedMoments.length;

    return Scaffold(
      backgroundColor: RynkColors.pitchBlack,
      body: ConstellationBackdrop(
        child: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Corazón central con transición fluida
              GestureDetector(
                onTap: _togglePause,
                behavior: HitTestBehavior.opaque,
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final heartSize =
                          (constraints.biggest.shortestSide * 0.80)
                              .clamp(220.0, 420.0);
                      return AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.96, end: 1.0)
                                .animate(anim),
                            child: child,
                          ),
                        ),
                        child: RynkHeartPhoto(
                          key: ValueKey(current.id),
                          photoPath: current.photoPath,
                          size: heartSize,
                          cropOffsetX: current.cropOffsetX,
                          cropOffsetY: current.cropOffsetY,
                          cropScale: current.cropScale,
                          filterId: current.filterId,
                          isLiveMoment: current.isLiveMoment,
                          accentColor: widget.heartFrameColor,
                          strokeWidth: 3.0,
                        ),
                      );
                    },
                  ),
                ),
              ),

              // Barra superior: título + progreso + botón cerrar
              Positioned(
                top: 10,
                left: 16,
                right: 12,
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        backgroundColor:
                            RynkColors.surfaceElevated.withValues(alpha: 0.7),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          RynkColors.electricBlue,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: RynkColors.obsidian.withValues(alpha: 0.78),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: RynkColors.purpleBright
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.movie_filter_rounded,
                                color: RynkColors.lavenderSoft,
                                size: 15,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${widget.title} · ${_currentIndex + 1}/${_orderedMoments.length}',
                                style: const TextStyle(
                                  color: RynkColors.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        IconButton.filledTonal(
                          tooltip: 'Cerrar timelapse',
                          style: IconButton.styleFrom(
                            backgroundColor:
                                RynkColors.obsidian.withValues(alpha: 0.8),
                            foregroundColor: RynkColors.textPrimary,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Esquina inferior izquierda: fecha visible y lugar
              Positioned(
                left: 18,
                bottom: 24,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: RynkColors.obsidian.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: RynkColors.electricBlue.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        dateStr,
                        style: const TextStyle(
                          color: RynkColors.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      if (current.locationName.trim().isNotEmpty)
                        Text(
                          current.locationName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: RynkColors.lavenderGlow,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              // Esquina inferior derecha: control de pausa/reanudar
              Positioned(
                right: 18,
                bottom: 24,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        RynkColors.purplePrimary.withValues(alpha: 0.9),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                  onPressed: _togglePause,
                  icon: Icon(
                    _isPaused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    size: 20,
                  ),
                  label: Text(_isPaused ? 'Reanudar' : 'Pausar'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
