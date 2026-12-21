import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shared/widgets/rynk_heart.dart';

/// Universo espacial evolutivo en el fondo de la Pantalla Principal de Rynk.
///
/// - Si `streakDays == 0`, el espacio queda vacío y solitario.
/// - Días 1 a 35: planetas en forma de corazón (medianos y pequeños) orbitando
///   suavemente alrededor del astronauta con variaciones procedurales (tamaño,
///   brillo, cráteres y anillos planetarios inclinados).
/// - Días 36 en adelante: cada día adicional agrega mini lunas-corazón brillantes
///   en el fondo profundo del espacio, manteniendo 60 FPS fluidos.
/// - Regla estricta: CERO color rojo ni rosa (solo morado metálico, lavanda,
///   azul eléctrico, índigo profundo y negro estelar).
class StreakHeartUniverse extends StatelessWidget {
  const StreakHeartUniverse({
    super.key,
    required this.orbitAnimation,
    required this.streakDays,
    this.newPlanetProgress = 1.0,
    this.highlightNewest = false,
    this.isLandscape = false,
    this.hasDuoPerfectoRing = false,
    this.hasWeeklyCosmicTrail = false,
  });

  final Animation<double> orbitAnimation;
  final int streakDays;
  final double newPlanetProgress;
  final bool highlightNewest;
  final bool isLandscape;
  final bool hasDuoPerfectoRing;
  final bool hasWeeklyCosmicTrail;

  @override
  Widget build(BuildContext context) {
    if (streakDays <= 0) {
      return const SizedBox.shrink();
    }

    return RepaintBoundary(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: orbitAnimation,
          builder: (context, _) {
            return CustomPaint(
              painter: _StreakHeartUniversePainter(
                t: orbitAnimation.value,
                streakDays: streakDays,
                newPlanetProgress: newPlanetProgress,
                highlightNewest: highlightNewest,
                isLandscape: isLandscape,
                hasDuoPerfectoRing: hasDuoPerfectoRing,
                hasWeeklyCosmicTrail: hasWeeklyCosmicTrail,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _PlanetPalette {
  const _PlanetPalette({
    required this.dark,
    required this.mid,
    required this.light,
    required this.rim,
    required this.ring,
    required this.glow,
  });

  final Color dark;
  final Color mid;
  final Color light;
  final Color rim;
  final Color ring;
  final Color glow;
}

class _StreakHeartUniversePainter extends CustomPainter {
  _StreakHeartUniversePainter({
    required this.t,
    required this.streakDays,
    required this.newPlanetProgress,
    required this.highlightNewest,
    required this.isLandscape,
    required this.hasDuoPerfectoRing,
    required this.hasWeeklyCosmicTrail,
  });

  final double t;
  final int streakDays;
  final double newPlanetProgress;
  final bool highlightNewest;
  final bool isLandscape;
  final bool hasDuoPerfectoRing;
  final bool hasWeeklyCosmicTrail;

  // Paletas estrictamente libres de rojo y rosa:
  // morado metálico, lavanda, azul eléctrico, índigo profundo y negro estelar.
  static const List<_PlanetPalette> _palettes = [
    // 0: Morado Metálico
    _PlanetPalette(
      dark: Color(0xFF1E0A3C),
      mid: Color(0xFF7C3AED),
      light: Color(0xFFC4B5FD),
      rim: Color(0xFFDDD6FE),
      ring: Color(0xFFA78BFA),
      glow: Color(0xFF7C3AED),
    ),
    // 1: Azul Eléctrico Estelar
    _PlanetPalette(
      dark: Color(0xFF0A1438),
      mid: Color(0xFF2563EB),
      light: Color(0xFF38BDF8),
      rim: Color(0xFFBAE6FD),
      ring: Color(0xFF60A5FA),
      glow: Color(0xFF38BDF8),
    ),
    // 2: Índigo Nebulosa
    _PlanetPalette(
      dark: Color(0xFF14103B),
      mid: Color(0xFF4F46E5),
      light: Color(0xFFA5B4FC),
      rim: Color(0xFFC7D2FE),
      ring: Color(0xFF818CF8),
      glow: Color(0xFF6366F1),
    ),
    // 3: Obsidiana Lavanda
    _PlanetPalette(
      dark: Color(0xFF090714),
      mid: Color(0xFF5B21B6),
      light: Color(0xFFDDD6FE),
      rim: Color(0xFFEDE9FE),
      ring: Color(0xFFC4B5FD),
      glow: Color(0xFF8B5CF6),
    ),
    // 4: Amatista Profundo
    _PlanetPalette(
      dark: Color(0xFF1B0B36),
      mid: Color(0xFF8B5CF6),
      light: Color(0xFFE9D5FF),
      rim: Color(0xFFF3E8FF),
      ring: Color(0xFF38BDF8),
      glow: Color(0xFFA855F7),
    ),
    // 5: Cian Índigo Espacial
    _PlanetPalette(
      dark: Color(0xFF09122B),
      mid: Color(0xFF3730A3),
      light: Color(0xFF7DD3FC),
      rim: Color(0xFFE0F2FE),
      ring: Color(0xFFA78BFA),
      glow: Color(0xFF3B82F6),
    ),
  ];

  static final Path _unitHeartPath = buildRynkHeartPath(const Size(1.0, 1.0));

  double _hash(int seed) {
    final x = math.sin(seed * 127.1 + 311.7) * 43758.5453123;
    return x - x.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (streakDays <= 0 || size.isEmpty) return;

    final mainCount = math.min(streakDays, 35);
    final moonCount = (streakDays - 35).clamp(0, 365);
    final newestIndex = streakDays - 1;

    // 1. Fondo profundo: mini lunas-corazón brillantes para días 36+
    if (moonCount > 0) {
      _paintDeepSpaceMoons(canvas, size, moonCount, newestIndex);
    }

    // 2. Plano medio/trasero: planetas-corazón (días 1 a 35) orbitando al astronauta
    _paintOrbitingHeartPlanets(canvas, size, mainCount, newestIndex);
  }

  void _paintDeepSpaceMoons(
    Canvas canvas,
    Size size,
    int moonCount,
    int newestIndex,
  ) {
    final phase = t * 2 * math.pi;

    for (int j = 0; j < moonCount; j++) {
      final dayIndex = 35 + j;
      final h1 = _hash(dayIndex * 7 + 1);
      final h2 = _hash(dayIndex * 7 + 2);
      final h3 = _hash(dayIndex * 7 + 3);
      final h4 = _hash(dayIndex * 7 + 4);

      final palette = _palettes[dayIndex % _palettes.length];
      final baseX = (0.06 + h1 * 0.88) * size.width;
      final baseY = (0.08 + h2 * 0.78) * size.height;

      // Deriva ultra sutil
      final driftX = math.sin(phase + h3 * 2 * math.pi) * (3.5 + h4 * 5.0);
      final driftY = math.cos(phase + h4 * 2 * math.pi) * (3.0 + h3 * 4.5);
      final center = Offset(baseX + driftX, baseY + driftY);

      final twinkle = 0.55 + 0.45 * math.sin(phase * 2 + h2 * 10);
      double moonSize = 5.5 + h3 * 4.5;

      final isNewest = highlightNewest && dayIndex == newestIndex;
      if (isNewest && newPlanetProgress < 1.0) {
        final pop = Curves.easeOutBack.transform(
          newPlanetProgress.clamp(0.0, 1.0),
        );
        moonSize *= pop;
        _paintEntranceSparkle(canvas, center, 22.0, palette, newPlanetProgress);
      }

      // Halo suave ligero
      canvas.drawCircle(
        center,
        moonSize * 1.05,
        Paint()
          ..shader = RadialGradient(
            colors: [
              palette.light.withValues(alpha: 0.34 * twinkle),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: center, radius: moonSize * 1.05),
          ),
      );

      // Silueta mini corazón
      canvas.save();
      canvas.translate(center.dx - moonSize / 2, center.dy - moonSize / 2);
      canvas.scale(moonSize, moonSize);
      canvas.drawPath(
        _unitHeartPath,
        Paint()..color = palette.light.withValues(alpha: 0.68 * twinkle),
      );
      canvas.restore();
    }
  }

  void _paintOrbitingHeartPlanets(
    Canvas canvas,
    Size size,
    int mainCount,
    int newestIndex,
  ) {
    final cx = size.width * (isLandscape ? 0.45 : 0.50);
    final cy = size.height * (isLandscape ? 0.50 : 0.44);
    final phase = t * 2 * math.pi;

    // Radio orbital exterior para rodear al astronauta sin tapar su rostro ni los botones
    final baseRx = size.width * (isLandscape ? 0.35 : 0.41);
    final baseRy = size.height * (isLandscape ? 0.37 : 0.34);
    final scaleFactor = (size.shortestSide / 390.0).clamp(0.85, 1.35);

    const goldenAngle = 2.399963229728653; // ~137.5° para distribución armónica

    for (int i = 0; i < mainCount; i++) {
      final h1 = _hash(i * 13 + 3);
      final h2 = _hash(i * 13 + 7);
      final h3 = _hash(i * 13 + 11);
      final h4 = _hash(i * 13 + 17);

      final palette = _palettes[i % _palettes.length];

      // Capa orbital (anillo interior-medio vs anillo exterior)
      final ringBand = 0.72 + (i % 4) * 0.11 + h1 * 0.08;
      final speedDir = i.isEven ? 1.0 : -1.0;
      final orbitAngle =
          (i * goldenAngle) + phase * speedDir * (0.20 + (i % 3) * 0.08);

      final bobY = math.sin(phase * 2 + h2 * 6.28) * (4.0 + h3 * 4.5);
      final px = (cx + math.cos(orbitAngle) * baseRx * ringBand)
          .clamp(22.0, size.width - 22.0);
      final py = (cy + math.sin(orbitAngle) * baseRy * ringBand + bobY)
          .clamp(58.0, size.height - (isLandscape ? 38.0 : 122.0));
      final center = Offset(px, py);

      // Tamaño variado según índice (pequeños y medianos)
      double planetSize = (17.0 + h2 * 16.5) * scaleFactor;
      final hasRing = h3 > 0.58;
      final tilt = (h4 - 0.5) * 0.95;

      final isNewest = highlightNewest && i == newestIndex;
      if (isNewest && newPlanetProgress < 1.0) {
        final pop = Curves.easeOutBack.transform(
          newPlanetProgress.clamp(0.0, 1.0),
        );
        planetSize *= pop.clamp(0.05, 1.35);
        _paintEntranceSparkle(
          canvas,
          center,
          planetSize * 1.45,
          palette,
          newPlanetProgress,
        );
      }

      // Efecto cósmico semanal (Misión Semanal cumplida): estela brillante y mini luna decorativa
      if (hasWeeklyCosmicTrail && i < 6) {
        final trailAngle = orbitAngle - speedDir * 0.14;
        final tx = (cx + math.cos(trailAngle) * baseRx * ringBand)
            .clamp(16.0, size.width - 16.0);
        final ty = (cy + math.sin(trailAngle) * baseRy * ringBand + bobY)
            .clamp(48.0, size.height - (isLandscape ? 30.0 : 114.0));
        canvas.drawLine(
          Offset(tx, ty),
          center,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Colors.transparent,
                const Color(0xFF38BDF8).withValues(alpha: 0.55),
              ],
            ).createShader(Rect.fromPoints(Offset(tx, ty), center))
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
        final moonOffset = Offset(
          center.dx + math.cos(phase * 3 + i) * (planetSize * 0.78),
          center.dy + math.sin(phase * 3 + i) * (planetSize * 0.52),
        );
        canvas.drawCircle(
          moonOffset,
          2.8,
          Paint()..color = const Color(0xFFE0F2FE).withValues(alpha: 0.9),
        );
      }

      _drawSingleHeartPlanet(
        canvas: canvas,
        center: center,
        size: planetSize,
        palette: palette,
        hasRing: hasRing || (hasDuoPerfectoRing && i == 0),
        tilt: tilt,
        seed: i,
        alpha: 0.72 + h1 * 0.24,
      );

      // Premio especial Dúo Perfecto: anillo brillante doble alrededor del planeta-corazón #1
      if (hasDuoPerfectoRing && i == 0) {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate(tilt - 0.18);
        final duoRingRect = Rect.fromCenter(
          center: Offset.zero,
          width: planetSize * 2.05,
          height: planetSize * 0.62,
        );
        canvas.drawOval(
          duoRingRect,
          Paint()
            ..shader = const LinearGradient(
              colors: [
                Color(0xFFC4B5FD),
                Color(0xFF38BDF8),
                Color(0xFF7C3AED),
              ],
            ).createShader(duoRingRect)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
        canvas.restore();
      }
    }
  }

  void _drawSingleHeartPlanet({
    required Canvas canvas,
    required Offset center,
    required double size,
    required _PlanetPalette palette,
    required bool hasRing,
    required double tilt,
    required int seed,
    required double alpha,
  }) {
    final radius = size * 0.5;

    // 1. Brillo suave exterior (RadialGradient rápido sin blur costoso)
    canvas.drawCircle(
      center,
      radius * 1.65,
      Paint()
        ..shader = RadialGradient(
          colors: [
            palette.glow.withValues(alpha: 0.30 * alpha),
            palette.mid.withValues(alpha: 0.08 * alpha),
            Colors.transparent,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius * 1.65)),
    );

    // 2. Mitad trasera del anillo planetario (si aplica)
    if (hasRing) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(tilt);
      final ringRect = Rect.fromCenter(
        center: Offset.zero,
        width: size * 1.65,
        height: size * 0.44,
      );
      canvas.drawArc(
        ringRect,
        math.pi,
        math.pi,
        false,
        Paint()
          ..color = palette.ring.withValues(alpha: 0.42 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (size * 0.08).clamp(1.2, 2.6),
      );
      canvas.restore();
    }

    // 3. Cuerpo del planeta en forma de corazón con degradado metálico + cráteres
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(tilt * 0.28);
    canvas.translate(-radius, -radius);

    final rect = Rect.fromLTWH(0, 0, size, size);
    final heartPath = _unitHeartPath.transform(
      Matrix4.diagonal3Values(size, size, 1.0).storage,
    );

    canvas.drawPath(
      heartPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0.0, 0.38, 0.72, 1.0],
          colors: [
            palette.light.withValues(alpha: alpha),
            palette.mid.withValues(alpha: alpha),
            palette.dark.withValues(alpha: alpha),
            palette.mid.withValues(alpha: 0.85 * alpha),
          ],
        ).createShader(rect),
    );

    // Cráteres sutiles dentro del corazón
    canvas.save();
    canvas.clipPath(heartPath);
    final c1x = size * (0.28 + _hash(seed * 5 + 1) * 0.22);
    final c1y = size * (0.34 + _hash(seed * 5 + 2) * 0.20);
    final c1r = size * (0.075 + _hash(seed * 5 + 3) * 0.055);
    canvas.drawCircle(
      Offset(c1x, c1y),
      c1r,
      Paint()..color = palette.dark.withValues(alpha: 0.38 * alpha),
    );
    canvas.drawCircle(
      Offset(c1x - c1r * 0.18, c1y - c1r * 0.18),
      c1r * 0.88,
      Paint()
        ..color = palette.rim.withValues(alpha: 0.16 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7,
    );

    final c2x = size * (0.56 + _hash(seed * 5 + 4) * 0.18);
    final c2y = size * (0.52 + _hash(seed * 5 + 5) * 0.18);
    final c2r = size * (0.055 + _hash(seed * 5 + 6) * 0.04);
    canvas.drawCircle(
      Offset(c2x, c2y),
      c2r,
      Paint()..color = palette.dark.withValues(alpha: 0.32 * alpha),
    );
    canvas.restore();

    // Borde metálico sutil
    canvas.drawPath(
      heartPath,
      Paint()
        ..color = palette.rim.withValues(alpha: 0.58 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size * 0.045).clamp(0.8, 1.5),
    );

    // Reflejo especular curvo en lóbulo izquierdo
    final spec = Path()
      ..moveTo(size * 0.20, size * 0.35)
      ..quadraticBezierTo(
        size * 0.23,
        size * 0.18,
        size * 0.39,
        size * 0.20,
      );
    canvas.drawPath(
      spec,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size * 0.06).clamp(0.9, 2.0)
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // 4. Mitad delantera del anillo planetario (pasa por enfrente del planeta)
    if (hasRing) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(tilt);
      final ringRect = Rect.fromCenter(
        center: Offset.zero,
        width: size * 1.65,
        height: size * 0.44,
      );
      canvas.drawArc(
        ringRect,
        0,
        math.pi,
        false,
        Paint()
          ..color = palette.rim.withValues(alpha: 0.75 * alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = (size * 0.085).clamp(1.3, 2.8)
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }
  }

  void _paintEntranceSparkle(
    Canvas canvas,
    Offset center,
    double maxRadius,
    _PlanetPalette palette,
    double progress,
  ) {
    final fade = (1.0 - progress).clamp(0.0, 1.0);
    if (fade <= 0.01) return;

    final ringRadius = maxRadius * (0.35 + 0.85 * Curves.easeOut.transform(progress));
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = palette.rim.withValues(alpha: 0.65 * fade)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * fade,
    );

    // 8 destellos radiales
    final rayPaint = Paint()
      ..color = palette.light.withValues(alpha: 0.85 * fade)
      ..strokeWidth = 1.6 * fade
      ..strokeCap = StrokeCap.round;

    for (int k = 0; k < 8; k++) {
      final angle = k * (math.pi / 4) + progress * 0.5;
      final r1 = ringRadius * 0.55;
      final r2 = ringRadius * 1.15;
      canvas.drawLine(
        Offset(center.dx + math.cos(angle) * r1, center.dy + math.sin(angle) * r1),
        Offset(center.dx + math.cos(angle) * r2, center.dy + math.sin(angle) * r2),
        rayPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StreakHeartUniversePainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.streakDays != streakDays ||
      oldDelegate.newPlanetProgress != newPlanetProgress ||
      oldDelegate.highlightNewest != highlightNewest ||
      oldDelegate.isLandscape != isLandscape ||
      oldDelegate.hasDuoPerfectoRing != hasDuoPerfectoRing ||
      oldDelegate.hasWeeklyCosmicTrail != hasWeeklyCosmicTrail;
}
