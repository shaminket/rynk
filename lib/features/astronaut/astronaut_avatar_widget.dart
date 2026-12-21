import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/services/astronaut_prefs_service.dart';
import '../../core/theme/rynk_theme.dart';

/// Widget del Astronauta de Rynk en 3 capas exactas:
/// 1. Capa inferior (dentro del visor): foto propia (ClipOval) o emoji.
/// 2. Capa media: imagen PNG transparente del astronauta según estado de racha.
/// 3. Capa superior: reflejo curvo sutil de vidrio (CustomPainter blanco/lavanda).
///
/// Incluye animación continua de flotación espacial + rebote al tocar (`onTap`)
/// y personalización del visor al mantener presionado (`onLongPress`).
class AstronautAvatarWidget extends StatefulWidget {
  const AstronautAvatarWidget({
    super.key,
    required this.mood,
    required this.visorConfig,
    this.size = 280,
    this.onTap,
    this.onLongPress,
    this.enableFloatAnimation = true,
  });

  final AstronautMood mood;
  final AstronautVisorConfig visorConfig;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool enableFloatAnimation;

  @override
  State<AstronautAvatarWidget> createState() => _AstronautAvatarWidgetState();
}

class _AstronautAvatarWidgetState extends State<AstronautAvatarWidget>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _bounceCtrl;
  late final Animation<double> _bounceScale;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    );
    if (widget.enableFloatAnimation) {
      _floatCtrl.repeat();
    }

    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _bounceScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 0.90)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 28,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.90, end: 1.07)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.07, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
    ]).animate(_bounceCtrl);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _bounceCtrl.dispose();
    super.dispose();
  }

  void _handleTap() {
    _bounceCtrl.forward(from: 0);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;

    // Coordenadas calibradas exactamente al óvalo transparente del casco en los 6 PNGs
    final visorLeft = s * 0.315;
    final visorTop = s * 0.172;
    final visorWidth = s * 0.37;
    final visorHeight = s * 0.275;

    final stack = SizedBox(
      width: s,
      height: s,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Halo morado espacial sutil detrás del personaje
          Container(
            width: s * 0.72,
            height: s * 0.72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  RynkColors.purplePrimary.withValues(alpha: 0.28),
                  RynkColors.purpleDeep.withValues(alpha: 0.08),
                  Colors.transparent,
                ],
              ),
            ),
          ),

          // CAPA 1 (INFERIOR): Contenido dentro del visor (foto recortada o emoji)
          Positioned(
            left: visorLeft,
            top: visorTop,
            width: visorWidth,
            height: visorHeight,
            child: ClipOval(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.2, -0.3),
                    radius: 0.95,
                    colors: [
                      Color(0xFF221445),
                      Color(0xFF0C0818),
                    ],
                  ),
                ),
                child: _buildVisorContent(visorWidth, visorHeight),
              ),
            ),
          ),

          // CAPA 2 (MEDIA): Imagen transparente del astronauta según estado de racha
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: Image.asset(
                widget.mood.assetPath,
                key: ValueKey(widget.mood.assetPath),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Image.asset(
                  AstronautMood.fallbackAsset,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),

          // CAPA 3 (SUPERIOR): Reflejo curvo sutil de vidrio sobre el visor
          Positioned(
            left: s * 0.335,
            top: s * 0.188,
            width: s * 0.33,
            height: s * 0.242,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _VisorGlassReflectionPainter(),
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _handleTap,
      onLongPress: widget.onLongPress,
      child: AnimatedBuilder(
        animation: Listenable.merge([_floatCtrl, _bounceCtrl]),
        builder: (context, child) {
          final phase = _floatCtrl.value * 2 * math.pi;
          final dy = widget.enableFloatAnimation ? math.sin(phase) * 7.5 : 0.0;
          final angle =
              widget.enableFloatAnimation ? math.cos(phase) * 0.018 : 0.0;
          return Transform.translate(
            offset: Offset(0, dy),
            child: Transform.rotate(
              angle: angle,
              child: Transform.scale(
                scale: _bounceScale.value,
                child: child,
              ),
            ),
          );
        },
        child: stack,
      ),
    );
  }

  Widget _buildVisorContent(double w, double h) {
    final cfg = widget.visorConfig;

    if (cfg.type == VisorContentType.photo &&
        cfg.photoPath != null &&
        File(cfg.photoPath!).existsSync()) {
      return Transform.translate(
        offset: Offset(cfg.offsetX * w, cfg.offsetY * h),
        child: Transform.scale(
          scale: cfg.scale.clamp(0.8, 4.0),
          child: Image.file(
            File(cfg.photoPath!),
            fit: BoxFit.cover,
            width: w,
            height: h,
          ),
        ),
      );
    }

    if (cfg.type == VisorContentType.emoji &&
        cfg.emoji != null &&
        cfg.emoji!.isNotEmpty) {
      return Center(
        child: Text(
          cfg.emoji!,
          style: TextStyle(fontSize: h * 0.56, height: 1.0),
        ),
      );
    }

    // Estado inicial vacío: silueta sutil invitando a personalizar
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.add_reaction_outlined,
            color: RynkColors.lavenderGlow.withValues(alpha: 0.72),
            size: h * 0.34,
          ),
          const SizedBox(height: 2),
          Text(
            'Tu rostro',
            style: TextStyle(
              color: RynkColors.lavenderSoft.withValues(alpha: 0.65),
              fontSize: (h * 0.12).clamp(8.0, 12.0),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Dibuja un reflejo curvo sutil de vidrio (blanco/lavanda) sobre el casco del astronauta.
class _VisorGlassReflectionPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Arco especular principal superior izquierdo
    final upperArc = Path()
      ..moveTo(size.width * 0.16, size.height * 0.42)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height * 0.12,
        size.width * 0.54,
        size.height * 0.11,
      );

    final upperPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: 0.36),
          RynkColors.lavenderSoft.withValues(alpha: 0.14),
          Colors.transparent,
        ],
      ).createShader(Offset.zero & size)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.07).clamp(4.0, 10.0)
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    canvas.drawPath(upperArc, upperPaint);

    // Pequeño destello puntual en el borde superior izquierdo
    canvas.drawCircle(
      Offset(size.width * 0.25, size.height * 0.22),
      (size.width * 0.032).clamp(2.0, 5.0),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.38)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );

    // Reflejo curvo secundario muy tenue en la parte inferior derecha
    final lowerArc = Path()
      ..moveTo(size.width * 0.56, size.height * 0.88)
      ..quadraticBezierTo(
        size.width * 0.80,
        size.height * 0.84,
        size.width * 0.88,
        size.height * 0.62,
      );

    final lowerPaint = Paint()
      ..color = RynkColors.lavenderGlow.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.035).clamp(2.0, 5.0)
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.0);
    canvas.drawPath(lowerArc, lowerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
