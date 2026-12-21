import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/christmas_gift_service.dart';
import '../../core/theme/rynk_theme.dart';
import '../../shared/widgets/rynk_heart.dart';

/// Modal de revelación anticipada (Teaser) que se muestra automáticamente el 1 de enero
/// o el primer día del año en que el usuario abre la app (controlado por `teaser_shown_[año]`),
/// y también se puede volver a abrir desde la pantalla de Constelación.
Future<void> showAnnualGiftTeaserModal(
  BuildContext context, {
  required int year,
  bool isReplay = false,
}) async {
  final edition = ChristmasGiftService.editionForYear(year);

  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF231147),
                RynkColors.darkNavy,
                RynkColors.pitchBlack,
              ],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: edition.primaryGlow.withValues(alpha: 0.85),
              width: 1.6,
            ),
            boxShadow: [
              BoxShadow(
                color: edition.primaryGlow.withValues(alpha: 0.28),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: edition.primaryGlow.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: edition.primaryGlow.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Text(
                    '✦ ${edition.editionName.toUpperCase()} · ${edition.sealTitle.toUpperCase()}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: RynkColors.lavenderSoft,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: 170,
                  height: 170,
                  child: CustomPaint(
                    painter: AnnualGiftSealPainter(
                      edition: edition,
                      tier: ChristmasGiftTier.supernova,
                      isSilhouettePreview: true,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Edición $year: ¿Podrás conseguir esto?',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: RynkColors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  edition.tagline,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: RynkColors.lavenderGlow,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: RynkColors.obsidian.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: RynkColors.borderSubtle),
                  ),
                  child: const Text(
                    'El 25 de diciembre recibirás tu regalo digital según el tamaño de tu racha activa (desde Chispa hasta Supernova). '
                    'Pero ojo: del 25 al 31 de diciembre entra la Semana de Supervivencia. Si aguantas sin fallar ni un solo día, será tuyo para siempre el 1 de enero. '
                    'Si fallas... nos vemos el próximo año.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: Text(
                      isReplay ? 'Cerrar vista previa' : 'Acepto el reto',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Dibuja el sello visual único de cada año, escalado según el nivel del regalo
/// (o en modo vista previa brillante de Nivel 5 Supernova para el teaser).
class AnnualGiftSealPainter extends CustomPainter {
  const AnnualGiftSealPainter({
    required this.edition,
    required this.tier,
    this.isSilhouettePreview = false,
  });

  final AnnualGiftEdition edition;
  final ChristmasGiftTier tier;
  final bool isSilhouettePreview;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide * 0.44;

    // Halo de fondo sobre base morada/azul oscura
    canvas.drawCircle(
      center,
      radius * 0.95,
      Paint()
        ..shader = RadialGradient(
          colors: [
            edition.primaryGlow.withValues(alpha: 0.42),
            edition.secondaryGlow.withValues(alpha: 0.20),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    final strokePaint = Paint()
      ..color = RynkColors.lavenderSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = isSilhouettePreview ? 2.2 : 1.8;

    final glowStroke = Paint()
      ..color = edition.primaryGlow.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    // Anillo exterior según la geometría del año
    switch (edition.shape) {
      case AnnualSealShape.polarStar:
        canvas.drawCircle(center, radius * 0.78, glowStroke);
        canvas.drawCircle(center, radius * 0.78, strokePaint);
        _drawRays(canvas, center, radius * 0.92, 8, edition.primaryGlow);
        break;
      case AnnualSealShape.eclipseRing:
        canvas.drawCircle(center, radius * 0.76, glowStroke);
        canvas.drawCircle(center, radius * 0.76, strokePaint);
        canvas.drawCircle(
          center + Offset(radius * 0.14, -radius * 0.10),
          radius * 0.56,
          Paint()..color = RynkColors.pitchBlack.withValues(alpha: 0.82),
        );
        break;
      case AnnualSealShape.cometCrest:
        final arcRect = Rect.fromCircle(center: center, radius: radius * 0.80);
        canvas.drawArc(arcRect, -math.pi * 0.8, math.pi * 1.35, false, glowStroke);
        canvas.drawArc(arcRect, -math.pi * 0.8, math.pi * 1.35, false, strokePaint);
        _drawRays(canvas, center, radius * 0.65, 6, RynkColors.lavenderGlow);
        break;
      case AnnualSealShape.prismDiamond:
        final diamond = Path()
          ..moveTo(center.dx, center.dy - radius * 0.86)
          ..lineTo(center.dx + radius * 0.70, center.dy)
          ..lineTo(center.dx, center.dy + radius * 0.86)
          ..lineTo(center.dx - radius * 0.70, center.dy)
          ..close();
        canvas.drawPath(diamond, glowStroke);
        canvas.drawPath(diamond, strokePaint);
        break;
      case AnnualSealShape.quasarHalo:
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(-0.45);
        final oval = Rect.fromCenter(
          center: Offset.zero,
          width: radius * 1.75,
          height: radius * 0.62,
        );
        canvas.drawOval(oval, glowStroke);
        canvas.drawOval(oval, strokePaint);
        canvas.restore();
        break;
      case AnnualSealShape.auroraCrown:
        for (int i = 0; i < 2; i++) {
          final r = radius * (0.64 + i * 0.18);
          canvas.drawCircle(
            center,
            r,
            Paint()
              ..color = (i == 0 ? RynkColors.lavenderSoft : edition.primaryGlow)
                  .withValues(alpha: 0.75)
              ..style = PaintingStyle.stroke
              ..strokeWidth = i == 0 ? 2.0 : 1.4,
          );
        }
        break;
    }

    // Estrella central de 4 picos (emblema de Rynk)
    final starSize = radius * (tier == ChristmasGiftTier.supernova ? 1.15 : 0.86);
    final starPath = buildRynkHeartPath(Size(starSize, starSize))
        .shift(center - Offset(starSize / 2, starSize / 2));

    canvas.drawPath(
      starPath,
      Paint()
        ..color = edition.primaryGlow.withValues(alpha: 0.65)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawPath(
      starPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            RynkColors.lavenderSoft,
            edition.primaryGlow,
            edition.secondaryGlow,
          ],
        ).createShader(Rect.fromCircle(center: center, radius: starSize / 2)),
    );
    canvas.drawPath(
      starPath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  void _drawRays(
    Canvas canvas,
    Offset center,
    double length,
    int count,
    Color color,
  ) {
    final rayPaint = Paint()
      ..color = color.withValues(alpha: 0.65)
      ..strokeWidth = 1.4;
    for (int i = 0; i < count; i++) {
      final angle = (2 * math.pi / count) * i;
      final start = Offset(
        center.dx + math.cos(angle) * (length * 0.45),
        center.dy + math.sin(angle) * (length * 0.45),
      );
      final end = Offset(
        center.dx + math.cos(angle) * length,
        center.dy + math.sin(angle) * length,
      );
      canvas.drawLine(start, end, rayPaint);
    }
  }

  @override
  bool shouldRepaint(covariant AnnualGiftSealPainter oldDelegate) =>
      oldDelegate.edition.year != edition.year ||
      oldDelegate.tier != tier ||
      oldDelegate.isSilhouettePreview != isSilhouettePreview;
}
