import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Administra el almacenamiento local de audios ambientales opcionales (.m4a / AAC, máx. 10s).
class AudioStorageService {
  AudioStorageService._();

  static const String audioFolderName = 'rynk_audio';

  static Future<Directory> getAudioDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final audioDir = Directory(p.join(appDir.path, audioFolderName));
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }
    return audioDir;
  }

  static Future<String> createTempRecordingPath() async {
    final tempDir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    return p.join(tempDir.path, 'rynk_ambient_tmp_$stamp.m4a');
  }

  /// Copia el audio temporal (.m4a) al almacenamiento permanente de la app vinculado al momento.
  static Future<String> saveAmbientAudio({
    required String tempPath,
    required String momentId,
  }) async {
    final audioDir = await getAudioDirectory();
    final destPath = p.join(audioDir.path, 'audio_$momentId.m4a');
    final source = File(tempPath);
    if (!await source.exists()) {
      throw Exception('El archivo de audio grabado no existe.');
    }
    await source.copy(destPath);
    try {
      await source.delete();
    } catch (_) {}
    return destPath;
  }

  static Future<void> deleteFileIfExists(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }
}
