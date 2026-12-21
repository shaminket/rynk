import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class _CompressRequest {
  const _CompressRequest({
    required this.sourceBytes,
    required this.maxDimension,
    required this.quality,
  });

  final Uint8List sourceBytes;
  final int maxDimension;
  final int quality;
}

Uint8List _compressInIsolate(_CompressRequest req) {
  final decoded = img.decodeImage(req.sourceBytes);
  if (decoded == null) {
    return req.sourceBytes;
  }

  // Corrige orientación EXIF antes de guardar
  final oriented = img.bakeOrientation(decoded);

  img.Image resized = oriented;
  if (oriented.width > req.maxDimension || oriented.height > req.maxDimension) {
    if (oriented.width >= oriented.height) {
      resized = img.copyResize(oriented, width: req.maxDimension);
    } else {
      resized = img.copyResize(oriented, height: req.maxDimension);
    }
  }

  return Uint8List.fromList(
    img.encodeJpg(resized, quality: req.quality),
  );
}

/// Guarda SIEMPRE la fotografía completa original comprimida eficientemente
/// para cuidar el almacenamiento del dispositivo.
class ImageStorageService {
  ImageStorageService._();

  static const String photosFolderName = 'rynk_photos';

  static Future<Directory> getPhotosDirectory() async {
    final docDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(docDir.path, photosFolderName));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }
    return photosDir;
  }

  static Future<String> saveCompressedFullPhoto({
    required String sourcePath,
    required String momentId,
  }) async {
    final sourceFile = File(sourcePath);
    final rawBytes = await sourceFile.readAsBytes();

    final compressedBytes = await compute(
      _compressInIsolate,
      _CompressRequest(
        sourceBytes: rawBytes,
        maxDimension: 1920,
        quality: 82,
      ),
    );

    final photosDir = await getPhotosDirectory();
    final targetPath = p.join(photosDir.path, 'rynk_$momentId.jpg');
    final targetFile = File(targetPath);
    await targetFile.writeAsBytes(compressedBytes, flush: true);
    return targetPath;
  }
}
