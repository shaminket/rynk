import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/filters/rynk_filters.dart';
import '../../core/theme/rynk_theme.dart';

/// Silueta exclusiva de Corazón de Rynk: limpia, simétrica, moderna y generosa
/// en área visible para lucir cada fotografía sin recortes agresivos.
Path buildRynkHeartPath(Size size, {double inset = 0}) {
  final w = (size.width - inset * 2).clamp(1.0, double.infinity);
  final h = (size.height - inset * 2).clamp(1.0, double.infinity);
  final ox = inset;
  final oy = inset;

  final path = Path()
    // Hendidura superior central suave
    ..moveTo(ox + w * 0.50, oy + h * 0.25)
    // Lóbulo superior derecho
    ..cubicTo(
      ox + w * 0.57,
      oy + h * 0.05,
      ox + w * 0.94,
      oy + h * 0.04,
      ox + w * 0.96,
      oy + h * 0.35,
    )
    // Curva descendente derecha hacia la punta inferior
    ..cubicTo(
      ox + w * 0.98,
      oy + h * 0.62,
      ox + w * 0.72,
      oy + h * 0.80,
      ox + w * 0.50,
      oy + h * 0.95,
    )
    // Curva ascendente izquierda desde la punta inferior
    ..cubicTo(
      ox + w * 0.28,
      oy + h * 0.80,
      ox + w * 0.02,
      oy + h * 0.62,
      ox + w * 0.04,
      oy + h * 0.35,
    )
    // Lóbulo superior izquierdo de vuelta al centro
    ..cubicTo(
      ox + w * 0.06,
      oy + h * 0.04,
      ox + w * 0.43,
      oy + h * 0.05,
      ox + w * 0.50,
      oy + h * 0.25,
    )
    ..close();

  return path;
}

class RynkHeartClipper extends CustomClipper<Path> {
  const RynkHeartClipper({this.inset = 0});

  final double inset;

  @override
  Path getClip(Size size) => buildRynkHeartPath(size, inset: inset);

  @override
  bool shouldReclip(covariant RynkHeartClipper oldClipper) =>
      oldClipper.inset != inset;
}

/// Dibuja el borde morado luminoso del Corazón (con doble halo si es "Momento en vivo").
class RynkHeartBorderPainter extends CustomPainter {
  const RynkHeartBorderPainter({
    this.borderColor = RynkColors.purpleBright,
    this.isLiveMoment = false,
    this.strokeWidth = 2.4,
    this.isPending = false,
  });

  final Color borderColor;
  final bool isLiveMoment;
  final double strokeWidth;
  final bool isPending;

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildRynkHeartPath(size, inset: strokeWidth / 2);

    // Resplandor morado exterior sutil
    final glowPaint = Paint()
      ..color = borderColor.withValues(alpha: isLiveMoment ? 0.55 : 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * (isLiveMoment ? 3.2 : 2.1)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawPath(path, glowPaint);

    // Borde principal degradado
    final mainPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isPending
            ? [RynkColors.warningMuted, RynkColors.purplePrimary]
            : isLiveMoment
                ? [
                    RynkColors.lavenderSoft,
                    borderColor,
                    RynkColors.lavenderGlow,
                  ]
                : [borderColor, RynkColors.purpleDeep, RynkColors.lavenderGlow],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawPath(path, mainPaint);

    // Doble trazo interior exclusivo para "Momento en vivo"
    if (isLiveMoment) {
      final innerPath = buildRynkHeartPath(size, inset: strokeWidth + 3.5);
      final innerPaint = Paint()
        ..color = RynkColors.lavenderSoft.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawPath(innerPath, innerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant RynkHeartBorderPainter oldDelegate) =>
      oldDelegate.borderColor != borderColor ||
      oldDelegate.isLiveMoment != isLiveMoment ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.isPending != isPending;
}

/// Guía de cámara y editor de galería en forma de Corazón en tiempo real.
class RynkHeartGuidePainter extends CustomPainter {
  const RynkHeartGuidePainter({
    this.accentColor = RynkColors.purpleBright,
    this.heartSizeRatio = 0.86,
  });

  final Color accentColor;
  final double heartSizeRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final heartSide = size.shortestSide * heartSizeRatio;
    final left = (size.width - heartSide) / 2;
    final top = (size.height - heartSide) / 2;

    final heartPath = buildRynkHeartPath(Size(heartSide, heartSide))
        .shift(Offset(left, top));

    final overlayPath = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      heartPath,
    );

    canvas.drawPath(
      overlayPath,
      Paint()..color = RynkColors.pitchBlack.withValues(alpha: 0.72),
    );

    canvas.drawPath(
      heartPath,
      Paint()
        ..color = accentColor.withValues(alpha: 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    canvas.drawPath(
      heartPath,
      Paint()
        ..color = RynkColors.lavenderSoft
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1,
    );
  }

  @override
  bool shouldRepaint(covariant RynkHeartGuidePainter oldDelegate) =>
      oldDelegate.accentColor != accentColor ||
      oldDelegate.heartSizeRatio != heartSizeRatio;
}

/// Renderiza una fotografía preservada completa dentro de la máscara de Corazón,
/// respetando encuadre (`cropOffsetX`, `cropOffsetY`, `cropScale`) y filtro.
class RynkHeartPhoto extends StatelessWidget {
  const RynkHeartPhoto({
    super.key,
    required this.photoPath,
    required this.size,
    this.cropOffsetX = 0.0,
    this.cropOffsetY = 0.0,
    this.cropScale = 1.0,
    this.filterId = 'natural',
    this.isLiveMoment = false,
    this.isPending = false,
    this.accentColor = RynkColors.purpleBright,
    this.strokeWidth = 2.4,
  });

  final String photoPath;
  final double size;
  final double cropOffsetX;
  final double cropOffsetY;
  final double cropScale;
  final String filterId;
  final bool isLiveMoment;
  final bool isPending;
  final Color accentColor;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final filter = RynkFilters.byId(filterId);
    final file = File(photoPath);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipPath(
            clipper: RynkHeartClipper(inset: strokeWidth * 0.5),
            child: ColoredBox(
              color: RynkColors.obsidian,
              child: file.existsSync()
                  ? ColorFiltered(
                      colorFilter: filter.colorFilter,
                      child: Transform.translate(
                        offset: Offset(
                          cropOffsetX * size * 0.5,
                          cropOffsetY * size * 0.5,
                        ),
                        child: Transform.scale(
                          scale: cropScale.clamp(1.0, 3.5),
                          child: Image.file(
                            file,
                            fit: BoxFit.cover,
                            width: size,
                            height: size,
                            cacheWidth: (size * 2.5).round().clamp(256, 1200),
                          ),
                        ),
                      ),
                    )
                  : const Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        color: RynkColors.textMuted,
                      ),
                    ),
            ),
          ),
          IgnorePointer(
            child: CustomPaint(
              painter: RynkHeartBorderPainter(
                borderColor: accentColor,
                isLiveMoment: isLiveMoment,
                isPending: isPending,
                strokeWidth: strokeWidth,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Botón flotante principal con la silueta del Corazón característico de Rynk
/// y el ícono minimalista de cámara dentro.
class RynkHeartCameraButton extends StatelessWidget {
  const RynkHeartCameraButton({
    super.key,
    required this.onTap,
    this.accentColor = RynkColors.purplePrimary,
    this.size = 76,
  });

  final VoidCallback onTap;
  final Color accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Resplandor morado sutil detrás del corazón
            CustomPaint(
              size: Size(size, size),
              painter: _HeartButtonGlowPainter(accentColor: accentColor),
            ),
            ClipPath(
              clipper: const RynkHeartClipper(),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      RynkColors.purpleBright,
                      accentColor,
                      RynkColors.purpleDeep,
                    ],
                  ),
                ),
                child: const Padding(
                  padding: EdgeInsets.only(bottom: 4),
                  child: Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
            ),
            IgnorePointer(
              child: CustomPaint(
                size: Size(size, size),
                painter: RynkHeartBorderPainter(
                  borderColor: RynkColors.lavenderSoft,
                  strokeWidth: 1.8,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeartButtonGlowPainter extends CustomPainter {
  const _HeartButtonGlowPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildRynkHeartPath(size);
    canvas.drawPath(
      path,
      Paint()
        ..color = accentColor.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
  }

  @override
  bool shouldRepaint(covariant _HeartButtonGlowPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}

/// Corazón Morado Metálico oficial de Rynk (cero rojo):
/// degradado metálico (#2E1065 -> #7C3AED -> #C4B5FD -> #5B21B6) + brillo especular curvo.
class MetallicPurpleHeart extends StatelessWidget {
  const MetallicPurpleHeart({
    super.key,
    this.size = 20,
    this.glow = true,
    this.baseColor,
    this.dimmed = false,
  });

  final double size;
  final bool glow;
  final Color? baseColor;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MetallicPurpleHeartPainter(
          glow: glow,
          baseColor: baseColor,
          dimmed: dimmed,
        ),
      ),
    );
  }
}

class _MetallicPurpleHeartPainter extends CustomPainter {
  const _MetallicPurpleHeartPainter({
    required this.glow,
    required this.baseColor,
    required this.dimmed,
  });

  final bool glow;
  final Color? baseColor;
  final bool dimmed;

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildRynkHeartPath(size, inset: size.width * 0.04);

    final List<Color> gradientColors;
    if (baseColor != null) {
      final hsl = HSLColor.fromColor(baseColor!);
      final dark = hsl
          .withLightness((hsl.lightness * 0.45).clamp(0.12, 0.85))
          .toColor();
      final light = hsl
          .withLightness((hsl.lightness * 1.28).clamp(0.35, 0.96))
          .toColor();
      gradientColors = [dark, baseColor!, light, dark];
    } else {
      gradientColors = const [
        Color(0xFF2E1065),
        Color(0xFF7C3AED),
        Color(0xFFC4B5FD),
        Color(0xFF5B21B6),
      ];
    }

    if (glow && !dimmed) {
      canvas.drawPath(
        path,
        Paint()
          ..color = (baseColor ?? const Color(0xFF8B5CF6))
              .withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.36, 0.64, 1.0],
        colors: dimmed
            ? gradientColors.map((c) => c.withValues(alpha: 0.36)).toList()
            : gradientColors,
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, fillPaint);

    // Borde metálico lavanda sutil
    canvas.drawPath(
      path,
      Paint()
        ..color = (baseColor ?? const Color(0xFFD8C2FF))
            .withValues(alpha: dimmed ? 0.55 : 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.width * 0.065).clamp(0.9, 2.2),
    );

    // Brillo especular curvo sobre el lóbulo superior izquierdo
    final highlightPath = Path()
      ..moveTo(size.width * 0.18, size.height * 0.36)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height * 0.17,
        size.width * 0.39,
        size.height * 0.19,
      );
    canvas.drawPath(
      highlightPath,
      Paint()
        ..color = Colors.white.withValues(alpha: dimmed ? 0.22 : 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.width * 0.075).clamp(1.0, 2.6)
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MetallicPurpleHeartPainter oldDelegate) =>
      oldDelegate.glow != glow ||
      oldDelegate.baseColor != baseColor ||
      oldDelegate.dimmed != dimmed;
}

