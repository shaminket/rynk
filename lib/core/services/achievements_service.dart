import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/moment_model.dart';

enum SecretAchievementId {
  alLimite,
  buhoEspacial,
  nomada,
  inseparables,
  duoPerfecto,
}

class SecretAchievement {
  const SecretAchievement({
    required this.id,
    required this.title,
    required this.description,
    required this.astronautQuote,
    required this.unlocked,
    this.detailTag,
  });

  final SecretAchievementId id;
  final String title;
  final String description;
  final String astronautQuote;
  final bool unlocked;
  final String? detailTag;
}

class DuoOfTheYearData {
  const DuoOfTheYearData({
    required this.personName,
    required this.year,
    required this.count,
    required this.moments,
  });

  final String personName;
  final int year;
  final int count;
  final List<Moment> moments;
}

class AchievementsSnapshot {
  const AchievementsSnapshot({
    required this.achievements,
    required this.newlyUnlocked,
    required this.thresholdInseparables,
    required this.thresholdDuoPerfecto,
    this.duoOfTheYear,
  });

  final List<SecretAchievement> achievements;
  final List<SecretAchievement> newlyUnlocked;
  final int thresholdInseparables;
  final int thresholdDuoPerfecto;
  final DuoOfTheYearData? duoOfTheYear;

  List<SecretAchievement> get unlockedList =>
      achievements.where((a) => a.unlocked).toList();

  int get totalCount => achievements.length;
  int get unlockedCount => unlockedList.length;
  bool get hasDuoPerfecto => duoOfTheYear != null;
}

/// Motor de Logros Secretos Compartibles con umbrales aleatorios únicos por instalación:
/// - `threshold_inseparables`: aleatorio persistido entre 8 y 12.
/// - `threshold_duo_perfecto`: aleatorio persistido entre 90 y 110.
class AchievementsService {
  AchievementsService._();

  static const String _inseparablesThresholdKey = 'threshold_inseparables';
  static const String _duoPerfectoThresholdKey = 'threshold_duo_perfecto';
  static const String _unlockedIdsKey = 'rynk_unlocked_secret_achievements';

  /// Garantiza que ambos umbrales secretos existan y sean permanentes para esta instalación.
  static Future<({int inseparables, int duoPerfecto})> ensureThresholds() async {
    final prefs = await SharedPreferences.getInstance();
    int? insep = prefs.getInt(_inseparablesThresholdKey);
    int? duo = prefs.getInt(_duoPerfectoThresholdKey);

    final rng = Random.secure();
    if (insep == null) {
      insep = 8 + rng.nextInt(5); // 8..12 inclusive
      await prefs.setInt(_inseparablesThresholdKey, insep);
    }
    if (duo == null) {
      duo = 90 + rng.nextInt(21); // 90..110 inclusive
      await prefs.setInt(_duoPerfectoThresholdKey, duo);
    }
    return (inseparables: insep, duoPerfecto: duo);
  }

  static Future<AchievementsSnapshot> evaluate({
    required List<Moment> moments,
    required DateTime now,
  }) async {
    final thresholds = await ensureThresholds();
    final prefs = await SharedPreferences.getInstance();
    final previouslyUnlocked =
        (prefs.getStringList(_unlockedIdsKey) ?? []).toSet();

    // 1. Al límite: primer momento verificado de algún día registrado entre 23:50 y 23:59 (hora NTP)
    final earliestByDay = <String, Moment>{};
    for (final m in moments) {
      if (m.isPending) continue;
      final existing = earliestByDay[m.dateKey];
      if (existing == null || m.createdAt.isBefore(existing.createdAt)) {
        earliestByDay[m.dateKey] = m;
      }
    }
    final unlockedAlLimite = earliestByDay.values.any((m) {
      final t = m.ntpVerifiedAt ?? m.createdAt;
      return t.hour == 23 && t.minute >= 50;
    });

    // 2. Búho Espacial: momento registrado entre 1:00 AM y 4:00 AM
    final unlockedBuho = moments.any(
      (m) => m.createdAt.hour >= 1 && m.createdAt.hour < 4,
    );

    // 3. Nómada: 15 ubicaciones distintas
    final uniqueLocations = moments
        .map((m) => m.locationName.trim().toLowerCase())
        .where((loc) => loc.isNotEmpty)
        .toSet();
    final unlockedNomada = uniqueLocations.length >= 15;

    // 4. Inseparables (Nivel 1): misma persona >= threshold_inseparables veces en total
    final personTotalCounts = <String, int>{};
    final personDisplayNames = <String, String>{};
    for (final m in moments) {
      for (final c in m.companions) {
        final norm = c.name.trim().toLowerCase();
        if (norm.isEmpty) continue;
        personTotalCounts[norm] = (personTotalCounts[norm] ?? 0) + 1;
        personDisplayNames.putIfAbsent(norm, () => c.name.trim());
      }
    }
    String? topInseparableName;
    int topInseparableCount = 0;
    for (final entry in personTotalCounts.entries) {
      if (entry.value >= thresholds.inseparables &&
          entry.value > topInseparableCount) {
        topInseparableCount = entry.value;
        topInseparableName = personDisplayNames[entry.key];
      }
    }
    final unlockedInseparables = topInseparableName != null;

    // 5. Dúo Perfecto (Nivel 2): misma persona >= threshold_duo_perfecto en el mismo año
    final yearPersonMoments = <int, Map<String, List<Moment>>>{};
    for (final m in moments) {
      final y = m.createdAt.year;
      final map = yearPersonMoments.putIfAbsent(y, () => {});
      for (final c in m.companions) {
        final norm = c.name.trim().toLowerCase();
        if (norm.isEmpty) continue;
        map.putIfAbsent(norm, () => []).add(m);
        personDisplayNames.putIfAbsent(norm, () => c.name.trim());
      }
    }

    DuoOfTheYearData? duoOfTheYear;
    // Priorizar el año actual; si no, buscar en años previos
    final candidateYears = [
      now.year,
      ...yearPersonMoments.keys.where((y) => y != now.year).toList()
        ..sort((a, b) => b.compareTo(a)),
    ];
    for (final y in candidateYears) {
      final peopleMap = yearPersonMoments[y];
      if (peopleMap == null) continue;
      for (final entry in peopleMap.entries) {
        if (entry.value.length >= thresholds.duoPerfecto) {
          if (duoOfTheYear == null ||
              (y == now.year && duoOfTheYear.year != now.year) ||
              entry.value.length > duoOfTheYear.count) {
            duoOfTheYear = DuoOfTheYearData(
              personName: personDisplayNames[entry.key] ?? entry.key,
              year: y,
              count: entry.value.length,
              moments: entry.value,
            );
          }
        }
      }
    }
    final unlockedDuo = duoOfTheYear != null;

    final all = <SecretAchievement>[
      SecretAchievement(
        id: SecretAchievementId.alLimite,
        title: 'Al límite',
        description:
            'Salvaste tu racha faltando menos de 10 minutos para medianoche (hora NTP).',
        astronautQuote:
            '¡Por los pelos! Cerraste la escotilla justo antes de la medianoche ✦',
        unlocked: unlockedAlLimite ||
            previouslyUnlocked.contains(SecretAchievementId.alLimite.name),
        detailTag: '23:50 – 23:59 NTP',
      ),
      SecretAchievement(
        id: SecretAchievementId.buhoEspacial,
        title: 'Búho Espacial',
        description:
            'Registraste un recuerdo de madrugada entre la 1:00 AM y las 4:00 AM.',
        astronautQuote:
            '¿Despierto a esta hora? Oficialmente eres un Búho Espacial ✦',
        unlocked: unlockedBuho ||
            previouslyUnlocked.contains(SecretAchievementId.buhoEspacial.name),
        detailTag: '01:00 – 04:00 AM',
      ),
      SecretAchievement(
        id: SecretAchievementId.nomada,
        title: 'Nómada',
        description:
            'Exploraste y sellaste recuerdos en 15 ubicaciones distintas.',
        astronautQuote:
            '15 coordenadas diferentes en tu mapa estelar. ¡Puro espíritu Nómada! ✦',
        unlocked: unlockedNomada ||
            previouslyUnlocked.contains(SecretAchievementId.nomada.name),
        detailTag: '${uniqueLocations.length} lugares',
      ),
      SecretAchievement(
        id: SecretAchievementId.inseparables,
        title: 'Inseparables',
        description: topInseparableName != null
            ? 'Etiquetaste a $topInseparableName $topInseparableCount veces en tu bitácora.'
            : 'Alcanzaste el umbral secreto de momentos compartidos con la misma persona.',
        astronautQuote:
            '¡Logro secreto Inseparables! Ya prácticamente comparten nave espacial ✦',
        unlocked: unlockedInseparables ||
            previouslyUnlocked.contains(SecretAchievementId.inseparables.name),
        detailTag: topInseparableName ?? 'Nivel 1',
      ),
      SecretAchievement(
        id: SecretAchievementId.duoPerfecto,
        title: 'Dúo Perfecto',
        description: duoOfTheYear != null
            ? 'Compartiste ${duoOfTheYear.count} recuerdos con ${duoOfTheYear.personName} en ${duoOfTheYear.year}. Desbloqueaste la tarjeta "Dúo del Año" en Rynkear y un anillo brillante en tu universo.'
            : 'Alcanzaste el nivel legendario de recuerdos anuales junto a la misma persona.',
        astronautQuote:
            '¡Dúo Perfecto desbloqueado! Encendí un anillo estelar especial en tu galaxia ✦',
        unlocked: unlockedDuo ||
            previouslyUnlocked.contains(SecretAchievementId.duoPerfecto.name),
        detailTag: duoOfTheYear?.personName ?? 'Nivel 2',
      ),
    ];

    final newlyUnlocked = <SecretAchievement>[];
    final updatedUnlockedSet = <String>{...previouslyUnlocked};
    for (final a in all) {
      if (a.unlocked && !previouslyUnlocked.contains(a.id.name)) {
        newlyUnlocked.add(a);
        updatedUnlockedSet.add(a.id.name);
      }
    }

    if (newlyUnlocked.isNotEmpty) {
      await prefs.setStringList(_unlockedIdsKey, updatedUnlockedSet.toList());
    }

    return AchievementsSnapshot(
      achievements: all,
      newlyUnlocked: newlyUnlocked,
      thresholdInseparables: thresholds.inseparables,
      thresholdDuoPerfecto: thresholds.duoPerfecto,
      duoOfTheYear: duoOfTheYear,
    );
  }
}
