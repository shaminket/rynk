import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/moment_model.dart';
import 'streak_service.dart';

class OxygenTankState {
  const OxygenTankState({
    required this.tanksAvailable,
    required this.maxTanks,
    required this.progressDays,
    required this.daysPerTank,
    required this.liveConsecutiveDays,
    required this.missionBoostDays,
    required this.savedDateKeys,
    required this.isChristmasLockout,
    this.justSavedDateKey,
  });

  /// Tanques de oxígeno listos para usar (0, 1 o 2).
  final int tanksAvailable;
  final int maxTanks;

  /// Días acumulados hacia el siguiente tanque (0..14).
  final int progressDays;
  final int daysPerTank;

  /// Días consecutivos actuales usando la cámara interna ("Momento en vivo").
  final int liveConsecutiveDays;

  /// Días adelantados por misiones semanales completadas (+3 por misión).
  final int missionBoostDays;

  /// Fechas `yyyy-MM-dd` que fueron salvadas automáticamente por un Tanque de Oxígeno.
  final Set<String> savedDateKeys;

  /// Del 25 al 31 de diciembre los tanques quedan desactivados (supervivencia pura).
  final bool isChristmasLockout;

  /// Si hoy se consumió un tanque para salvar la racha del día de ayer, guarda la fecha salvada.
  final String? justSavedDateKey;

  double get fillProgress => tanksAvailable >= maxTanks
      ? 1.0
      : (progressDays / daysPerTank).clamp(0.0, 1.0);

  int get daysRemainingForNext =>
      tanksAvailable >= maxTanks ? 0 : (daysPerTank - progressDays).clamp(0, daysPerTank);
}

/// Motor del Tanque de Oxígeno (Escudo de Racha):
/// - Cada 15 días seguidos registrando "Momento en vivo" (cámara interna) otorga 1 tanque (máx. 2).
/// - Completar la Misión Semanal adelanta +3 días en el llenado del siguiente tanque.
/// - Si el usuario falla un día normal, el tanque se consume automáticamente al día siguiente.
/// - Del 25 al 31 de diciembre queda estrictamente DESACTIVADO (Semana de Supervivencia).
class OxygenTankService {
  OxygenTankService._();

  static const int daysPerTank = 15;
  static const int maxTanks = 2;

  static const String _tanksKey = 'rynk_oxygen_tanks_available';
  static const String _earnedCyclesKey = 'rynk_oxygen_earned_cycles';
  static const String _boostDaysKey = 'rynk_oxygen_mission_boost_days';
  static const String _savedDatesKey = 'rynk_oxygen_saved_date_keys';
  static const String _lastNoticeDateKey = 'rynk_oxygen_last_saved_notice_key';

  static bool isChristmasLockoutDate(DateTime date) =>
      date.month == 12 && date.day >= 25 && date.day <= 31;

  /// Agrega +3 días de impulso de oxígeno al completar una Misión Semanal.
  static Future<void> addMissionBoost({int days = 3}) async {
    final prefs = await SharedPreferences.getInstance();
    final currentBoost = prefs.getInt(_boostDaysKey) ?? 0;
    await prefs.setInt(_boostDaysKey, currentBoost + days);
  }

  /// Sincroniza la ganancia y el consumo automático de tanques de oxígeno.
  static Future<OxygenTankState> sync({
    required List<Moment> moments,
    required DateTime now,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime(now.year, now.month, now.day);
    final isLockout = isChristmasLockoutDate(today);

    int tanks = (prefs.getInt(_tanksKey) ?? 0).clamp(0, maxTanks);
    int earnedCycles = prefs.getInt(_earnedCyclesKey) ?? 0;
    int boostDays = prefs.getInt(_boostDaysKey) ?? 0;
    final savedKeys = (prefs.getStringList(_savedDatesKey) ?? []).toSet();
    final lastNotice = prefs.getString(_lastNoticeDateKey);

    // 1. Días verificados (cualquiera) y días verificados con cámara interna ("Momento en vivo")
    final verifiedDays = <String>{};
    final liveVerifiedDays = <String>{};
    for (final m in moments) {
      if (m.isPending) continue;
      verifiedDays.add(m.dateKey);
      if (m.isLiveMoment) {
        liveVerifiedDays.add(m.dateKey);
      }
    }

    // 2. Calcular días consecutivos de "Momento en vivo" (incluye días salvados previos)
    int liveConsecutive = 0;
    DateTime cursor = liveVerifiedDays.contains(StreakService.formatDateKey(today))
        ? today
        : today.subtract(const Duration(days: 1));
    while (liveVerifiedDays.contains(StreakService.formatDateKey(cursor))) {
      liveConsecutive++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // 3. Evaluar nuevos tanques ganados (15 días seguidos de Momento en vivo + impulso de misiones)
    final effectiveProgressTotal = liveConsecutive + boostDays;
    final totalEarnedNow = effectiveProgressTotal ~/ daysPerTank;
    if (totalEarnedNow > earnedCycles) {
      final delta = totalEarnedNow - earnedCycles;
      tanks = (tanks + delta).clamp(0, maxTanks);
      earnedCycles = totalEarnedNow;
    }

    // 4. Consumo automático si ayer faltó un día normal (NUNCA del 25 al 31 de diciembre)
    String? justSavedKey;
    final yesterday = today.subtract(const Duration(days: 1));
    final twoDaysAgo = today.subtract(const Duration(days: 2));
    final yesterdayKey = StreakService.formatDateKey(yesterday);
    final twoDaysAgoKey = StreakService.formatDateKey(twoDaysAgo);

    final yesterdayIsChristmas = isChristmasLockoutDate(yesterday);
    final yesterdayLogged =
        verifiedDays.contains(yesterdayKey) || savedKeys.contains(yesterdayKey);
    final hadActiveStreakBeforeYesterday =
        verifiedDays.contains(twoDaysAgoKey) || savedKeys.contains(twoDaysAgoKey);

    if (!isLockout &&
        !yesterdayIsChristmas &&
        !yesterdayLogged &&
        hadActiveStreakBeforeYesterday &&
        tanks > 0) {
      tanks = (tanks - 1).clamp(0, maxTanks);
      savedKeys.add(yesterdayKey);
      justSavedKey = yesterdayKey;
    } else if (savedKeys.contains(yesterdayKey) && lastNotice != yesterdayKey) {
      justSavedKey = yesterdayKey;
    }

    await prefs.setInt(_tanksKey, tanks);
    await prefs.setInt(_earnedCyclesKey, earnedCycles);
    await prefs.setStringList(_savedDatesKey, savedKeys.toList()..sort());
    if (justSavedKey != null) {
      await prefs.setString(_lastNoticeDateKey, justSavedKey);
    }

    final progressDays =
        tanks >= maxTanks ? daysPerTank : (effectiveProgressTotal % daysPerTank);

    return OxygenTankState(
      tanksAvailable: tanks,
      maxTanks: maxTanks,
      progressDays: progressDays,
      daysPerTank: daysPerTank,
      liveConsecutiveDays: liveConsecutive,
      missionBoostDays: boostDays,
      savedDateKeys: savedKeys,
      isChristmasLockout: isLockout,
      justSavedDateKey: justSavedKey,
    );
  }
}
