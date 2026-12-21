import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/wave_prefs_service.dart';
import '../../core/theme/rynk_theme.dart';

enum _WaveEdge { left, right, top, bottom }

/// Ondas suaves flotantes/pulsantes en los 4 bordes de la Pantalla Principal
/// que insinúan las 4 direcciones de deslizamiento (Cámara, Galería, Calendario y Rynkear)
/// adaptándose al tema general elegido por el usuario (cero rojo/naranja/verde/rosa).
class EdgeWaveIndicators extends StatelessWidget {
  const EdgeWaveIndicators({
    super.key,
    required this.animation,
    required this.settings,
    required this.onTapCamera,
    required this.onTapGallery,
    required this.onTapCalendar,
    required this.onTapSummaries,
    this.galleryPhotoCount,
  });

  final Animation<double> animation;
  final WaveIndicatorsSettings settings;
  final VoidCallback onTapCamera;
  final VoidCallback onTapGallery;
  final VoidCallback onTapCalendar;
  final VoidCallback onTapSummaries;

  /// Si no es null, se muestra integrado de forma ultra discreta junto a la onda de Galería.
  final int? galleryPhotoCount;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (settings.summariesVisible)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(
              child: _EdgeWaveHotspot(
                edge: _WaveEdge.top,
                animation: animation,
                icon: Icons.auto_awesome_rounded,
                tooltip: 'Rynkear / Resúmenes',
                onTap: onTapSummaries,
              ),
            ),
          ),
        if (settings.cameraVisible)
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: Center(
              child: _EdgeWaveHotspot(
                edge: _WaveEdge.left,
                animation: animation,
                icon: Icons.camera_alt_outlined,
                tooltip: 'Cámara',
                onTap: onTapCamera,
              ),
            ),
          ),
        if (settings.galleryVisible)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Center(
              child: _EdgeWaveHotspot(
                edge: _WaveEdge.right,
                animation: animation,
                icon: Icons.favorite_border_rounded,
                tooltip: 'Galería',
                badgeCount: galleryPhotoCount,
                onTap: onTapGallery,
              ),
            ),
          )
        else if (galleryPhotoCount != null)
          Positioned(
            right: 8,
            top: 0,
            bottom: 0,
            child: Center(
              child: GestureDetector(
                onTap: onTapGallery,
                child: _DiscreetPhotoCountPill(count: galleryPhotoCount!),
              ),
            ),
          ),
        if (settings.calendarVisible)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Center(
              child: _EdgeWaveHotspot(
                edge: _WaveEdge.bottom,
                animation: animation,
                icon: Icons.calendar_month_outlined,
                tooltip: 'Calendario',
                onTap: onTapCalendar,
              ),
            ),
          ),
      ],
    );
  }
}

class _EdgeWaveHotspot extends StatelessWidget {
  const _EdgeWaveHotspot({
    required this.edge,
    required this.animation,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badgeCount,
  });

  final _WaveEdge edge;
  final Animation<double> animation;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int? badgeCount;

  bool get _isHorizontal => edge == _WaveEdge.top || edge == _WaveEdge.bottom;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = _isHorizontal ? 132.0 : 34.0;
    final height = _isHorizontal ? 30.0 : 132.0;

    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.translucent,
        child: SizedBox(
          width: width,
          height: height,
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              final phase = animation.value * 2 * math.pi;
              final pulse = 0.55 + 0.45 * math.sin(phase);

              return Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _EdgeWavePainter(
                        edge: edge,
                        phase: phase,
                        primaryColor: scheme.primary,
                        glowColor: scheme.secondary,
                      ),
                    ),
                  ),
                  _buildMicroIndicator(pulse, scheme.secondary),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildMicroIndicator(double pulse, Color glowColor) {
    final iconWidget = Icon(
      icon,
      size: 13.5,
      color: glowColor.withValues(alpha: 0.46 + 0.30 * pulse),
    );

    if (edge == _WaveEdge.right && badgeCount != null) {
      return Padding(
        padding: const EdgeInsets.only(left: 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget,
            const SizedBox(height: 3),
            _DiscreetPhotoCountPill(count: badgeCount!),
          ],
        ),
      );
    }

    return Padding(
      padding: switch (edge) {
        _WaveEdge.left => const EdgeInsets.only(right: 6),
        _WaveEdge.right => const EdgeInsets.only(left: 6),
        _WaveEdge.top => const EdgeInsets.only(bottom: 4),
        _WaveEdge.bottom => const EdgeInsets.only(top: 4),
      },
      child: iconWidget,
    );
  }
}

class _DiscreetPhotoCountPill extends StatelessWidget {
  const _DiscreetPhotoCountPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            scheme.primary.withValues(alpha: 0.78),
            RynkColors.electricBlue.withValues(alpha: 0.72),
          ],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: scheme.secondary.withValues(alpha: 0.5),
          width: 0.8,
        ),
      ),
      child: Text(
        '$count',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          height: 1.1,
        ),
      ),
    );
  }
}

class _EdgeWavePainter extends CustomPainter {
  const _EdgeWavePainter({
    required this.edge,
    required this.phase,
    required this.primaryColor,
    required this.glowColor,
  });

  final _WaveEdge edge;
  final double phase;
  final Color primaryColor;
  final Color glowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final pulse = 0.5 + 0.5 * math.sin(phase);
    final secondaryPulse = 0.5 + 0.5 * math.sin(phase - 1.1);

    final primaryFill = Paint()
      ..shader = _buildGradient(size, 0.24 + 0.15 * pulse);
    final secondaryStroke = Paint()
      ..color = glowColor.withValues(alpha: 0.24 + 0.24 * secondaryPulse)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final fillPath = _buildWavePath(size, amplitudeFactor: 0.72 + 0.22 * pulse);
    final crestPath =
        _buildCrestPath(size, amplitudeFactor: 0.76 + 0.22 * secondaryPulse);

    canvas.drawPath(fillPath, primaryFill);
    canvas.drawPath(crestPath, secondaryStroke);
  }

  Shader _buildGradient(Size size, double alpha) {
    final colors = [
      primaryColor.withValues(alpha: alpha),
      glowColor.withValues(alpha: alpha * 0.42),
      Colors.transparent,
    ];
    final rect = Offset.zero & size;
    return switch (edge) {
      _WaveEdge.left => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: colors,
        ).createShader(rect),
      _WaveEdge.right => LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: colors,
        ).createShader(rect),
      _WaveEdge.top => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect),
      _WaveEdge.bottom => LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: colors,
        ).createShader(rect),
    };
  }

  Path _buildWavePath(Size size, {required double amplitudeFactor}) {
    final w = size.width;
    final h = size.height;
    final p = Path();

    switch (edge) {
      case _WaveEdge.left:
        final amp = w * amplitudeFactor;
        p
          ..moveTo(0, 0)
          ..cubicTo(0, h * 0.26, amp, h * 0.28, amp, h * 0.50)
          ..cubicTo(amp, h * 0.72, 0, h * 0.74, 0, h)
          ..close();
      case _WaveEdge.right:
        final amp = w * amplitudeFactor;
        p
          ..moveTo(w, 0)
          ..cubicTo(w, h * 0.26, w - amp, h * 0.28, w - amp, h * 0.50)
          ..cubicTo(w - amp, h * 0.72, w, h * 0.74, w, h)
          ..close();
      case _WaveEdge.top:
        final amp = h * amplitudeFactor;
        p
          ..moveTo(0, 0)
          ..cubicTo(w * 0.26, 0, w * 0.28, amp, w * 0.50, amp)
          ..cubicTo(w * 0.72, amp, w * 0.74, 0, w, 0)
          ..close();
      case _WaveEdge.bottom:
        final amp = h * amplitudeFactor;
        p
          ..moveTo(0, h)
          ..cubicTo(w * 0.26, h, w * 0.28, h - amp, w * 0.50, h - amp)
          ..cubicTo(w * 0.72, h - amp, w * 0.74, h, w, h)
          ..close();
    }
    return p;
  }

  Path _buildCrestPath(Size size, {required double amplitudeFactor}) {
    final w = size.width;
    final h = size.height;
    final p = Path();

    switch (edge) {
      case _WaveEdge.left:
        final amp = w * amplitudeFactor;
        p
          ..moveTo(0, h * 0.08)
          ..cubicTo(0, h * 0.28, amp, h * 0.30, amp, h * 0.50)
          ..cubicTo(amp, h * 0.70, 0, h * 0.72, 0, h * 0.92);
      case _WaveEdge.right:
        final amp = w * amplitudeFactor;
        p
          ..moveTo(w, h * 0.08)
          ..cubicTo(w, h * 0.28, w - amp, h * 0.30, w - amp, h * 0.50)
          ..cubicTo(w - amp, h * 0.70, w, h * 0.72, w, h * 0.92);
      case _WaveEdge.top:
        final amp = h * amplitudeFactor;
        p
          ..moveTo(w * 0.08, 0)
          ..cubicTo(w * 0.28, 0, w * 0.30, amp, w * 0.50, amp)
          ..cubicTo(w * 0.70, amp, w * 0.72, 0, w * 0.92, 0);
      case _WaveEdge.bottom:
        final amp = h * amplitudeFactor;
        p
          ..moveTo(w * 0.08, h)
          ..cubicTo(w * 0.28, h, w * 0.30, h - amp, w * 0.50, h - amp)
          ..cubicTo(w * 0.70, h - amp, w * 0.72, h, w * 0.92, h);
    }
    return p;
  }

  @override
  bool shouldRepaint(covariant _EdgeWavePainter oldDelegate) =>
      oldDelegate.edge != edge ||
      oldDelegate.phase != phase ||
      oldDelegate.primaryColor != primaryColor ||
      oldDelegate.glowColor != glowColor;
}
