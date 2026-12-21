import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../filters/rynk_filters.dart';

class _EncodeRgbaRequest {
  const _EncodeRgbaRequest({
    required this.rgbaBytes,
    required this.width,
    required this.height,
    required this.quality,
  });

  final Uint8List rgbaBytes;
  final int width;
  final int height;
  final int quality;
}

Uint8List _encodeRgbaToJpg(_EncodeRgbaRequest req) {
  final image = img.Image.fromBytes(
    width: req.width,
    height: req.height,
    bytes: req.rgbaBytes.buffer,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return Uint8List.fromList(img.encodeJpg(image, quality: req.quality));
}

/// Aplica permanentemente sobre la foto capturada:
/// 1) Encuadre vertical uniforme (`3:4`) si la captura vino en orientación horizontal (ej. tablet).
/// 2) Matriz de color, tinte y viñeta cinematográfica del filtro seleccionado.
/// 3) Sello discreto de hora en vivo (para la Colección Hora & Paleta Rynk).
class CameraPhotoBaker {
  CameraPhotoBaker._();

  static const double portraitAspectRatio = 3.0 / 4.0;

  static Future<String> bakeCapturedPhoto({
    required String sourcePath,
    required RynkPhotoFilter filter,
    required DateTime capturedAt,
    bool enforcePortraitRatio = false,
  }) async {
    final sourceFile = File(sourcePath);
    final rawBytes = await sourceFile.readAsBytes();

    final codec = await ui.instantiateImageCodec(
      rawBytes,
      targetWidth: 1440,
    );
    final frame = await codec.getNextFrame();
    final ui.Image srcImage = frame.image;

    try {
      final srcW = srcImage.width.toDouble();
      final srcH = srcImage.height.toDouble();
      final needsCrop = enforcePortraitRatio || (srcW > srcH * 0.92);

      // Si no hay filtro activo ni recorte vertical pendiente, devolvemos la foto tal cual.
      if (filter.isIdentity && !needsCrop) {
        return sourcePath;
      }

      Rect srcRect = Rect.fromLTWH(0, 0, srcW, srcH);
      double outW = srcW;
      double outH = srcH;

      if (needsCrop) {
        final currentRatio = srcW / srcH;
        if (currentRatio > portraitAspectRatio) {
          final cropW = srcH * portraitAspectRatio;
          final left = (srcW - cropW) / 2.0;
          srcRect = Rect.fromLTWH(left, 0, cropW, srcH);
          outW = cropW;
          outH = srcH;
        } else if (currentRatio < portraitAspectRatio * 0.96) {
          final cropH = srcW / portraitAspectRatio;
          final top = (srcH - cropH) / 2.0;
          srcRect = Rect.fromLTWH(0, top, srcW, cropH);
          outW = srcW;
          outH = cropH;
        }
      }

      // Escalamos de forma estrictamente proporcional si supera el tope de resolución
      double scale = 1.0;
      if (outW > 1440) {
        scale = 1440 / outW;
      }
      if (outH * scale > 1920) {
        scale = 1920 / outH;
      }
      final targetW = (outW * scale).round().clamp(320, 1440);
      final targetH = (outH * scale).round().clamp(320, 1920);
      final dstRect = Rect.fromLTWH(
        0,
        0,
        targetW.toDouble(),
        targetH.toDouble(),
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, dstRect);

      // 1. Foto con matriz de color del filtro
      final imagePaint = Paint()
        ..isAntiAlias = true
        ..filterQuality = FilterQuality.high
        ..colorFilter = filter.colorFilter;
      canvas.drawImageRect(srcImage, srcRect, dstRect, imagePaint);

      // 2. Tinte suave del filtro (si aplica)
      if (filter.tintColor != null && filter.tintOpacity > 0) {
        canvas.drawRect(
          dstRect,
          Paint()
            ..color = filter.tintColor!.withValues(alpha: filter.tintOpacity)
            ..blendMode = BlendMode.srcOver,
        );
      }

      // 3. Viñeta cinematográfica (ej. Eclipse)
      if (filter.hasVignette) {
        final vignettePaint = Paint()
          ..shader = RadialGradient(
            center: Alignment.center,
            radius: 0.78,
            stops: const [0.35, 0.72, 1.0],
            colors: [
              Colors.transparent,
              const Color(0xFF070510).withValues(alpha: 0.38),
              const Color(0xFF04030A).withValues(alpha: 0.84),
            ],
          ).createShader(dstRect);
        canvas.drawRect(dstRect, vignettePaint);
      }

      // 4. Sello discreto de hora en vivo (ubicado en la zona segura inferior del corazón)
      if (filter.showTimeStamp) {
        _paintLiveTimeStamp(
          canvas: canvas,
          size: Size(targetW.toDouble(), targetH.toDouble()),
          capturedAt: capturedAt,
          accent: filter.tintColor ?? const Color(0xFFC4B5FD),
        );
      }

      final picture = recorder.endRecording();
      final rendered = await picture.toImage(targetW, targetH);
      try {
        final byteData =
            await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (byteData == null) return sourcePath;

        final jpgBytes = await compute(
          _encodeRgbaToJpg,
          _EncodeRgbaRequest(
            rgbaBytes: byteData.buffer.asUint8List(),
            width: targetW,
            height: targetH,
            quality: 90,
          ),
        );

        final tempDir = await getTemporaryDirectory();
        final outPath = p.join(
          tempDir.path,
          'rynk_baked_${DateTime.now().millisecondsSinceEpoch}.jpg',
        );
        await File(outPath).writeAsBytes(jpgBytes, flush: true);
        return outPath;
      } finally {
        rendered.dispose();
      }
    } finally {
      srcImage.dispose();
    }
  }

  static void _paintLiveTimeStamp({
    required Canvas canvas,
    required Size size,
    required DateTime capturedAt,
    required Color accent,
  }) {
    final timeText = DateFormat('HH:mm').format(capturedAt);
    final fontSize = (size.width * 0.052).clamp(24.0, 62.0);
    final textPainter = TextPainter(
      text: TextSpan(
        text: timeText,
        style: TextStyle(
          color: const Color(0xFFF5F3FF),
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 2.2,
          shadows: [
            Shadow(
              color: const Color(0xFF05040A).withValues(alpha: 0.72),
              blurRadius: fontSize * 0.35,
            ),
          ],
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();

    final padH = fontSize * 0.56;
    final padV = fontSize * 0.24;
    final pillW = textPainter.width + padH * 2;
    final pillH = textPainter.height + padV * 2;
    final pillRect = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.72),
      width: pillW,
      height: pillH,
    );
    final rrect = RRect.fromRectAndRadius(
      pillRect,
      Radius.circular(pillH * 0.5),
    );

    canvas.drawRRect(
      rrect,
      Paint()..color = const Color(0xFF0A0716).withValues(alpha: 0.54),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = accent.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (size.width * 0.0025).clamp(1.5, 3.0),
    );

    textPainter.paint(
      canvas,
      Offset(
        pillRect.left + padH,
        pillRect.top + padV,
      ),
    );
  }
}
