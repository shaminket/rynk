import '../../data/database/rynk_database.dart';
import '../../data/models/time_capsule_model.dart';

class TimeCapsuleStatus {
  const TimeCapsuleStatus({
    required this.currentYear,
    required this.canWriteCurrentYear,
    required this.canOpenPreviousYear,
    this.currentYearCapsule,
    this.previousYearToOpen,
    this.openedCapsules = const [],
  });

  final int currentYear;

  /// True si aún no ha sellado la cápsula de este año (se activa el 1 de enero
  /// o el primer día del año en que abra la app).
  final bool canWriteCurrentYear;

  /// True únicamente el 1 de enero (validado por NTP) si existe una cápsula
  /// sellada y aún no abierta del año anterior.
  final bool canOpenPreviousYear;

  final TimeCapsule? currentYearCapsule;
  final TimeCapsule? previousYearToOpen;
  final List<TimeCapsule> openedCapsules;

  bool get hasAnyAction =>
      canOpenPreviousYear || canWriteCurrentYear || openedCapsules.isNotEmpty;
}

/// Lógica de la Cápsula del Tiempo Anual (carta al futuro + comparativa del 1 de enero).
class TimeCapsuleService {
  TimeCapsuleService._();

  static const List<String> initialLetterPrompts = [
    '¿Qué es lo que más miedo te da intentar este año?',
    '¿Con quién esperas seguir hablando en diciembre?',
    '¿Qué meta te haría sentir realmente orgulloso al terminar el año?',
    '¿Qué hábito o pensamiento quieres dejar atrás este año?',
    '¿Qué le dirías a tu yo de dentro de 12 meses si hoy tuviera un día difícil?',
    '¿Qué lugar nuevo o experiencia te gustaría vivir antes de diciembre?',
  ];

  static const List<String> yearEndSummaryPrompts = [
    '¿Qué fue lo más inesperado que te pasó durante todo este año?',
    '¿Quién terminó siendo indispensable en tus días?',
    '¿Qué logro, grande o pequeño, te hizo sonreír más?',
    '¿Qué aprendiste sobre ti que no sabías cuando empezó el año?',
    'Si resumieras este año en una sola escena, ¿cuál sería?',
  ];

  static Future<TimeCapsuleStatus> evaluate(DateTime ntpNow) async {
    final all = await RynkDatabase.instance.getAllTimeCapsules();
    final currentYear = ntpNow.year;
    final previousYear = currentYear - 1;

    TimeCapsule? currentCap;
    TimeCapsule? prevCap;
    final opened = <TimeCapsule>[];

    for (final c in all) {
      if (c.year == currentYear) currentCap = c;
      if (c.year == previousYear) prevCap = c;
      if (c.isOpened) opened.add(c);
    }

    final isJanFirst = ntpNow.month == 1 && ntpNow.day == 1;
    final canOpenPrev = isJanFirst && prevCap != null && !prevCap.isOpened;
    final canWriteCurrent = currentCap == null;

    return TimeCapsuleStatus(
      currentYear: currentYear,
      canWriteCurrentYear: canWriteCurrent,
      canOpenPreviousYear: canOpenPrev,
      currentYearCapsule: currentCap,
      previousYearToOpen: canOpenPrev ? prevCap : null,
      openedCapsules: opened,
    );
  }

  static Future<TimeCapsule> sealCapsule({
    required int year,
    required String initialLetter,
    required DateTime sealedAt,
  }) async {
    final capsule = TimeCapsule(
      year: year,
      initialLetter: initialLetter.trim(),
      sealedAt: sealedAt,
    );
    await RynkDatabase.instance.insertTimeCapsule(capsule);
    return capsule;
  }

  static Future<TimeCapsule> openCapsuleWithSummary({
    required TimeCapsule previousCapsule,
    required String yearEndSummary,
    required DateTime openedAt,
  }) async {
    final cleaned = yearEndSummary.trim();
    await RynkDatabase.instance.openTimeCapsule(
      year: previousCapsule.year,
      yearEndSummary: cleaned,
      openedAt: openedAt,
    );
    return previousCapsule.copyWith(
      yearEndSummary: cleaned,
      openedAt: openedAt,
    );
  }
}
