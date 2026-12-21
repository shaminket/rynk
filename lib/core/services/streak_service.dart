import '../../data/models/moment_model.dart';
import 'christmas_gift_service.dart';

enum ConstellationTier {
  empty,
  spark, // 1–6 días
  weekly, // 7–29 días
  monthly, // 30–89 días
  quarterly, // 90–364 días
  annualCrown, // Regalo Navideño Supernova / 359+ días
}

class StreakSummary {
  const StreakSummary({
    required this.currentStreak,
    required this.longestStreak,
    required this.totalVerifiedDays,
    required this.totalPendingMoments,
    required this.todayLogged,
    required this.constellationTier,
    required this.christmasGift,
    required this.weeklyAwardsEarned,
    required this.monthlyAwardsEarned,
    required this.quarterlyAwardsEarned,
    required this.verifiedDateKeys,
    required this.isPre2027Season,
    required this.daysUntil2027,
  });

  final int currentStreak;
  final int longestStreak;
  final int totalVerifiedDays;
  final int totalPendingMoments;
  final bool todayLogged;
  final ConstellationTier constellationTier;

  /// Estado completo del Regalo Navideño proporcional (niveles 1–5 + Semana de Supervivencia).
  final ChristmasGiftProgress christmasGift;

  final int weeklyAwardsEarned;
  final int monthlyAwardsEarned;
  final int quarterlyAwardsEarned;
  final List<String> verifiedDateKeys;
  final bool isPre2027Season;
  final int daysUntil2027;

  bool get isSurvivalWeek => christmasGift.isInCustody;

  String get tierTitle {
    switch (constellationTier) {
      case ConstellationTier.empty:
        return 'Cielo en espera';
      case ConstellationTier.spark:
        return 'Chispa Orbital';
      case ConstellationTier.weekly:
        return 'Cúmulo Semanal';
      case ConstellationTier.monthly:
        return 'Brazo Estelar Mensual';
      case ConstellationTier.quarterly:
        return 'Galaxia Trimestral';
      case ConstellationTier.annualCrown:
        return 'Corona Estelar Anual';
    }
  }
}

/// Motor de rachas, constelación evolutiva y Regalo Navideño proporcional (25 dic + Semana de Supervivencia 25–31 dic).
class StreakService {
  StreakService._();

  static final DateTime officialLaunchDate = DateTime(2027, 1, 1);

  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime parseDateKey(String key) {
    final parts = key.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  /// Cuenta la racha consecutiva terminando exactamente en `anchorDate` (o `anchorDate - 1` si `allowYesterday`).
  static int _streakEndingAt(
    Set<String> verifiedKeys,
    DateTime anchorDate, {
    bool allowYesterday = false,
  }) {
    final anchorKey = formatDateKey(anchorDate);
    DateTime cursor = verifiedKeys.contains(anchorKey)
        ? anchorDate
        : (allowYesterday
            ? anchorDate.subtract(const Duration(days: 1))
            : anchorDate);
    if (!verifiedKeys.contains(formatDateKey(cursor))) return 0;

    int count = 0;
    while (verifiedKeys.contains(formatDateKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  static StreakSummary calculate(
    List<Moment> moments,
    DateTime now, {
    Set<String> shieldSavedDateKeys = const {},
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = formatDateKey(today);

    final verifiedKeysSet = <String>{};
    int pendingCount = 0;

    for (final m in moments) {
      if (m.isPending) {
        pendingCount++;
      } else {
        verifiedKeysSet.add(m.dateKey);
      }
    }

    // Los días salvados por el Tanque de Oxígeno mantienen viva la racha,
    // EXCEPTO del 25 al 31 de diciembre (Semana de Supervivencia pura).
    final streakKeysSet = <String>{...verifiedKeysSet};
    for (final savedKey in shieldSavedDateKeys) {
      final dt = parseDateKey(savedKey);
      final isChristmasWindow =
          dt.month == 12 && dt.day >= 25 && dt.day <= 31;
      if (!isChristmasWindow) {
        streakKeysSet.add(savedKey);
      }
    }

    final sortedKeys = verifiedKeysSet.toList()..sort();
    final sortedStreakKeys = streakKeysSet.toList()..sort();
    final todayLogged = verifiedKeysSet.contains(todayKey);

    // Racha más larga histórica (incluyendo días protegidos por Tanque de Oxígeno)
    int longestStreak = 0;
    int running = 0;
    DateTime? prevDate;
    for (final key in sortedStreakKeys) {
      final dt = parseDateKey(key);
      if (prevDate != null && dt.difference(prevDate).inDays == 1) {
        running++;
      } else {
        running = 1;
      }
      if (running > longestStreak) longestStreak = running;
      prevDate = dt;
    }

    // Racha actual (hoy o ayer si hoy aún no termina)
    int currentStreak = _streakEndingAt(
      streakKeysSet,
      today,
      allowYesterday: true,
    );

    // 1. Calcular regalos navideños PERMANENTES de años anteriores ya completados
    // (requiere haber sobrevivido del 25 al 31 de diciembre completos sin fallar un solo día).
    final yearsWithData = sortedKeys
        .map((k) => int.parse(k.substring(0, 4)))
        .where((y) => y < today.year)
        .toSet()
        .toList()
      ..sort();

    final permanentHistory = <PermanentAnnualGift>[];
    for (final pastYear in yearsWithData) {
      bool survivedAll = true;
      for (int d = 25; d <= 31; d++) {
        if (!verifiedKeysSet.contains(formatDateKey(DateTime(pastYear, 12, d)))) {
          survivedAll = false;
          break;
        }
      }
      if (survivedAll) {
        final dec25Streak = _streakEndingAt(
          verifiedKeysSet,
          DateTime(pastYear, 12, 25),
        );
        final earnedTier = ChristmasGiftService.tierForStreakDays(dec25Streak);
        if (earnedTier != ChristmasGiftTier.none) {
          permanentHistory.add(
            PermanentAnnualGift(
              year: pastYear,
              edition: ChristmasGiftService.editionForYear(pastYear),
              tier: earnedTier,
              streakDaysAtChristmas: dec25Streak,
            ),
          );
        }
      }
    }

    // 2. Calcular estado del Regalo Navideño del año actual (universal proporcional + Semana de Supervivencia)
    final year = today.year;
    final dec25 = DateTime(year, 12, 25);
    final edition = ChristmasGiftService.editionForYear(year);

    ChristmasGiftStatus giftStatus = ChristmasGiftStatus.inProgress;
    int effectiveStreakForGift = currentStreak;

    if (!today.isBefore(dec25)) {
      // Estamos entre el 25 y el 31 de diciembre
      final dec25Logged = verifiedKeysSet.contains(formatDateKey(dec25));
      final dec25Streak = _streakEndingAt(
        verifiedKeysSet,
        dec25,
        allowYesterday: today == dec25,
      );

      // ¿Falló algún día ya concluido entre el 25 y ayer (en ventana 26–31)?
      bool failedSurvival = false;
      if (today.day >= 26) {
        for (int d = 25; d < today.day; d++) {
          if (!verifiedKeysSet.contains(formatDateKey(DateTime(year, 12, d)))) {
            failedSurvival = true;
            break;
          }
        }
      }

      if (failedSurvival) {
        // Regla crítica: si falla un solo día del 26 al 31 dic, pierde el regalo y su racha vuelve a 0
        giftStatus = ChristmasGiftStatus.revoked;
        currentStreak = 0;
        effectiveStreakForGift = 0;
      } else if (today == dec25) {
        // El 25 de diciembre todos los usuarios con racha activa reciben el regalo "En custodia"
        if (dec25Streak > 0 || dec25Logged) {
          giftStatus = ChristmasGiftStatus.inCustody;
          effectiveStreakForGift = dec25Streak > 0 ? dec25Streak : 1;
        } else {
          giftStatus = ChristmasGiftStatus.inProgress;
          effectiveStreakForGift = 0;
        }
      } else {
        // Del 26 al 31 con todos los días previos intactos: "Desbloqueado (En custodia)"
        giftStatus = ChristmasGiftStatus.inCustody;
        effectiveStreakForGift =
            currentStreak > dec25Streak ? currentStreak : dec25Streak;
      }
    }

    final currentGiftTier =
        ChristmasGiftService.tierForStreakDays(effectiveStreakForGift);
    final nextGiftTier = ChristmasGiftService.nextTierFor(currentGiftTier);

    int daysToNextTier = 0;
    double tierProgress = 1.0;
    if (nextGiftTier != null) {
      final currentFloor = ChristmasGiftService.minDaysForTier(currentGiftTier);
      final nextTarget = ChristmasGiftService.minDaysForTier(nextGiftTier);
      daysToNextTier = (nextTarget - effectiveStreakForGift).clamp(0, nextTarget);
      final span = (nextTarget - currentFloor).clamp(1, 365);
      tierProgress =
          ((effectiveStreakForGift - currentFloor) / span).clamp(0.0, 1.0);
    }

    final christmasGift = ChristmasGiftProgress(
      year: year,
      edition: edition,
      currentTier: currentGiftTier,
      nextTier: nextGiftTier,
      streakDays: effectiveStreakForGift,
      daysToNextTier: daysToNextTier,
      tierProgress: tierProgress,
      status: giftStatus,
      permanentHistory: permanentHistory,
    );

    // Recompensas históricas conservadas (semanales / mensuales / trimestrales)
    final totalDays = verifiedKeysSet.length;
    final weeklyAwards = totalDays ~/ 7;
    final monthlyAwards = totalDays ~/ 30;
    final quarterlyAwards = totalDays ~/ 90;

    ConstellationTier tier;
    if (currentGiftTier == ChristmasGiftTier.supernova ||
        permanentHistory.any((g) => g.tier == ChristmasGiftTier.supernova)) {
      tier = ConstellationTier.annualCrown;
    } else if (currentStreak >= 90 || totalDays >= 90) {
      tier = ConstellationTier.quarterly;
    } else if (currentStreak >= 30 || totalDays >= 30) {
      tier = ConstellationTier.monthly;
    } else if (currentStreak >= 7 || totalDays >= 7) {
      tier = ConstellationTier.weekly;
    } else if (totalDays >= 1) {
      tier = ConstellationTier.spark;
    } else {
      tier = ConstellationTier.empty;
    }

    final isPre2027 = today.isBefore(officialLaunchDate);
    final daysUntil2027 =
        isPre2027 ? officialLaunchDate.difference(today).inDays : 0;

    return StreakSummary(
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      totalVerifiedDays: totalDays,
      totalPendingMoments: pendingCount,
      todayLogged: todayLogged,
      constellationTier: tier,
      christmasGift: christmasGift,
      weeklyAwardsEarned: weeklyAwards,
      monthlyAwardsEarned: monthlyAwards,
      quarterlyAwardsEarned: quarterlyAwards,
      verifiedDateKeys: sortedKeys,
      isPre2027Season: isPre2027,
      daysUntil2027: daysUntil2027,
    );
  }
}
