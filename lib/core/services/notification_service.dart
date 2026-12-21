import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../data/models/moment_model.dart';
import '../calendar/special_dates.dart';
import '../copy/sarcastic_copy.dart';

/// Notificaciones locales programadas (recordatorios diarios sarcásticos,
/// 12 fechas especiales y alertas exactas de Revelado Espacial Sorpresa).
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const String _prefHour = 'rynk_reminder_hour';
  static const String _prefMinute = 'rynk_reminder_minute';
  static const String _prefEnabled = 'rynk_reminder_enabled';

  static const String _dailyChannelId = 'rynk_daily_reminders';
  static const String _specialChannelId = 'rynk_special_dates';
  static const String _revealChannelId = 'rynk_spatial_reveal';

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    tz.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings);

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();

    _initialized = true;
  }

  static Future<({bool enabled, int hour, int minute})> getPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      enabled: prefs.getBool(_prefEnabled) ?? true,
      hour: prefs.getInt(_prefHour) ?? 20,
      minute: prefs.getInt(_prefMinute) ?? 30,
    );
  }

  static Future<void> savePreferences({
    required bool enabled,
    required int hour,
    required int minute,
    required bool todayLogged,
    List<Moment> sealedMoments = const [],
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefEnabled, enabled);
    await prefs.setInt(_prefHour, hour);
    await prefs.setInt(_prefMinute, minute);
    await syncScheduledNotifications(
      todayLogged: todayLogged,
      sealedMoments: sealedMoments,
    );
  }

  /// Programa los próximos 7 días de recordatorios rotativos sarcásticos,
  /// las 12 fechas especiales y las alertas exactas de Revelado Espacial.
  static Future<void> syncScheduledNotifications({
    required bool todayLogged,
    List<Moment> sealedMoments = const [],
  }) async {
    await initialize();
    await _plugin.cancelAll();

    final now = tz.TZDateTime.now(tz.local);

    // 1. Notificaciones exactas de Revelado Espacial (siempre activas aunque los recordatorios diarios estén apagados)
    await _scheduleSpatialRevealNotifications(
      sealedMoments: sealedMoments,
      now: now,
    );

    final prefs = await getPreferences();
    if (!prefs.enabled) return;

    const dailyDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _dailyChannelId,
        'Recordatorios diarios de Rynk',
        channelDescription:
            'Avisos diarios sarcásticos para no perder tu racha ni tu constelación.',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    // Próximos 7 días con mensajes sarcásticos rotativos
    for (int offset = 0; offset < 7; offset++) {
      if (offset == 0 && todayLogged) continue;

      final targetDay = now.add(Duration(days: offset));
      final scheduled = tz.TZDateTime(
        tz.local,
        targetDay.year,
        targetDay.month,
        targetDay.day,
        prefs.hour,
        prefs.minute,
      );

      if (scheduled.isBefore(now.add(const Duration(minutes: 1)))) {
        continue;
      }

      final special = SpecialDatesCalendar.forDate(targetDay);
      final isSurvivalDay =
          targetDay.month == 12 && targetDay.day >= 26 && targetDay.day <= 31;
      final title = special != null
          ? '✦ ${special.title} en Rynk'
          : isSurvivalDay
              ? '✦ Semana de Supervivencia · Rynk'
              : '✦ Rynk te está vigilando';
      final body = special != null
          ? special.notificationBody
          : SarcasticCopy.pickDailyReminder(targetDay);

      await _plugin.zonedSchedule(
        100 + offset,
        title,
        body,
        scheduled,
        dailyDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }

    // Fechas especiales del año actual y siguiente
    const specialDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _specialChannelId,
        'Fechas especiales de Rynk',
        channelDescription:
            'Retos del día en fechas especiales y Modo Aniversario de ShaMynKet.',
        importance: Importance.max,
        priority: Priority.high,
      ),
    );

    int specialIdCounter = 500;
    for (final year in [now.year, now.year + 1]) {
      for (final (date, event) in SpecialDatesCalendar.allForYear(year)) {
        final scheduled = tz.TZDateTime(
          tz.local,
          date.year,
          date.month,
          date.day,
          10,
          0,
        );
        if (scheduled.isAfter(now)) {
          await _plugin.zonedSchedule(
            specialIdCounter++,
            '✦ ${event.title}',
            event.notificationBody,
            scheduled,
            specialDetails,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
      }
    }
  }

  static Future<void> _scheduleSpatialRevealNotifications({
    required List<Moment> sealedMoments,
    required tz.TZDateTime now,
  }) async {
    const revealDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _revealChannelId,
        'Revelado Espacial de Rynk',
        channelDescription:
            'Te avisa en el instante exacto en que una foto secreta está lista para revelarse.',
        importance: Importance.max,
        priority: Priority.high,
      ),
    );

    int revealIdCounter = 800;
    for (final moment in sealedMoments) {
      if (!moment.isSealed || moment.unlockAt == null) continue;
      final unlockTz = tz.TZDateTime.from(moment.unlockAt!, tz.local);
      if (!unlockTz.isAfter(now.add(const Duration(seconds: 15)))) continue;

      final notifId = revealIdCounter++;
      const title = '✦ Revelado Espacial listo';
      const body =
          '¡Tu foto secreta terminó de revelarse en el espacio! Abre tu Galería y haz doble toque para romper el sello.';

      try {
        await _plugin.zonedSchedule(
          notifId,
          title,
          body,
          unlockTz,
          revealDetails,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (_) {
        // Fallback seguro si el usuario no otorgó permiso de alarma exacta en Android 14+
        await _plugin.zonedSchedule(
          notifId,
          title,
          body,
          unlockTz,
          revealDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    }
  }
}
