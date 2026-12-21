import 'package:flutter/material.dart';

/// Tipo de partículas sutiles para decorar fechas especiales sin perder la base morada.
enum SpecialParticleStyle {
  none,
  sparkles,
  crowns,
  hearts,
  petals,
  confetti,
  rockets, // 20 de mayo: Aniversario de ShaMynKet
  bats,
  marigolds,
  snow,
}

class SpecialDateEvent {
  const SpecialDateEvent({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.challengePrompt,
    required this.notificationBody,
    required this.accentColor,
    required this.frameLabel,
    required this.filterId,
    required this.particleStyle,
    this.isAnniversaryMode = false,
    this.isChristmasAwardDay = false,
    this.actionUrl,
    this.actionLabel,
  });

  final String id;
  final String title;
  final String subtitle;
  final String challengePrompt;
  final String notificationBody;
  final Color accentColor;
  final String frameLabel;
  final String filterId;
  final SpecialParticleStyle particleStyle;
  final bool isAnniversaryMode;
  final bool isChristmasAwardDay;
  final String? actionUrl;
  final String? actionLabel;
}

/// Calendario oficial de las 12 fechas especiales de Rynk.
class SpecialDatesCalendar {
  SpecialDatesCalendar._();

  /// Calcula dinámicamente el 3er domingo de junio para cualquier año.
  static DateTime fathersDayForYear(int year) {
    final juneFirst = DateTime(year, 6, 1);
    // DateTime.sunday == 7
    final daysUntilFirstSunday = (DateTime.sunday - juneFirst.weekday) % 7;
    final firstSundayDay = 1 + daysUntilFirstSunday;
    final thirdSundayDay = firstSundayDay + 14;
    return DateTime(year, 6, thirdSundayDay);
  }

  /// Devuelve el evento especial para una fecha dada, o null si es un día normal.
  static SpecialDateEvent? forDate(DateTime date) {
    final m = date.month;
    final d = date.day;

    if (m == 1 && d == 1) {
      return const SpecialDateEvent(
        id: 'new_year',
        title: 'Año Nuevo',
        subtitle: 'Primer latido del año',
        challengePrompt:
            'Reto del día: captura el primer momento real de tu año. Nada de excusas, hoy arranca la leyenda.',
        notificationBody:
            '¡Feliz Año Nuevo! Tu primera estrella del año no se va a tomar sola. Empieza tu racha hoy.',
        accentColor: Color(0xFF9B6BFF),
        frameLabel: 'AÑO NUEVO ✦',
        filterId: 'special_new_year',
        particleStyle: SpecialParticleStyle.sparkles,
      );
    }

    if (m == 1 && d == 6) {
      return const SpecialDateEvent(
        id: 'kings_day',
        title: 'Día de Reyes Magos',
        subtitle: 'Rosca, regalos y tradición',
        challengePrompt:
            'Reto del día: foto con tu rebanada de rosca, un regalo o ese momento de tradición (si te sale muñeco, ni modo).',
        notificationBody:
            'Día de Reyes ✦ Toma tu foto con la rosca o tus regalos antes de que desaparezca la evidencia.',
        accentColor: Color(0xFF8C52FF),
        frameLabel: 'REYES MAGOS ✦',
        filterId: 'special_kings',
        particleStyle: SpecialParticleStyle.crowns,
      );
    }

    if (m == 2 && d == 14) {
      return const SpecialDateEvent(
        id: 'valentines',
        title: 'Día del Amor y la Amistad',
        subtitle: 'Conexiones que brillan',
        challengePrompt:
            'Reto del día: tómate una foto con alguien especial o con tus amigos. Sí, tu mejor amistad también cuenta y vale oro.',
        notificationBody:
            '14 de febrero ✦ Inmortaliza una foto con alguien especial o tus amigos en tu estrella de hoy.',
        accentColor: Color(0xFFA855F7),
        frameLabel: 'AMOR Y AMISTAD ✦',
        filterId: 'special_valentines',
        particleStyle: SpecialParticleStyle.hearts,
      );
    }

    if (m == 3 && d == 8) {
      return const SpecialDateEvent(
        id: 'womens_day',
        title: 'Día Internacional de la Mujer',
        subtitle: 'Memoria, fuerza y admiración',
        challengePrompt:
            'Reto conmemorativo: toma una foto con una mujer importante en tu vida o captura un momento que la honre.',
        notificationBody:
            '8 de marzo ✦ Registra un momento conmemorativo con una mujer importante en tu vida.',
        accentColor: Color(0xFF9333EA),
        frameLabel: '8M CONMEMORATIVO ✦',
        filterId: 'special_8m',
        particleStyle: SpecialParticleStyle.petals,
      );
    }

    if (m == 4 && d == 30) {
      return const SpecialDateEvent(
        id: 'childrens_day',
        title: 'Día del Niño',
        subtitle: 'Tu yo pequeño te está viendo',
        challengePrompt:
            'Reto del día: haz algo divertido o recrea un recuerdo de infancia y captúralo en tu estrella.',
        notificationBody:
            '30 de abril ✦ Saca tu lado más divertido y registra un recuerdo de infancia hoy.',
        accentColor: Color(0xFF8B5CF6),
        frameLabel: 'DÍA DEL NIÑO ✦',
        filterId: 'special_childrens',
        particleStyle: SpecialParticleStyle.confetti,
      );
    }

    if (m == 5 && d == 10) {
      return const SpecialDateEvent(
        id: 'mothers_day',
        title: 'Día de la Madre',
        subtitle: 'Una estrella para mamá',
        challengePrompt:
            'Reto del día: tómate una foto con mamá hoy. Guárdala en tu constelación para siempre.',
        notificationBody:
            '10 de mayo ✦ Reto obligatorio del corazón: tómate una foto con mamá hoy.',
        accentColor: Color(0xFFA66BFF),
        frameLabel: 'CON MAMÁ ✦',
        filterId: 'special_mothers',
        particleStyle: SpecialParticleStyle.petals,
      );
    }

    if (m == 5 && d == 15) {
      return const SpecialDateEvent(
        id: 'teachers_day',
        title: 'Día del Maestro',
        subtitle: 'Quienes dejan huella',
        challengePrompt:
            'Reto del día: tómate una foto con un maestro o mentor que haya marcado tu camino.',
        notificationBody:
            '15 de mayo ✦ Reto del día: tómate una foto con un maestro o mentor.',
        accentColor: Color(0xFF7C3AED),
        frameLabel: 'DÍA DEL MAESTRO ✦',
        filterId: 'special_teachers',
        particleStyle: SpecialParticleStyle.sparkles,
      );
    }

    if (m == 5 && d == 20) {
      return const SpecialDateEvent(
        id: 'shamynket_anniversary',
        title: 'Aniversario de ShaMynKet',
        subtitle: 'Modo Aniversario · 24 horas de acceso total',
        challengePrompt:
            '¡Hoy es Aniversario de ShaMynKet! Todos los filtros y marcos especiales están desbloqueados por 24 horas. Participa en las dinámicas y regalos oficiales.',
        notificationBody:
            '¡Aniversario de ShaMynKet! Todos los filtros y marcos están desbloqueados hoy + dinámicas y regalos en shaminket.com.',
        accentColor: Color(0xFF9B5CFF),
        frameLabel: 'SHAMYNKET ANIVERSARIO ✦',
        filterId: 'special_shamynket',
        particleStyle: SpecialParticleStyle.rockets,
        isAnniversaryMode: true,
        actionUrl: 'https://shaminket.com',
        actionLabel: 'Ir a dinámicas y regalos',
      );
    }

    final fathersDay = fathersDayForYear(date.year);
    if (m == fathersDay.month && d == fathersDay.day) {
      return const SpecialDateEvent(
        id: 'fathers_day',
        title: 'Día del Padre',
        subtitle: 'Una estrella para papá',
        challengePrompt:
            'Reto del día: tómate una foto con papá hoy y guárdala en tu bitácora.',
        notificationBody:
            'Día del Padre ✦ No dejes pasar el día sin tu foto con papá en Rynk.',
        accentColor: Color(0xFF6D4AFF),
        frameLabel: 'CON PAPÁ ✦',
        filterId: 'special_fathers',
        particleStyle: SpecialParticleStyle.sparkles,
      );
    }

    if (m == 10 && d == 31) {
      return const SpecialDateEvent(
        id: 'halloween',
        title: 'Halloween',
        subtitle: 'Noche de sombras moradas',
        challengePrompt:
            'Reto del día: presume tu disfraz o captura el ambiente nocturno más misterioso de hoy.',
        notificationBody:
            '31 de octubre ✦ Sube tu disfraz o ambiente nocturno antes de que den las 12.',
        accentColor: Color(0xFF8B3DFF),
        frameLabel: 'HALLOWEEN ✦',
        filterId: 'special_halloween',
        particleStyle: SpecialParticleStyle.bats,
      );
    }

    if (m == 11 && d == 1) {
      return const SpecialDateEvent(
        id: 'day_of_dead',
        title: 'Día de Muertos',
        subtitle: 'Memoria que nunca se apaga',
        challengePrompt:
            'Reto del día: captura tu ofrenda, velas, cempasúchil o ese momento de tradición en familia.',
        notificationBody:
            '1 de noviembre ✦ Guarda la memoria de tu ofrenda o tradición de Día de Muertos.',
        accentColor: Color(0xFF9D4EDD),
        frameLabel: 'DÍA DE MUERTOS ✦',
        filterId: 'special_dead',
        particleStyle: SpecialParticleStyle.marigolds,
      );
    }

    if (m == 12 && d == 25) {
      return const SpecialDateEvent(
        id: 'christmas',
        title: 'Navidad · Regalo Digital',
        subtitle: 'Entrega proporcional según tu racha activa',
        challengePrompt:
            'Reto navideño: captura tu momento de Navidad. ¡Hoy todos con racha activa reciben su Regalo Navideño (Chispa a Supernova) en custodia! Sobrevive del 25 al 31 de diciembre sin fallar para quedártelo para siempre.',
        notificationBody:
            '¡Feliz Navidad! Tu Regalo Digital (Chispa a Supernova) se desbloqueó en custodia. No falles del 25 al 31 de diciembre para hacerlo permanente.',
        accentColor: Color(0xFF9F6BFF),
        frameLabel: 'NAVIDAD · REGALO DIGITAL ✦',
        filterId: 'special_christmas',
        particleStyle: SpecialParticleStyle.snow,
        isChristmasAwardDay: true,
      );
    }

    return null;
  }

  /// Devuelve todas las fechas especiales de un año específico (útil para programar notificaciones).
  static List<(DateTime, SpecialDateEvent)> allForYear(int year) {
    final dates = <DateTime>[
      DateTime(year, 1, 1),
      DateTime(year, 1, 6),
      DateTime(year, 2, 14),
      DateTime(year, 3, 8),
      DateTime(year, 4, 30),
      DateTime(year, 5, 10),
      DateTime(year, 5, 15),
      DateTime(year, 5, 20),
      fathersDayForYear(year),
      DateTime(year, 10, 31),
      DateTime(year, 11, 1),
      DateTime(year, 12, 25),
    ];

    final result = <(DateTime, SpecialDateEvent)>[];
    for (final d in dates) {
      final event = forDate(d);
      if (event != null) {
        result.add((d, event));
      }
    }
    return result;
  }
}
