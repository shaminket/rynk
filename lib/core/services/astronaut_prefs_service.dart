import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'streak_service.dart';

/// Estados emocionales y de temporada del Astronauta principal de Rynk.
enum AstronautMood {
  normal('normal', 'assets/astronaut/normal.png'),
  juzgando('juzgando', 'assets/astronaut/juzgando.png'),
  panico('panico', 'assets/astronaut/panico.png'),
  dormido('dormido', 'assets/astronaut/dormido.png'),
  celebrando('celebrando', 'assets/astronaut/celebrando.png'),
  navidad('navidad', 'assets/astronaut/navidad.png');

  const AstronautMood(this.key, this.assetPath);

  final String key;
  final String assetPath;

  static const String fallbackAsset = 'assets/astronaut/normal.png';

  /// Determina automáticamente la pose del astronauta según la racha y fecha actual.
  static AstronautMood fromStatus({
    required StreakSummary streak,
    required DateTime now,
    required bool isAnniversaryMode,
  }) {
    // Del 25 al 31 de diciembre (Regalo Navideño y Semana de Supervivencia)
    if (now.month == 12 && now.day >= 25) {
      if (now.day >= 26 && streak.christmasGift.isInCustody && !streak.todayLogged) {
        return AstronautMood.panico;
      }
      return AstronautMood.navidad;
    }

    if (isAnniversaryMode || streak.todayLogged) {
      return AstronautMood.celebrando;
    }

    // Sin racha activa todavía o madrugada tardía -> dormido/flotando
    if (streak.currentStreak == 0) {
      return now.hour >= 18 ? AstronautMood.juzgando : AstronautMood.dormido;
    }

    // Racha activa en peligro por la noche sin registrar hoy -> pánico
    if (now.hour >= 21 && !streak.todayLogged) {
      return AstronautMood.panico;
    }

    // Día pendiente normal -> brazos cruzados juzgando estilo Duolingo
    if (!streak.todayLogged) {
      return AstronautMood.juzgando;
    }

    return AstronautMood.normal;
  }
}

enum VisorContentType {
  empty,
  photo,
  emoji,
}

class AstronautVisorConfig {
  const AstronautVisorConfig({
    this.type = VisorContentType.empty,
    this.photoPath,
    this.emoji,
    this.offsetX = 0.0,
    this.offsetY = 0.0,
    this.scale = 1.0,
    this.onboardingPrompted = false,
  });

  final VisorContentType type;
  final String? photoPath;
  final String? emoji;
  final double offsetX;
  final double offsetY;
  final double scale;
  final bool onboardingPrompted;

  bool get isEmpty =>
      type == VisorContentType.empty ||
      (type == VisorContentType.photo &&
          (photoPath == null || !File(photoPath!).existsSync())) ||
      (type == VisorContentType.emoji && (emoji == null || emoji!.isEmpty));

  AstronautVisorConfig copyWith({
    VisorContentType? type,
    String? photoPath,
    String? emoji,
    double? offsetX,
    double? offsetY,
    double? scale,
    bool? onboardingPrompted,
  }) {
    return AstronautVisorConfig(
      type: type ?? this.type,
      photoPath: photoPath ?? this.photoPath,
      emoji: emoji ?? this.emoji,
      offsetX: offsetX ?? this.offsetX,
      offsetY: offsetY ?? this.offsetY,
      scale: scale ?? this.scale,
      onboardingPrompted: onboardingPrompted ?? this.onboardingPrompted,
    );
  }
}

/// Persiste la personalización del visor del astronauta (foto o emoji).
class AstronautPrefsService {
  AstronautPrefsService._();

  static const _kType = 'rynk_visor_type';
  static const _kPhoto = 'rynk_visor_photo';
  static const _kEmoji = 'rynk_visor_emoji';
  static const _kOffsetX = 'rynk_visor_offset_x';
  static const _kOffsetY = 'rynk_visor_offset_y';
  static const _kScale = 'rynk_visor_scale';
  static const _kPrompted = 'rynk_visor_onboarding_prompted';

  static Future<AstronautVisorConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    final typeStr = prefs.getString(_kType) ?? 'empty';
    final type = switch (typeStr) {
      'photo' => VisorContentType.photo,
      'emoji' => VisorContentType.emoji,
      _ => VisorContentType.empty,
    };
    return AstronautVisorConfig(
      type: type,
      photoPath: prefs.getString(_kPhoto),
      emoji: prefs.getString(_kEmoji),
      offsetX: prefs.getDouble(_kOffsetX) ?? 0.0,
      offsetY: prefs.getDouble(_kOffsetY) ?? 0.0,
      scale: prefs.getDouble(_kScale) ?? 1.0,
      onboardingPrompted: prefs.getBool(_kPrompted) ?? false,
    );
  }

  static Future<AstronautVisorConfig> saveEmoji(String emoji) async {
    final clean = emoji.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kType, 'emoji');
    await prefs.setString(_kEmoji, clean);
    await prefs.setBool(_kPrompted, true);
    return AstronautVisorConfig(
      type: VisorContentType.emoji,
      emoji: clean,
      onboardingPrompted: true,
    );
  }

  static Future<AstronautVisorConfig> savePhoto({
    required String sourcePath,
    required double offsetX,
    required double offsetY,
    required double scale,
  }) async {
    final docsDir = await getApplicationDocumentsDirectory();
    final visorDir = Directory(p.join(docsDir.path, 'rynk_visor'));
    if (!await visorDir.exists()) {
      await visorDir.create(recursive: true);
    }
    final destPath = p.join(
      visorDir.path,
      'visor_${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await File(sourcePath).copy(destPath);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kType, 'photo');
    await prefs.setString(_kPhoto, destPath);
    await prefs.setDouble(_kOffsetX, offsetX);
    await prefs.setDouble(_kOffsetY, offsetY);
    await prefs.setDouble(_kScale, scale);
    await prefs.setBool(_kPrompted, true);

    return AstronautVisorConfig(
      type: VisorContentType.photo,
      photoPath: destPath,
      offsetX: offsetX,
      offsetY: offsetY,
      scale: scale,
      onboardingPrompted: true,
    );
  }

  static Future<void> markOnboardingPrompted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPrompted, true);
  }
}
