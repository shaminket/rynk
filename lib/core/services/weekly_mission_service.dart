import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/moment_model.dart';
import 'oxygen_tank_service.dart';

enum WeeklyMissionType {
  useNoirFilter,
  newLocation,
  tagSomeone,
  threeLiveMoments,
}

class WeeklyMissionState {
  const WeeklyMissionState({
    required this.weekKey,
    required this.type,
    required this.title,
    required this.subtitle,
    required this.currentProgress,
    required this.targetProgress,
    required this.completed,
    required this.justCompleted,
  });

  final String weekKey;
  final WeeklyMissionType type;
  final String title;
  final String subtitle;
  final int currentProgress;
  final int targetProgress;
  final bool completed;
  final bool justCompleted;

  double get progressRatio =>
      targetProgress <= 0 ? 1.0 : (currentProgress / targetProgress).clamp(0.0, 1.0);
}

/// Motor de la Misión Semanal del Astronauta (se renueva cada lunes):
/// - Recompensas al completarla:
///   1) +3 días de impulso hacia el siguiente Tanque de Oxígeno.
///   2) Efecto cósmico semanal (estela brillante / mini luna en planetas-corazón).
///   3) Sello "Misión Cumplida" visible en RynkWeek de esa semana.
class WeeklyMissionService {
  WeeklyMissionService._();

  static const String _rewardedWeeksKey = 'rynk_weekly_mission_rewarded_weeks';
  static const String _noirFilterWeeksKey = 'rynk_weekly_noir_filter_used_weeks';

  /// Devuelve el lunes 00:00 de la semana actual y su clave única `YYYY-MM-DD`.
  static DateTime mondayOfWeek(DateTime now) {
    final day = DateTime(now.year, now.month, now.day);
    final diff = day.weekday - DateTime.monday; // 0 para lunes .. 6 para domingo
    return day.subtract(Duration(days: diff));
  }

  static String weekKeyFor(DateTime now) {
    final m = mondayOfWeek(now);
    final y = m.year.toString().padLeft(4, '0');
    final mo = m.month.toString().padLeft(2, '0');
    final d = m.day.toString().padLeft(2, '0');
    return '$y-$mo-$d';
  }

  /// Registra que el usuario capturó con el filtro "Noir Espacial" en la semana actual.
  static Future<void> recordNoirFilterUsed(DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    final key = weekKeyFor(now);
    final list = (prefs.getStringList(_noirFilterWeeksKey) ?? []).toSet();
    if (!list.contains(key)) {
      list.add(key);
      await prefs.setStringList(_noirFilterWeeksKey, list.toList());
    }
  }

  static WeeklyMissionType missionTypeForWeek(DateTime monday) {
    final weeksSinceEpoch = monday.difference(DateTime(2024, 1, 1)).inDays ~/ 7;
    final idx = weeksSinceEpoch.abs() % WeeklyMissionType.values.length;
    return WeeklyMissionType.values[idx];
  }

  static Future<WeeklyMissionState> evaluate({
    required List<Moment> moments,
    required DateTime now,
  }) async {
    final monday = mondayOfWeek(now);
    final nextMonday = monday.add(const Duration(days: 7));
    final key = weekKeyFor(now);
    final type = missionTypeForWeek(monday);

    final prefs = await SharedPreferences.getInstance();
    final rewardedWeeks = (prefs.getStringList(_rewardedWeeksKey) ?? []).toSet();
    final noirWeeks = (prefs.getStringList(_noirFilterWeeksKey) ?? []).toSet();

    final weekMoments = moments
        .where(
          (m) =>
              !m.createdAt.isBefore(monday) &&
              m.createdAt.isBefore(nextMonday),
        )
        .toList();

    final priorLocations = moments
        .where((m) => m.createdAt.isBefore(monday))
        .map((m) => m.locationName.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet();

    String title;
    String subtitle;
    int progress;
    int target;

    switch (type) {
      case WeeklyMissionType.useNoirFilter:
        title = 'Usa el filtro Noir Espacial esta semana';
        subtitle = 'Desliza hacia abajo en la cámara y captura un recuerdo en Noir Espacial.';
        final used = noirWeeks.contains(key) ||
            weekMoments.any((m) => m.filterId == 'atmo_noir_espacial');
        progress = used ? 1 : 0;
        target = 1;
      case WeeklyMissionType.newLocation:
        title = 'Registra un momento en un lugar nuevo';
        subtitle = 'Sella un recuerdo en una ubicación que no hayas registrado antes.';
        final hasNewPlace = weekMoments.any((m) {
          final loc = m.locationName.trim().toLowerCase();
          return loc.isNotEmpty && !priorLocations.contains(loc);
        });
        progress = hasNewPlace ? 1 : 0;
        target = 1;
      case WeeklyMissionType.tagSomeone:
        title = 'Etiqueta a alguien en un recuerdo';
        subtitle = 'Guarda un momento acompañado esta semana.';
        final tagged = weekMoments.any((m) => m.companions.isNotEmpty);
        progress = tagged ? 1 : 0;
        target = 1;
      case WeeklyMissionType.threeLiveMoments:
        title = 'Toma 3 Momentos en vivo';
        subtitle = 'Captura 3 recuerdos esta semana usando la cámara interna de Rynk.';
        final liveCount = weekMoments.where((m) => m.isLiveMoment).length;
        progress = liveCount.clamp(0, 3);
        target = 3;
    }

    final completed = progress >= target;
    bool justCompleted = false;

    if (completed && !rewardedWeeks.contains(key)) {
      justCompleted = true;
      rewardedWeeks.add(key);
      await prefs.setStringList(_rewardedWeeksKey, rewardedWeeks.toList());
      await OxygenTankService.addMissionBoost(days: 3);
    }

    return WeeklyMissionState(
      weekKey: key,
      type: type,
      title: title,
      subtitle: subtitle,
      currentProgress: progress,
      targetProgress: target,
      completed: completed,
      justCompleted: justCompleted,
    );
  }
}
