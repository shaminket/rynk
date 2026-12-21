import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Niveles proporcionales del Regalo Navideño (25 de diciembre) según racha activa.
enum ChristmasGiftTier {
  none,
  chispa, // Nivel 1: 1 a 29 días
  orbita, // Nivel 2: 30 a 89 días
  nebulosa, // Nivel 3: 90 a 179 días
  galaxia, // Nivel 4: 180 a 358 días
  supernova, // Nivel 5: 359+ días (año completo desde 1 de enero)
}

/// Estado del regalo navideño del año en curso.
enum ChristmasGiftStatus {
  /// Antes del 25 de diciembre (acumulando racha) o sin racha activa el 25 dic.
  inProgress,

  /// Del 25 al 31 de diciembre con racha intacta: "Desbloqueado (En custodia)".
  inCustody,

  /// Superó del 25 al 31 de diciembre sin fallar: guardado para siempre al llegar el 1 de enero.
  permanent,

  /// Falló al menos un día entre el 26 y el 31 de diciembre: revocado y racha en 0.
  revoked,
}

/// Geometría única de sello por año (nunca se repite dos años seguidos).
enum AnnualSealShape {
  polarStar,
  eclipseRing,
  cometCrest,
  prismDiamond,
  quasarHalo,
  auroraCrown,
}

class AnnualGiftEdition {
  const AnnualGiftEdition({
    required this.year,
    required this.editionName,
    required this.sealTitle,
    required this.tagline,
    required this.shape,
    required this.primaryGlow,
    required this.secondaryGlow,
  });

  final int year;
  final String editionName;
  final String sealTitle;
  final String tagline;
  final AnnualSealShape shape;
  final Color primaryGlow;
  final Color secondaryGlow;
}

class PermanentAnnualGift {
  const PermanentAnnualGift({
    required this.year,
    required this.edition,
    required this.tier,
    required this.streakDaysAtChristmas,
  });

  final int year;
  final AnnualGiftEdition edition;
  final ChristmasGiftTier tier;
  final int streakDaysAtChristmas;
}

class ChristmasGiftProgress {
  const ChristmasGiftProgress({
    required this.year,
    required this.edition,
    required this.currentTier,
    required this.nextTier,
    required this.streakDays,
    required this.daysToNextTier,
    required this.tierProgress,
    required this.status,
    required this.permanentHistory,
  });

  final int year;
  final AnnualGiftEdition edition;
  final ChristmasGiftTier currentTier;
  final ChristmasGiftTier? nextTier;
  final int streakDays;
  final int daysToNextTier;
  final double tierProgress;
  final ChristmasGiftStatus status;
  final List<PermanentAnnualGift> permanentHistory;

  bool get isInCustody => status == ChristmasGiftStatus.inCustody;
  bool get isRevoked => status == ChristmasGiftStatus.revoked;
  bool get isPermanent => status == ChristmasGiftStatus.permanent;
  bool get showVisualEffectOnConstellation =>
      (isInCustody || isPermanent) && currentTier != ChristmasGiftTier.none;

  String get statusLabel {
    switch (status) {
      case ChristmasGiftStatus.inProgress:
        return currentTier == ChristmasGiftTier.none
            ? 'Sin racha activa'
            : 'Asegurado hasta hoy';
      case ChristmasGiftStatus.inCustody:
        return 'Desbloqueado (En custodia)';
      case ChristmasGiftStatus.permanent:
        return 'Permanente';
      case ChristmasGiftStatus.revoked:
        return 'Perdido en Semana de Supervivencia';
    }
  }
}

class ChristmasGiftService {
  ChristmasGiftService._();

  static const Map<int, AnnualGiftEdition> _curatedEditions = {
    2026: AnnualGiftEdition(
      year: 2026,
      editionName: 'Edición Preludio',
      sealTitle: 'Estrella Cero',
      tagline: 'El sello fundador antes del gran arranque de 2027.',
      shape: AnnualSealShape.auroraCrown,
      primaryGlow: Color(0xFF9B5CFF),
      secondaryGlow: Color(0xFF3B4CCA),
    ),
    2027: AnnualGiftEdition(
      year: 2027,
      editionName: 'Edición Génesis',
      sealTitle: 'Estrella Polar',
      tagline: 'El primer año completo de Rynk. Solo para quienes no parpadean.',
      shape: AnnualSealShape.polarStar,
      primaryGlow: Color(0xFFA86BFF),
      secondaryGlow: Color(0xFF4F46E5),
    ),
    2028: AnnualGiftEdition(
      year: 2028,
      editionName: 'Edición Eclipse',
      sealTitle: 'Corona Umbral',
      tagline: 'Un año bisiesto de sombras moradas y constancia absoluta.',
      shape: AnnualSealShape.eclipseRing,
      primaryGlow: Color(0xFF8B4CF6),
      secondaryGlow: Color(0xFF25326B),
    ),
    2029: AnnualGiftEdition(
      year: 2029,
      editionName: 'Edición Cometa',
      sealTitle: 'Estela Violeta',
      tagline: 'Rápida, brillante e imposible de fingir con relojes alterados.',
      shape: AnnualSealShape.cometCrest,
      primaryGlow: Color(0xFF9F6BFF),
      secondaryGlow: Color(0xFF3730A3),
    ),
    2030: AnnualGiftEdition(
      year: 2030,
      editionName: 'Edición Solsticio',
      sealTitle: 'Prisma Astral',
      tagline: 'Nueva década, misma obsesión por no romper tu racha.',
      shape: AnnualSealShape.prismDiamond,
      primaryGlow: Color(0xFF7C3AED),
      secondaryGlow: Color(0xFF1E3A8A),
    ),
    2031: AnnualGiftEdition(
      year: 2031,
      editionName: 'Edición Quásar',
      sealTitle: 'Núcleo Profundo',
      tagline: 'Energía estelar condensada en 365 días de disciplina real.',
      shape: AnnualSealShape.quasarHalo,
      primaryGlow: Color(0xFFB388FF),
      secondaryGlow: Color(0xFF312E81),
    ),
  };

  static const List<String> _proceduralNames = [
    'Edición Orión',
    'Edición Cenit',
    'Edición Vórtice',
    'Edición Pulsar',
    'Edición Ápex',
    'Edición Nébula',
  ];

  static const List<String> _proceduralSeals = [
    'Corona Sideral',
    'Sello del Vacío',
    'Brújula Astral',
    'Anillo de Obsidiana',
    'Lanza Estelar',
    'Cúspide Violeta',
  ];

  static const List<Color> _proceduralPrimaries = [
    Color(0xFF8B5CF6),
    Color(0xFF9B5CFF),
    Color(0xFF7C3AED),
    Color(0xFFA855F7),
    Color(0xFF6D28D9),
    Color(0xFF9333EA),
  ];

  static const List<Color> _proceduralSecondaries = [
    Color(0xFF1E3A8A),
    Color(0xFF312E81),
    Color(0xFF1D2B64),
    Color(0xFF3730A3),
    Color(0xFF172554),
    Color(0xFF4338CA),
  ];

  /// Devuelve una edición única por año, garantizando que nunca se repita
  /// el mismo sello dos años seguidos.
  static AnnualGiftEdition editionForYear(int year) {
    final curated = _curatedEditions[year];
    if (curated != null) return curated;

    final idx = (year.abs() + 1) % AnnualSealShape.values.length;
    final nameIdx = (year.abs() + 2) % _proceduralNames.length;
    final sealIdx = (year.abs() + 4) % _proceduralSeals.length;

    return AnnualGiftEdition(
      year: year,
      editionName: _proceduralNames[nameIdx],
      sealTitle: _proceduralSeals[sealIdx],
      tagline:
          'Sello exclusivo de $year. Solo queda permanente si sobrevives del 25 al 31 de diciembre.',
      shape: AnnualSealShape.values[idx],
      primaryGlow: _proceduralPrimaries[idx],
      secondaryGlow: _proceduralSecondaries[idx],
    );
  }

  /// Calcula el nivel de regalo correspondiente a `streakDays`.
  static ChristmasGiftTier tierForStreakDays(int streakDays) {
    if (streakDays <= 0) return ChristmasGiftTier.none;
    if (streakDays <= 29) return ChristmasGiftTier.chispa;
    if (streakDays <= 89) return ChristmasGiftTier.orbita;
    if (streakDays <= 179) return ChristmasGiftTier.nebulosa;
    if (streakDays <= 358) return ChristmasGiftTier.galaxia;
    return ChristmasGiftTier.supernova;
  }

  static String tierName(ChristmasGiftTier tier) {
    switch (tier) {
      case ChristmasGiftTier.none:
        return 'Sin nivel todavía';
      case ChristmasGiftTier.chispa:
        return 'Nivel 1 — Chispa';
      case ChristmasGiftTier.orbita:
        return 'Nivel 2 — Órbita';
      case ChristmasGiftTier.nebulosa:
        return 'Nivel 3 — Nebulosa';
      case ChristmasGiftTier.galaxia:
        return 'Nivel 4 — Galaxia';
      case ChristmasGiftTier.supernova:
        return 'Nivel 5 — Supernova';
    }
  }

  static String tierRewardDescription(ChristmasGiftTier tier) {
    switch (tier) {
      case ChristmasGiftTier.none:
        return 'Registra al menos 1 día activo para asegurar el Nivel 1 — Chispa.';
      case ChristmasGiftTier.chispa:
        return 'Destello navideño básico en la constelación.';
      case ChristmasGiftTier.orbita:
        return 'Anillo estelar morado + insignia de bronce cósmico.';
      case ChristmasGiftTier.nebulosa:
        return 'Halo de nebulosa navideña + insignia de plata estelar.';
      case ChristmasGiftTier.galaxia:
        return 'Corona estelar brillante + insignia de oro galáctico.';
      case ChristmasGiftTier.supernova:
        return 'Pieza legendaria completa en la constelación + insignia máxima del año.';
    }
  }

  static ChristmasGiftTier? nextTierFor(ChristmasGiftTier current) {
    switch (current) {
      case ChristmasGiftTier.none:
        return ChristmasGiftTier.chispa;
      case ChristmasGiftTier.chispa:
        return ChristmasGiftTier.orbita;
      case ChristmasGiftTier.orbita:
        return ChristmasGiftTier.nebulosa;
      case ChristmasGiftTier.nebulosa:
        return ChristmasGiftTier.galaxia;
      case ChristmasGiftTier.galaxia:
        return ChristmasGiftTier.supernova;
      case ChristmasGiftTier.supernova:
        return null;
    }
  }

  static int minDaysForTier(ChristmasGiftTier tier) {
    switch (tier) {
      case ChristmasGiftTier.none:
        return 0;
      case ChristmasGiftTier.chispa:
        return 1;
      case ChristmasGiftTier.orbita:
        return 30;
      case ChristmasGiftTier.nebulosa:
        return 90;
      case ChristmasGiftTier.galaxia:
        return 180;
      case ChristmasGiftTier.supernova:
        return 359;
    }
  }

  static String teaserPrefKey(int year) => 'teaser_shown_$year';

  static Future<bool> hasSeenTeaserForYear(int year) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(teaserPrefKey(year)) ?? false;
  }

  static Future<void> markTeaserShownForYear(int year) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(teaserPrefKey(year), true);
  }
}
