import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/oxygen_tank_service.dart';
import '../../core/theme/rynk_theme.dart';

/// Tanque de Oxígeno flotante, más grande y nítido para orbitar junto a los planetas-corazón
/// en la Pantalla Principal (100% código `CustomPainter`, morado metálico y azul eléctrico,
/// cero color rojo).
class FloatingOxygenTankOrbiter extends StatelessWidget {
  const FloatingOxygenTankOrbiter({
    super.key,
    required this.state,
    required this.waveAnimation,
    required this.floatAnimation,
    this.onTap,
    this.isLandscape = false,
  });

  final OxygenTankState state;
  final Animation<double> waveAnimation;
  final Animation<double> floatAnimation;
  final VoidCallback? onTap;
  final bool isLandscape;

  @override
  Widget build(BuildContext context) {
    final locked = state.isChristmasLockout;
    final pct = (state.fillProgress * 100).round();
    final tankW = isLandscape ? 38.0 : 44.0;
    final tankH = isLandscape ? 54.0 : 62.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedBuilder(
        animation: Listenable.merge([waveAnimation, floatAnimation]),
        builder: (context, _) {
          final orbitAngle = floatAnimation.value * 2 * math.pi;
          final dx = math.sin(orbitAngle * 2.0) * 5.0;
          final dy = math.cos(orbitAngle * 3.0) * 7.0;
          final tilt = math.sin(orbitAngle * 2.0) * 0.055;

          return Transform.translate(
            offset: Offset(dx, dy),
            child: Transform.rotate(
              angle: tilt,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: isLandscape ? 11 : 13,
                      vertical: isLandscape ? 9 : 11,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: locked
                            ? const [Color(0xFF1A1629), Color(0xFF0E0B18)]
                            : const [Color(0xFF231348), Color(0xFF0E0920)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: locked
                            ? RynkColors.textMuted.withValues(alpha: 0.45)
                            : (state.tanksAvailable > 0
                                ? RynkColors.electricBlue
                                    .withValues(alpha: 0.85)
                                : RynkColors.lavenderGlow
                                    .withValues(alpha: 0.65)),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (locked
                                  ? RynkColors.purplePrimary
                                  : (state.tanksAvailable > 0
                                      ? RynkColors.electricBlue
                                      : RynkColors.purpleBright))
                              .withValues(alpha: locked ? 0.14 : 0.32),
                          blurRadius: 18,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: tankW,
                          height: tankH,
                          child: CustomPaint(
                            painter: _OxygenTankPainter(
                              fillLevel: locked ? 0.0 : state.fillProgress,
                              phase: waveAnimation.value,
                              hasActiveTank:
                                  state.tanksAvailable > 0 && !locked,
                              locked: locked,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          locked
                              ? 'O₂ PAUSA'
                              : 'O₂ ${state.tanksAvailable}/${state.maxTanks}',
                          style: TextStyle(
                            color: locked
                                ? RynkColors.textMuted
                                : RynkColors.lavenderSoft,
                            fontSize: isLandscape ? 10.5 : 11.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                        Text(
                          locked
                              ? '25–31 dic'
                              : state.tanksAvailable >= state.maxTanks
                                  ? '100% ✦'
                                  : '$pct%',
                          style: TextStyle(
                            color: locked
                                ? RynkColors.textMuted
                                : RynkColors.electricBlue,
                            fontSize: isLandscape ? 9.8 : 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Indicador compacto de **Tanque de Oxígeno** dibujado 100% en código (`CustomPainter`)
/// en morado metálico y azul eléctrico (usado en hojas de detalle).
class OxygenTankBadge extends StatelessWidget {
  const OxygenTankBadge({
    super.key,
    required this.state,
    required this.animation,
    this.onTap,
    this.compact = true,
  });

  final OxygenTankState state;
  final Animation<double> animation;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final locked = state.isChristmasLockout;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          return Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: compact ? 7 : 10,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF120A24).withValues(alpha: 0.86),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: locked
                    ? RynkColors.textMuted.withValues(alpha: 0.45)
                    : (state.tanksAvailable > 0
                        ? RynkColors.electricBlue.withValues(alpha: 0.72)
                        : RynkColors.purpleBright.withValues(alpha: 0.50)),
              ),
              boxShadow: [
                if (!locked && state.tanksAvailable > 0)
                  BoxShadow(
                    color: RynkColors.electricBlue.withValues(alpha: 0.22),
                    blurRadius: 12,
                  ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: compact ? 22 : 30,
                  height: compact ? 32 : 44,
                  child: CustomPaint(
                    painter: _OxygenTankPainter(
                      fillLevel: locked ? 0.0 : state.fillProgress,
                      phase: animation.value,
                      hasActiveTank: state.tanksAvailable > 0 && !locked,
                      locked: locked,
                    ),
                  ),
                ),
                const SizedBox(width: 7),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      locked
                          ? 'O₂ PAUSADO'
                          : 'O₂ ${state.tanksAvailable}/${state.maxTanks}',
                      style: TextStyle(
                        color: locked
                            ? RynkColors.textMuted
                            : RynkColors.lavenderSoft,
                        fontSize: compact ? 10.5 : 12.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    Text(
                      locked
                          ? '25–31 dic'
                          : state.tanksAvailable >= state.maxTanks
                              ? 'Lleno ✦'
                              : '${state.progressDays}/${state.daysPerTank}d',
                      style: TextStyle(
                        color: locked
                            ? RynkColors.textMuted
                            : RynkColors.electricBlue,
                        fontSize: compact ? 9.5 : 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _OxygenTankPainter extends CustomPainter {
  const _OxygenTankPainter({
    required this.fillLevel,
    required this.phase,
    required this.hasActiveTank,
    required this.locked,
  });

  final double fillLevel;
  final double phase;
  final bool hasActiveTank;
  final bool locked;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Válvula superior metálica
    final valveRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.34, 0, w * 0.32, h * 0.14),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      valveRect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF475569), Color(0xFFE2E8F0), Color(0xFF64748B)],
        ).createShader(valveRect.outerRect),
    );

    // Cuello del tanque
    final neckRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.26, h * 0.12, w * 0.48, h * 0.08),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(
      neckRect,
      Paint()..color = const Color(0xFF7C3AED).withValues(alpha: 0.78),
    );

    // 2. Cuerpo principal del tanque
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.18, w * 0.84, h * 0.80),
      Radius.circular(w * 0.34),
    );

    canvas.drawRRect(
      bodyRect,
      Paint()..color = const Color(0xFF0A0716),
    );

    // 3. Líquido de oxígeno animado en morado metálico + azul eléctrico
    final effectiveFill = hasActiveTank ? math.max(fillLevel, 0.32) : fillLevel;
    if (effectiveFill > 0.01 && !locked) {
      canvas.save();
      canvas.clipRRect(bodyRect);

      final innerTop = bodyRect.top;
      final innerBottom = bodyRect.bottom;
      final innerH = innerBottom - innerTop;
      final liquidTop = innerBottom - (innerH * effectiveFill.clamp(0.0, 1.0));

      final wavePath = Path()..moveTo(bodyRect.left, innerBottom);
      const steps = 18;
      for (int i = 0; i <= steps; i++) {
        final frac = i / steps;
        final x = bodyRect.left + bodyRect.width * frac;
        final waveY =
            math.sin(frac * 2 * math.pi + phase * 2 * math.pi) * (h * 0.032);
        wavePath.lineTo(x, liquidTop + waveY);
      }
      wavePath
        ..lineTo(bodyRect.right, innerBottom)
        ..close();

      canvas.drawPath(
        wavePath,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF38BDF8),
              Color(0xFF2563EB),
              Color(0xFF7C3AED),
            ],
          ).createShader(bodyRect.outerRect),
      );

      // Burbujas sutiles subiendo dentro del líquido
      for (int b = 0; b < 4; b++) {
        final bPhase = (phase + b * 0.25) % 1.0;
        final bx = bodyRect.left + bodyRect.width * (0.24 + b * 0.17);
        final by = innerBottom - bPhase * (innerBottom - liquidTop);
        if (by > liquidTop + 2) {
          canvas.drawCircle(
            Offset(bx, by),
            (w * 0.065).clamp(1.3, 2.8),
            Paint()..color = Colors.white.withValues(alpha: 0.48 * (1 - bPhase)),
          );
        }
      }

      canvas.restore();
    }

    // 4. Borde metálico nítido
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: locked
              ? [const Color(0xFF475569), const Color(0xFF334155)]
              : [
                  const Color(0xFFC4B5FD),
                  const Color(0xFF7C3AED),
                  const Color(0xFF38BDF8),
                ],
        ).createShader(bodyRect.outerRect)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Reflejo especular vertical izquierdo
    canvas.drawLine(
      Offset(bodyRect.left + w * 0.14, bodyRect.top + h * 0.12),
      Offset(bodyRect.left + w * 0.14, bodyRect.bottom - h * 0.14),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.36)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _OxygenTankPainter oldDelegate) =>
      oldDelegate.fillLevel != fillLevel ||
      oldDelegate.phase != phase ||
      oldDelegate.hasActiveTank != hasActiveTank ||
      oldDelegate.locked != locked;
}
