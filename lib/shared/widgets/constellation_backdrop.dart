import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/calendar/special_dates.dart';
import '../../core/theme/rynk_theme.dart';

/// Fondo nocturno negro/morado/azul oscuro con destellos de constelación
/// que brillan especialmente en los rombos entre estrellas del collage.
class ConstellationBackdrop extends StatelessWidget {
  const ConstellationBackdrop({
    super.key,
    required this.child,
    this.specialEvent,
  });

  final Widget child;
  final SpecialDateEvent? specialEvent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = specialEvent?.accentColor ?? scheme.primary;
    final bg = scheme.surface;
    final dynamicGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(bg, Colors.black, 0.35)!,
        bg,
        Color.lerp(bg, accent, 0.14)!,
        Color.lerp(bg, scheme.secondary, 0.10)!,
      ],
    );
    return Container(
      decoration: BoxDecoration(
        gradient: dynamicGradient,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: CustomPaint(
              painter: _ConstellationSparklePainter(
                accentColor: accent,
                particleStyle:
                    specialEvent?.particleStyle ?? SpecialParticleStyle.none,
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _ConstellationSparklePainter extends CustomPainter {
  const _ConstellationSparklePainter({
    required this.accentColor,
    required this.particleStyle,
  });

  final Color accentColor;
  final SpecialParticleStyle particleStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(2027);
    final points = <Offset>[];

    // Estrellas de fondo determinísticas
    const int count = 58;
    for (int i = 0; i < count; i++) {
      final dx = rng.nextDouble() * size.width;
      final dy = rng.nextDouble() * size.height;
      final radius = 0.7 + rng.nextDouble() * 1.9;
      final alpha = 0.14 + rng.nextDouble() * 0.42;
      final point = Offset(dx, dy);
      points.add(point);

      final isAccent = i % 4 == 0;
      canvas.drawCircle(
        point,
        radius,
        Paint()
          ..color = (isAccent ? accentColor : RynkColors.lavenderSoft)
              .withValues(alpha: alpha),
      );

      // Pequeños destellos de 4 picos en los intersticios
      if (i % 7 == 0) {
        final glintPaint = Paint()
          ..color = RynkColors.lavenderGlow.withValues(alpha: alpha * 0.85)
          ..strokeWidth = 0.8;
        canvas.drawLine(
          Offset(dx - 4.5, dy),
          Offset(dx + 4.5, dy),
          glintPaint,
        );
        canvas.drawLine(
          Offset(dx, dy - 4.5),
          Offset(dx, dy + 4.5),
          glintPaint,
        );
      }
    }

    // Líneas muy sutiles de constelación conectando estrellas cercanas
    final linePaint = Paint()
      ..color = accentColor.withValues(alpha: 0.08)
      ..strokeWidth = 0.7;
    for (int i = 0; i < points.length; i++) {
      for (int j = i + 1; j < points.length; j++) {
        if ((points[i] - points[j]).distance < 110) {
          canvas.drawLine(points[i], points[j], linePaint);
        }
      }
    }

    // Partículas temáticas sutiles en fechas especiales (manteniendo base morada)
    if (particleStyle != SpecialParticleStyle.none) {
      final haloPaint = Paint()
        ..color = accentColor.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
      canvas.drawCircle(
        Offset(size.width * 0.85, size.height * 0.12),
        90,
        haloPaint,
      );
      canvas.drawCircle(
        Offset(size.width * 0.12, size.height * 0.78),
        110,
        haloPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ConstellationSparklePainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.particleStyle != particleStyle;
}
