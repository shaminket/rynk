import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/moment_model.dart';
import '../models/time_capsule_model.dart';

/// Base de datos local inmutable de Rynk (sqflite).
/// Regla de inmutabilidad: NO existe método para eliminar momentos guardados.
class RynkDatabase {
  RynkDatabase._();

  static final RynkDatabase instance = RynkDatabase._();
  static const String dbFileName = 'rynk.db';

  Database? _db;

  Future<String> getDatabasePath() async {
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, dbFileName);
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    final dbPath = await getDatabasePath();
    _db = await openDatabase(
      dbPath,
      version: 4,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE moments (
            id TEXT PRIMARY KEY,
            photo_path TEXT NOT NULL,
            extra_photos_json TEXT NOT NULL DEFAULT '[]',
            is_solo INTEGER NOT NULL DEFAULT 0,
            crop_offset_x REAL NOT NULL DEFAULT 0.0,
            crop_offset_y REAL NOT NULL DEFAULT 0.0,
            crop_scale REAL NOT NULL DEFAULT 1.0,
            is_live_moment INTEGER NOT NULL DEFAULT 0,
            filter_id TEXT NOT NULL DEFAULT 'natural',
            companions_json TEXT NOT NULL DEFAULT '[]',
            location_name TEXT NOT NULL,
            latitude REAL,
            longitude REAL,
            story TEXT NOT NULL,
            created_at TEXT NOT NULL,
            date_key TEXT NOT NULL,
            verification_status TEXT NOT NULL DEFAULT 'verified',
            special_date_id TEXT,
            ntp_verified_at TEXT,
            audio_path TEXT,
            is_sealed INTEGER NOT NULL DEFAULT 0,
            unlock_at TEXT,
            mood_weather TEXT
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_moments_date_key ON moments(date_key)',
        );
        await db.execute(
          'CREATE INDEX idx_moments_created_at ON moments(created_at DESC)',
        );
        await _createTimeCapsulesTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE moments ADD COLUMN extra_photos_json TEXT NOT NULL DEFAULT '[]'",
          );
          await db.execute(
            'ALTER TABLE moments ADD COLUMN is_solo INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE moments ADD COLUMN audio_path TEXT',
          );
          await _createTimeCapsulesTable(db);
        }
        if (oldVersion < 4) {
          await db.execute(
            'ALTER TABLE moments ADD COLUMN is_sealed INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute(
            'ALTER TABLE moments ADD COLUMN unlock_at TEXT',
          );
          await db.execute(
            'ALTER TABLE moments ADD COLUMN mood_weather TEXT',
          );
        }
      },
    );
    return _db!;
  }

  static Future<void> _createTimeCapsulesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS time_capsules (
        year INTEGER PRIMARY KEY,
        initial_letter TEXT NOT NULL,
        year_end_summary TEXT,
        sealed_at TEXT NOT NULL,
        opened_at TEXT
      )
    ''');
  }

  /// Inserta un nuevo momento en la bitácora (inmutable tras guardarse).
  Future<void> insertMoment(Moment moment) async {
    final db = await database;
    await db.insert(
      'moments',
      moment.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<List<Moment>> getAllMoments() async {
    final db = await database;
    final rows = await db.query(
      'moments',
      orderBy: 'created_at DESC',
    );
    return rows.map(Moment.fromMap).toList();
  }

  Future<List<Moment>> getMomentsByYear(int year) async {
    final db = await database;
    final prefix = '$year-';
    final rows = await db.query(
      'moments',
      where: 'date_key LIKE ?',
      whereArgs: ['$prefix%'],
      orderBy: 'created_at ASC',
    );
    return rows.map(Moment.fromMap).toList();
  }

  Future<List<Moment>> getPendingMoments() async {
    final db = await database;
    final rows = await db.query(
      'moments',
      where: 'verification_status = ?',
      whereArgs: ['pending_verification'],
      orderBy: 'created_at ASC',
    );
    return rows.map(Moment.fromMap).toList();
  }

  /// Marca un momento offline como verificado al recuperar conexión NTP.
  Future<void> markMomentVerified(String id, DateTime ntpVerifiedAt) async {
    final db = await database;
    await db.update(
      'moments',
      {
        'verification_status': 'verified',
        'ntp_verified_at': ntpVerifiedAt.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Rompe el sello de Revelado Espacial de un momento y lo revela permanentemente.
  Future<void> unsealMoment(String id) async {
    final db = await database;
    await db.update(
      'moments',
      {'is_sealed': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // ===================== CÁPSULA DEL TIEMPO ANUAL =====================

  Future<void> insertTimeCapsule(TimeCapsule capsule) async {
    final db = await database;
    await db.insert(
      'time_capsules',
      capsule.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<TimeCapsule?> getTimeCapsuleByYear(int year) async {
    final db = await database;
    final rows = await db.query(
      'time_capsules',
      where: 'year = ?',
      whereArgs: [year],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return TimeCapsule.fromMap(rows.first);
  }

  Future<List<TimeCapsule>> getAllTimeCapsules() async {
    final db = await database;
    final rows = await db.query(
      'time_capsules',
      orderBy: 'year DESC',
    );
    return rows.map(TimeCapsule.fromMap).toList();
  }

  Future<void> openTimeCapsule({
    required int year,
    required String yearEndSummary,
    required DateTime openedAt,
  }) async {
    final db = await database;
    await db.update(
      'time_capsules',
      {
        'year_end_summary': yearEndSummary,
        'opened_at': openedAt.toIso8601String(),
      },
      where: 'year = ?',
      whereArgs: [year],
    );
  }

  /// Reescribe rutas tras importar un respaldo en otro teléfono (incluyendo fotos extra y audios).
  Future<void> remapPhotoPaths(
    String newPhotosDir, {
    String? newAudioDir,
  }) async {
    final db = await database;
    final rows = await db.query(
      'moments',
      columns: ['id', 'photo_path', 'extra_photos_json', 'audio_path'],
    );
    final batch = db.batch();
    for (final row in rows) {
      final oldPath = row['photo_path'] as String;
      final updatedPath = p.join(newPhotosDir, p.basename(oldPath));

      final rawExtras = row['extra_photos_json'] as String? ?? '[]';
      final decodedExtras = (jsonDecode(rawExtras) as List<dynamic>)
          .map((e) => p.join(newPhotosDir, p.basename(e.toString())))
          .toList();

      final oldAudio = row['audio_path'] as String?;
      final updatedAudio = (oldAudio != null &&
              oldAudio.isNotEmpty &&
              newAudioDir != null)
          ? p.join(newAudioDir, p.basename(oldAudio))
          : oldAudio;

      batch.update(
        'moments',
        {
          'photo_path': updatedPath,
          'extra_photos_json': jsonEncode(decodedExtras),
          'audio_path': updatedAudio,
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    await batch.commit(noResult: true);
  }

  /// Cierra la conexión para permitir sobrescribir el archivo durante importación de respaldo.
  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }
}
