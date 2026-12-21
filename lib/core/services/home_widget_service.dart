import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/moment_model.dart';
import '../calendar/special_dates.dart';
import '../copy/sarcastic_copy.dart';
import 'astronaut_prefs_service.dart';
import 'calendar_prefs_service.dart';
import 'christmas_gift_service.dart';
import 'oxygen_tank_service.dart';
import 'spatial_reveal_service.dart';
import 'streak_service.dart';
import 'weekly_mission_service.dart';

class RynkWidgetCatalogItem {
  const RynkWidgetCatalogItem({
    required this.providerName,
    required this.title,
    required this.subtitle,
    required this.sizeHint,
  });

  final String providerName;
  final String title;
  final String subtitle;
  final String sizeHint;
}

/// Sincroniza racha, Astronauta, Tanque de Oxígeno, Carrusel de Recuerdos,
/// Semana en Corazones, Cuenta Regresiva, Misión Semanal, Frase del Astronauta,
/// Mini Universo y Revelado Espacial con los 10 widgets de Android,
/// y gestiona el fijado de 1 toque (`requestPinAppWidget`) + invitación inteligente.
class HomeWidgetService {
  HomeWidgetService._();

  static const MethodChannel _widgetChannel =
      MethodChannel('com.shamynket.rynk/widget_launch');

  static const String androidWidgetName = 'RynkWidgetProvider';
  static const String androidCaptureWidgetName = 'RynkCaptureWidgetProvider';
  static const String androidStreakOxygenWidgetName =
      'RynkStreakOxygenWidgetProvider';
  static const String androidCarouselWidgetName = 'RynkCarouselWidgetProvider';
  static const String androidWeekHeartsWidgetName =
      'RynkWeekHeartsWidgetProvider';
  static const String androidCountdownWidgetName =
      'RynkCountdownWidgetProvider';
  static const String androidMissionWidgetName = 'RynkMissionWidgetProvider';
  static const String androidQuoteWidgetName = 'RynkQuoteWidgetProvider';
  static const String androidMiniUniverseWidgetName =
      'RynkMiniUniverseWidgetProvider';
  static const String androidSealedWidgetName = 'RynkSealedWidgetProvider';

  static const List<RynkWidgetCatalogItem> catalog = [
    RynkWidgetCatalogItem(
      providerName: androidStreakOxygenWidgetName,
      title: 'Racha + Tanque de Oxígeno',
      subtitle: 'Tu racha grande con corazón metálico y estado del oxígeno.',
      sizeHint: '3×2 adaptable',
    ),
    RynkWidgetCatalogItem(
      providerName: androidCarouselWidgetName,
      title: 'Carrusel de Recuerdos',
      subtitle: 'Tu foto en corazón a pantalla completa con fecha y flecha flotante.',
      sizeHint: '3×2 adaptable',
    ),
    RynkWidgetCatalogItem(
      providerName: androidQuoteWidgetName,
      title: 'Frase del Astronauta',
      subtitle: 'Tu astronauta con frases dinámicas que cambian al tocarlo.',
      sizeHint: '4×2 adaptable',
    ),
    RynkWidgetCatalogItem(
      providerName: androidMiniUniverseWidgetName,
      title: 'Mini Universo',
      subtitle: 'Tarjeta puramente estética con tus planetas-corazón sin texto.',
      sizeHint: '2×2 adaptable',
    ),
    RynkWidgetCatalogItem(
      providerName: androidSealedWidgetName,
      title: 'Revelado Espacial',
      subtitle: 'Fotos selladas por descubrir y cuenta regresiva al próximo revelado.',
      sizeHint: '3×2 adaptable',
    ),
    RynkWidgetCatalogItem(
      providerName: androidWeekHeartsWidgetName,
      title: 'Semana en Corazones',
      subtitle: 'Barra L–D con corazones encendidos y destello en festivos.',
      sizeHint: '4×1 adaptable',
    ),
    RynkWidgetCatalogItem(
      providerName: androidCountdownWidgetName,
      title: 'Cuenta Regresiva',
      subtitle: 'Días para Cápsula del Tiempo (1 ene) o Navidad (25 dic).',
      sizeHint: '3×2 adaptable',
    ),
    RynkWidgetCatalogItem(
      providerName: androidMissionWidgetName,
      title: 'Misión Semanal',
      subtitle: 'Tu astronauta recordándote la misión y el +3d de oxígeno.',
      sizeHint: '4×2 adaptable',
    ),
    RynkWidgetCatalogItem(
      providerName: androidWidgetName,
      title: 'Astronauta y Racha',
      subtitle: 'Tu astronauta con su humor y recordatorio diario.',
      sizeHint: '3×2 adaptable',
    ),
    RynkWidgetCatalogItem(
      providerName: androidCaptureWidgetName,
      title: 'Capturar instante',
      subtitle: 'Astronauta con cámara para abrir la cámara en vivo al instante.',
      sizeHint: '1×1 a 4×4',
    ),
  ];

  // Claves de SharedPreferences para la invitación inteligente de widgets
  static const String _kPinnedAny = 'rynk_widget_pinned_any';
  static const String _kInviteNever = 'rynk_widget_invite_never';
  static const String _kInviteLastMs = 'rynk_widget_invite_last_ms';
  static const int _inviteCooldownDays = 7;

  static Future<bool> hasAnyPinnedWidget() async {
    try {
      final nativePinned =
          await _widgetChannel.invokeMethod<bool>('hasAnyPinnedWidget');
      if (nativePinned == true) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_kPinnedAny, true);
        return true;
      }
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kPinnedAny) ?? false;
  }

  /// Solicita a Android fijar el widget elegido con 1 toque (`requestPinAppWidget`).
  /// Devuelve `true` si el launcher aceptó la solicitud; `false` si no lo soporta.
  static Future<bool> requestPinWidget(String providerName) async {
    try {
      final ok = await _widgetChannel.invokeMethod<bool>(
        'requestPinWidget',
        {'providerName': providerName},
      );
      if (ok == true) {
        await markWidgetPinned();
        return true;
      }
    } catch (_) {}
    return false;
  }

  static Future<void> markWidgetPinned() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kPinnedAny, true);
  }

  static Future<void> markInviteShown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kInviteLastMs, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<void> markInviteNeverShowAgain() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kInviteNever, true);
  }

  /// Determina si corresponde mostrar la invitación inteligente:
  /// - Nunca si el usuario ya fijó algún widget o eligió "No volver a mostrar".
  /// - Primera vez: justo tras guardar el primer recuerdo (`afterFirstMemory == true`).
  /// - Periódicamente: como máximo una vez cada 7 días si aún no fija ningún widget.
  static Future<bool> shouldShowWidgetInvite({
    required int totalMoments,
    bool afterFirstMemory = false,
  }) async {
    if (totalMoments < 1) return false;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_kInviteNever) == true) return false;
    if (await hasAnyPinnedWidget()) return false;

    final lastMs = prefs.getInt(_kInviteLastMs);
    if (afterFirstMemory && lastMs == null) {
      return true;
    }
    if (lastMs == null) {
      return true;
    }
    final elapsed = DateTime.now().millisecondsSinceEpoch - lastMs;
    const cooldownMs = _inviteCooldownDays * 24 * 60 * 60 * 1000;
    return elapsed >= cooldownMs;
  }

  static Future<void> updateWidget(
    StreakSummary summary,
    DateTime now, {
    bool isAnniversaryMode = false,
    AstronautVisorConfig visorConfig = const AstronautVisorConfig(),
    List<Moment> moments = const [],
    OxygenTankState? oxygenTank,
    WeeklyMissionState? weeklyMission,
    CalendarHeartColor calendarHeartColor = CalendarHeartColor.moradoClasico,
  }) async {
    try {
      final message = SarcasticCopy.pickWidgetMessage(
        todayLogged: summary.todayLogged,
        streak: summary.currentStreak,
        now: now,
        isSurvivalWeek: summary.isSurvivalWeek,
      );

      final mood = AstronautMood.fromStatus(
        streak: summary,
        now: now,
        isAnniversaryMode: isAnniversaryMode,
      );

      final stageLabel = summary.isSurvivalWeek
          ? 'Supervivencia · ${summary.christmasGift.edition.editionName}'
          : ChristmasGiftService.tierName(summary.christmasGift.currentTier);

      // 1. Carrusel de Recuerdos (hasta 30 momentos más recientes YA REVELADOS)
      final dateFmt = DateFormat("d MMM yyyy", 'es_MX');
      final carouselPayload =
          moments.where((m) => !m.isSealed).take(30).map((m) {
        return {
          'id': m.id,
          'photoPath': m.photoPath,
          'dateLabel': dateFmt.format(m.createdAt),
          'location': m.locationName.isNotEmpty ? m.locationName : 'Rynk',
        };
      }).toList();

      // 2. Semana en Corazones (lunes a domingo de la semana actual)
      final today = DateTime(now.year, now.month, now.day);
      final monday = today.subtract(Duration(days: today.weekday - 1));
      const labels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
      final verifiedKeys = <String>{
        for (final m in moments)
          if (!m.isPending) m.dateKey,
        if (oxygenTank != null) ...oxygenTank.savedDateKeys,
      };
      final weekHeartsPayload = List.generate(7, (i) {
        final d = monday.add(Duration(days: i));
        final key = StreakService.formatDateKey(d);
        return {
          'label': labels[i],
          'completed': verifiedKeys.contains(key),
          'isSpecial': SpecialDatesCalendar.forDate(d) != null,
          'isToday': d.year == today.year &&
              d.month == today.month &&
              d.day == today.day,
        };
      });

      final colorHex =
          '#${(calendarHeartColor.color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

      // 3. Cuenta regresiva: Cápsula del Tiempo (1 ene) y Regalo Navideño (25 dic)
      final isJan1 = today.month == 1 && today.day == 1;
      final nextJan1 = DateTime(today.year + 1, 1, 1);
      final capsuleDays = isJan1 ? 0 : nextJan1.difference(today).inDays;

      DateTime nextChristmas = DateTime(today.year, 12, 25);
      if (nextChristmas.isBefore(today)) {
        nextChristmas = DateTime(today.year + 1, 12, 25);
      }
      final christmasDays = nextChristmas.difference(today).inDays;

      // 4. Oxígeno y Misión Semanal
      final ox = oxygenTank;
      final oxPct = ox == null ? 0 : (ox.fillProgress * 100).round();

      // 5. Revelado Espacial Sorpresa (fotos selladas pendientes)
      final sealedList = moments.where((m) => m.isSealed).toList();
      final readyCount =
          sealedList.where((m) => m.isReadyToUnseal(now)).length;
      final lockedList = sealedList
          .where((m) => !m.isReadyToUnseal(now) && m.unlockAt != null)
          .toList()
        ..sort((a, b) => a.unlockAt!.compareTo(b.unlockAt!));

      String sealedNextLabel;
      String sealedNextDate = '';
      if (readyCount > 0) {
        sealedNextLabel = readyCount == 1
            ? '¡1 foto lista para revelar!'
            : '¡$readyCount fotos listas para revelar!';
        sealedNextDate = 'Toca para abrir tu Galería ✦';
      } else if (lockedList.isNotEmpty) {
        final nextUnlock = lockedList.first.unlockAt!;
        sealedNextLabel = SpatialRevealService.formatRemaining(nextUnlock, now);
        sealedNextDate =
            'Próximo revelado: ${DateFormat("d MMM · HH:mm", 'es_MX').format(nextUnlock)}';
      } else {
        sealedNextLabel = 'Sin fotos selladas ahora';
        sealedNextDate = 'La próxima sorpresa llegará pronto ✦';
      }

      await Future.wait([
        HomeWidget.saveWidgetData<int>('rynk_streak', summary.currentStreak),
        HomeWidget.saveWidgetData<String>('rynk_astronaut_mood', mood.key),
        HomeWidget.saveWidgetData<String>(
          'rynk_constellation_stage',
          stageLabel,
        ),
        HomeWidget.saveWidgetData<int>(
          'rynk_stars_count',
          summary.totalVerifiedDays,
        ),
        HomeWidget.saveWidgetData<bool>(
          'rynk_today_logged',
          summary.todayLogged,
        ),
        HomeWidget.saveWidgetData<String>('rynk_widget_message', message),
        // Visor personalizado del astronauta
        HomeWidget.saveWidgetData<String>(
          'rynk_visor_type',
          visorConfig.type.name,
        ),
        HomeWidget.saveWidgetData<String>(
          'rynk_visor_photo',
          visorConfig.photoPath ?? '',
        ),
        HomeWidget.saveWidgetData<String>(
          'rynk_visor_emoji',
          visorConfig.emoji ?? '',
        ),
        HomeWidget.saveWidgetData<String>(
          'rynk_visor_scale',
          visorConfig.scale.toStringAsFixed(3),
        ),
        HomeWidget.saveWidgetData<String>(
          'rynk_visor_offset_x',
          visorConfig.offsetX.toStringAsFixed(3),
        ),
        HomeWidget.saveWidgetData<String>(
          'rynk_visor_offset_y',
          visorConfig.offsetY.toStringAsFixed(3),
        ),
        // Widget Racha + Tanque de Oxígeno
        HomeWidget.saveWidgetData<int>(
          'rynk_oxygen_tanks',
          ox?.tanksAvailable ?? 0,
        ),
        HomeWidget.saveWidgetData<int>(
          'rynk_oxygen_max',
          ox?.maxTanks ?? OxygenTankService.maxTanks,
        ),
        HomeWidget.saveWidgetData<int>('rynk_oxygen_progress_pct', oxPct),
        HomeWidget.saveWidgetData<bool>(
          'rynk_oxygen_locked',
          ox?.isChristmasLockout ?? false,
        ),
        // Widget Carrusel de Recuerdos
        HomeWidget.saveWidgetData<String>(
          'rynk_carousel_items_json',
          jsonEncode(carouselPayload),
        ),
        // Widget Semana en Corazones
        HomeWidget.saveWidgetData<String>(
          'rynk_week_hearts_json',
          jsonEncode(weekHeartsPayload),
        ),
        HomeWidget.saveWidgetData<String>(
          'rynk_calendar_heart_color_hex',
          colorHex,
        ),
        // Widget Cuenta Regresiva
        HomeWidget.saveWidgetData<int>(
          'rynk_countdown_capsule_days',
          capsuleDays,
        ),
        HomeWidget.saveWidgetData<int>(
          'rynk_countdown_christmas_days',
          christmasDays,
        ),
        // Widget Misión Semanal
        HomeWidget.saveWidgetData<String>(
          'rynk_mission_title',
          weeklyMission?.title ?? 'Captura tus recuerdos de esta semana en Rynk',
        ),
        HomeWidget.saveWidgetData<int>(
          'rynk_mission_progress',
          weeklyMission?.currentProgress ?? 0,
        ),
        HomeWidget.saveWidgetData<int>(
          'rynk_mission_target',
          weeklyMission?.targetProgress ?? 3,
        ),
        HomeWidget.saveWidgetData<bool>(
          'rynk_mission_completed',
          weeklyMission?.completed ?? false,
        ),
        // Widget Revelado Espacial
        HomeWidget.saveWidgetData<int>('rynk_sealed_count', sealedList.length),
        HomeWidget.saveWidgetData<int>('rynk_sealed_ready_count', readyCount),
        HomeWidget.saveWidgetData<String>(
          'rynk_sealed_next_label',
          sealedNextLabel,
        ),
        HomeWidget.saveWidgetData<String>(
          'rynk_sealed_next_date',
          sealedNextDate,
        ),
      ]);

      await Future.wait([
        HomeWidget.updateWidget(androidName: androidWidgetName),
        HomeWidget.updateWidget(androidName: androidCaptureWidgetName),
        HomeWidget.updateWidget(androidName: androidStreakOxygenWidgetName),
        HomeWidget.updateWidget(androidName: androidCarouselWidgetName),
        HomeWidget.updateWidget(androidName: androidWeekHeartsWidgetName),
        HomeWidget.updateWidget(androidName: androidCountdownWidgetName),
        HomeWidget.updateWidget(androidName: androidMissionWidgetName),
        HomeWidget.updateWidget(androidName: androidQuoteWidgetName),
        HomeWidget.updateWidget(androidName: androidMiniUniverseWidgetName),
        HomeWidget.updateWidget(androidName: androidSealedWidgetName),
      ]);
    } catch (_) {
      // No interrumpe la app si el usuario aún no coloca los widgets en pantalla
    }
  }
}
