import 'package:shared_preferences/shared_preferences.dart';

enum WelcomeExperienceType {
  none,
  firstTimeOnboarding,
  updateHighlights,
}

class WelcomeExperienceState {
  const WelcomeExperienceState({
    required this.type,
    required this.currentVersion,
    this.previousVersion,
    this.highlights = const [],
  });

  final WelcomeExperienceType type;
  final String currentVersion;
  final String? previousVersion;
  final List<String> highlights;
}

/// Controla el Onboarding inicial (primera vez) y la Bienvenida Inteligente
/// de actualizaciones (2da, 3ra bienvenida, etc.) usando `last_seen_app_version`.
class OnboardingService {
  OnboardingService._();

  static const String lastSeenVersionKey = 'last_seen_app_version';
  static const String currentAppVersion = '1.1.0';

  /// Registro estructurado de novedades por versión para usuarios recurrentes.
  static const Map<String, List<String>> releaseNotes = {
    '1.1.0': [
      '¡Bienvenido de vuelta! Rynk estrenó actualización espacial y ahora te traigo cosas nuevas sin repetirte lo que ya sabes ✦',
      'Cápsula del Tiempo Anual: escríbeme tu carta al futuro al iniciar el año, séllala y la abriremos exactamente el próximo 1 de enero para comparar cómo te fue.',
      'Audio ambiental opcional: al narrar tu historia puedes grabar hasta 10 segundos del sonido real del momento y revivirlo en tu Galería o Flashbacks.',
      'Cámara mejorada: ya puedes disparar fotos usando los botones físicos de volumen (+ o -) y sin deformación en horizontal.',
    ],
    '1.0.0': [
      'Bienvenido a Rynk by ShaMynKet: tu bitácora visual privada con navegación en cruz, cámara de 12 filtros y planetas-corazón.',
    ],
  };

  /// Evalúa qué experiencia de bienvenida corresponde mostrar.
  /// - Si no existe `last_seen_app_version` (y no hay momentos previos): Caso A (Onboarding completo).
  /// - Si existe `last_seen_app_version` y es menor a `currentAppVersion` (o ya tenía momentos): Caso B (novedades en globo).
  /// - Si coincide con `currentAppVersion`: ninguna.
  static Future<WelcomeExperienceState> evaluate({
    required bool hasExistingMoments,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final lastSeen = prefs.getString(lastSeenVersionKey);

    if (lastSeen == null || lastSeen.trim().isEmpty) {
      if (hasExistingMoments) {
        // Usuario que ya usaba Rynk antes de existir `last_seen_app_version`:
        // omitimos el tutorial básico y le mostramos solo las novedades de la actualización.
        return WelcomeExperienceState(
          type: WelcomeExperienceType.updateHighlights,
          currentVersion: currentAppVersion,
          previousVersion: '1.0.0',
          highlights: releaseNotes[currentAppVersion] ?? const [],
        );
      }
      return const WelcomeExperienceState(
        type: WelcomeExperienceType.firstTimeOnboarding,
        currentVersion: currentAppVersion,
      );
    }

    if (isVersionOlder(lastSeen, currentAppVersion)) {
      return WelcomeExperienceState(
        type: WelcomeExperienceType.updateHighlights,
        currentVersion: currentAppVersion,
        previousVersion: lastSeen,
        highlights: releaseNotes[currentAppVersion] ?? const [],
      );
    }

    return WelcomeExperienceState(
      type: WelcomeExperienceType.none,
      currentVersion: currentAppVersion,
      previousVersion: lastSeen,
    );
  }

  static Future<void> markCurrentVersionSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(lastSeenVersionKey, currentAppVersion);
  }

  static bool isVersionOlder(String seen, String current) {
    final a = _parseSemver(seen);
    final b = _parseSemver(current);
    for (int i = 0; i < 3; i++) {
      if (a[i] < b[i]) return true;
      if (a[i] > b[i]) return false;
    }
    return false;
  }

  static List<int> _parseSemver(String raw) {
    final clean = raw.split('+').first.trim();
    final parts = clean.split('.');
    return List<int>.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
    );
  }
}
