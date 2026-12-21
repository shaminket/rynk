import 'dart:io';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/database/rynk_database.dart';
import 'audio_storage_service.dart';
import 'image_storage_service.dart';

/// Exporta e importa copias de seguridad locales (.zip) listas para guardarse en Google Drive.
class BackupService {
  BackupService._();

  /// Empaqueta rynk.db + todas las fotos comprimidas + audios ambientales en un .zip
  /// y abre el menú nativo de Android para guardarlo en Google Drive o cualquier almacenamiento.
  static Future<String> exportBackupToShareSheet() async {
    final dbPath = await RynkDatabase.instance.getDatabasePath();
    final dbFile = File(dbPath);
    if (!await dbFile.exists()) {
      throw Exception('Todavía no hay datos guardados para respaldar.');
    }

    final archive = Archive();

    // 1. Base de datos SQLite (momentos + cápsulas del tiempo)
    final dbBytes = await dbFile.readAsBytes();
    archive.addFile(
      ArchiveFile(RynkDatabase.dbFileName, dbBytes.length, dbBytes),
    );

    // 2. Fotos comprimidas completas
    final photosDir = await ImageStorageService.getPhotosDirectory();
    if (await photosDir.exists()) {
      await for (final entity in photosDir.list()) {
        if (entity is File) {
          final bytes = await entity.readAsBytes();
          final relPath =
              '${ImageStorageService.photosFolderName}/${p.basename(entity.path)}';
          archive.addFile(ArchiveFile(relPath, bytes.length, bytes));
        }
      }
    }

    // 3. Audios ambientales locales (.m4a)
    final audioDir = await AudioStorageService.getAudioDirectory();
    if (await audioDir.exists()) {
      await for (final entity in audioDir.list()) {
        if (entity is File) {
          final bytes = await entity.readAsBytes();
          final relPath =
              '${AudioStorageService.audioFolderName}/${p.basename(entity.path)}';
          archive.addFile(ArchiveFile(relPath, bytes.length, bytes));
        }
      }
    }

    final zipData = ZipEncoder().encode(archive);
    if (zipData.isEmpty) {
      throw Exception('No se pudo comprimir la copia de seguridad.');
    }

    final tempDir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final zipPath = p.join(tempDir.path, 'rynk_backup_$stamp.zip');
    final zipFile = File(zipPath);
    await zipFile.writeAsBytes(zipData, flush: true);

    await Share.shareXFiles(
      [XFile(zipPath, mimeType: 'application/zip')],
      subject: 'Copia de seguridad de Rynk ($stamp)',
      text:
          'Guarda este archivo en tu Google Drive para proteger tu bitácora Rynk ✦',
    );

    return zipPath;
  }

  /// Importa un archivo .zip de respaldo, restaura la base de datos, fotos y audios,
  /// y reasigna rutas para el dispositivo actual.
  static Future<bool> importBackupFromZip() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    if (picked == null || picked.files.single.path == null) {
      return false;
    }

    final zipFile = File(picked.files.single.path!);
    final bytes = await zipFile.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    ArchiveFile? dbEntry;
    for (final file in archive) {
      if (file.isFile && p.basename(file.name) == RynkDatabase.dbFileName) {
        dbEntry = file;
        break;
      }
    }

    if (dbEntry == null) {
      throw Exception(
        'El archivo ZIP seleccionado no es una copia de seguridad válida de Rynk.',
      );
    }

    await RynkDatabase.instance.close();

    final dbPath = await RynkDatabase.instance.getDatabasePath();
    final photosDir = await ImageStorageService.getPhotosDirectory();
    final audioDir = await AudioStorageService.getAudioDirectory();

    // Restaurar base de datos
    final restoredDb = File(dbPath);
    await restoredDb.writeAsBytes(
      dbEntry.content as List<int>,
      flush: true,
    );

    // Restaurar fotografías y audios ambientales
    for (final file in archive) {
      if (!file.isFile) continue;
      if (file.name.startsWith('${ImageStorageService.photosFolderName}/')) {
        final fileName = p.basename(file.name);
        if (fileName.isEmpty) continue;
        final outFile = File(p.join(photosDir.path, fileName));
        await outFile.writeAsBytes(file.content as List<int>, flush: true);
      } else if (file.name
          .startsWith('${AudioStorageService.audioFolderName}/')) {
        final fileName = p.basename(file.name);
        if (fileName.isEmpty) continue;
        final outFile = File(p.join(audioDir.path, fileName));
        await outFile.writeAsBytes(file.content as List<int>, flush: true);
      }
    }

    // Reabrir DB y actualizar rutas de fotos y audios al directorio actual
    await RynkDatabase.instance.remapPhotoPaths(
      photosDir.path,
      newAudioDir: audioDir.path,
    );
    return true;
  }
}
