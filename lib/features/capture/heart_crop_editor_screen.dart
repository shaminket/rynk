import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../shared/widgets/rynk_heart.dart';
import 'moment_registration_screen.dart';

/// Editor rápido para fotos subidas desde la galería del teléfono:
/// permite arrastrar y hacer zoom para encuadrar la foto dentro del Corazón de Rynk,
/// conservando SIEMPRE la foto completa original.
class HeartCropEditorScreen extends StatefulWidget {
  const HeartCropEditorScreen({
    super.key,
    required this.controller,
    required this.sourcePhotoPath,
  });

  final RynkController controller;
  final String sourcePhotoPath;

  @override
  State<HeartCropEditorScreen> createState() => _HeartCropEditorScreenState();
}

class _HeartCropEditorScreenState extends State<HeartCropEditorScreen> {
  double _offsetX = 0.0;
  double _offsetY = 0.0;
  double _scale = 1.0;
  double _baseScale = 1.0;

  void _resetCrop() {
    setState(() {
      _offsetX = 0.0;
      _offsetY = 0.0;
      _scale = 1.0;
    });
  }

  Future<void> _continueToRegistration() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => MomentRegistrationScreen(
          controller: widget.controller,
          sourcePhotoPath: widget.sourcePhotoPath,
          isLiveMoment: false,
          filterId: 'natural',
          cropOffsetX: _offsetX,
          cropOffsetY: _offsetY,
          cropScale: _scale,
        ),
      ),
    );
    if (saved == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: RynkColors.pitchBlack,
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            MetallicPurpleHeart(size: 20),
            SizedBox(width: 8),
            Text('Encuadra tu corazón'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _resetCrop,
            child: const Text(
              'Centrar',
              style: TextStyle(color: RynkColors.lavenderGlow),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Text(
                'Arrastra y pellizca para elegir qué parte vive dentro del corazón. '
                'Tu foto completa original se conserva intacta.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: RynkColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final side =
                        constraints.biggest.shortestSide.clamp(240.0, 460.0);
                    return SizedBox(
                      width: side,
                      height: side,
                      child: GestureDetector(
                        onScaleStart: (_) => _baseScale = _scale,
                        onScaleUpdate: (details) {
                          setState(() {
                            _scale =
                                (_baseScale * details.scale).clamp(1.0, 3.5);
                            _offsetX = (_offsetX +
                                    details.focalPointDelta.dx / (side * 0.5))
                                .clamp(-1.2, 1.2);
                            _offsetY = (_offsetY +
                                    details.focalPointDelta.dy / (side * 0.5))
                                .clamp(-1.2, 1.2);
                          });
                        },
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ColoredBox(
                                color: RynkColors.obsidian,
                                child: Transform.translate(
                                  offset: Offset(
                                    _offsetX * side * 0.5,
                                    _offsetY * side * 0.5,
                                  ),
                                  child: Transform.scale(
                                    scale: _scale,
                                    child: Image.file(
                                      File(widget.sourcePhotoPath),
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ),
                              const IgnorePointer(
                                child: CustomPaint(
                                  painter: RynkHeartGuidePainter(
                                    heartSizeRatio: 0.94,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.zoom_in_rounded,
                    color: RynkColors.textMuted,
                    size: 20,
                  ),
                  Expanded(
                    child: Slider(
                      value: _scale,
                      min: 1.0,
                      max: 3.5,
                      activeColor: RynkColors.purpleBright,
                      inactiveColor: RynkColors.borderSubtle,
                      onChanged: (v) => setState(() => _scale = v),
                    ),
                  ),
                  Text(
                    '${_scale.toStringAsFixed(1)}x',
                    style: const TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _continueToRegistration,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Continuar al registro'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
