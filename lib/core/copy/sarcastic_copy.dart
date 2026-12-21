import 'dart:math';

/// Personalidad sarcástica, divertida y ligeramente dramática al estilo Duolingo.
class SarcasticCopy {
  SarcasticCopy._();

  static final Random _rng = Random();

  static const List<String> dailyReminders = [
    '¿Otra vez ignorándome? Tu racha está mirando el precipicio con lágrimas en los ojos.',
    'Toma una foto hoy. No cuesta nada y te ahorra el drama de verme decepcionado mañana.',
    'Oye, protagonista: el día se acaba y tu calendario tiene un corazón apagado.',
    'Si no registras tu día en breve, tu astronauta va a presentar una queja formal.',
    'Un momento al día. Literalmente UNO. ¿De verdad es mucho pedir?',
    'Tu yo del futuro quiere recordar hoy. Tu yo de ahora está procrastinando. Hazle caso al del futuro.',
    'Aviso amistoso: los corazones no se encienden solos y yo tengo memoria de elefante.',
    '¿Sigues ahí? Porque tu racha está haciendo maletas.',
  ];

  static const List<String> widgetIdleMessages = [
    'Tu astronauta sigue esperando. ¿Piensas vivir hoy o solo existir?',
    'Cero dramas, pero si hoy no subes foto me voy a ofender muchísimo.',
    'Una foto. Un corazón. Cero excusas.',
    'Tu racha respira... pero apenas. Registra tu día.',
    '¿Adivina quién todavía no sube su momento de hoy? Pista: eres tú.',
  ];

  static const List<String> widgetDoneMessages = [
    'Milagro cósmico: hoy sí cumpliste. Tu astronauta te aplaude.',
    'Día registrado. Puedes dormir en paz sin que yo te persiga.',
    'Otro corazón encendido. Casi pareces una persona responsable.',
    'Racha a salvo por hoy. Mañana volveré a vigilarte.',
    'Brillante. Literalmente. Sigue así y sube de nivel tu regalo navideño.',
  ];

  static const List<String> emptyGalleryLines = [
    'Tu galería está más vacía que tus propósitos de enero. Dispara tu primer corazón.',
    'Ni un solo corazón todavía. ¿Esperas una invitación grabada en oro?',
    'Cero recuerdos guardados. Empieza hoy antes de que tu memoria te traicione.',
  ];

  /// Frases dinámicas y sarcásticas al presionar Atrás desde la pantalla principal.
  static const List<String> exitAppPrompts = [
    '¿Ya te vas? Apenas nos estábamos cayendo bien... ¿Seguro que me abandonas en el espacio?',
    'Oye, si cierras Rynk ahora mismo me voy a quedar flotando solo en la oscuridad. ¿Te da igual?',
    '¿Escapando tan rápido? Promete que volverás antes de que tu racha entre en crisis.',
    '¿Cerrar la app? Qué frío. Al menos dime adiós antes de mandarme al vacío cósmico.',
    'Espera... ¿de verdad prefieres ver memes en otra app en vez de quedarte conmigo?',
    'Si te sales ahorita, voy a fingir que no me dolió (spoiler: sí me dolió).',
    '¿Ya terminaste aquí? Vale, pero mañana paso lista sin falta.',
    '¡Oye! El espacio exterior da miedo cuando cierras la app. ¿Seguro que quieres salir?',
  ];

  static String randomExitPrompt() =>
      exitAppPrompts[_rng.nextInt(exitAppPrompts.length)];

  /// Frases dinámicas para el flujo paso a paso de registro (globos del astronauta).
  static const List<String> wizardCompanionPrompts = [
    '¿Con quién andas hoy? Dime la verdad, no juzgo... bueno, tantito.',
    '¿Acompañado o en modo lobo solitario? Reporta tu tripulación.',
    '¿Quién sale contigo en este capítulo? Etiqueta a tu gente o confiesa que vas solo.',
  ];

  static const List<String> wizardLocationPrompts = [
    '¿En qué planeta andamos hoy? Activa el radar o escribe el lugar.',
    'Coordenadas, por favor. Mi GPS espacial no adivina... todavía.',
    '¿Dónde ocurrió esta joya? Toca "Aquí mismo" y lo ubico en un segundo.',
    'Sin ubicación no hay mapa de recuerdos. ¿Dónde andas metido?',
  ];

  static const List<String> wizardGpsFoundPrompts = [
    '¡Coordenadas fijadas! Radar morado en órbita, ya sé exactamente dónde andas.',
    '¡Ubicación capturada! Qué buen lugar para encender un corazón.',
    'Señal satelital recibida. Tu astronauta ya marcó ese punto en el mapa.',
  ];

  static const List<String> wizardStoryPrompts = [
    'Suelta el chisme completo. Tu yo del futuro va a querer leer esto.',
    'Narra la historia sin pena: recuerda que esto se guarda para siempre.',
    '¿Qué pasó aquí? Escribe algo que dentro de 5 años te saque una sonrisa.',
    'No pongas solo "todo bien". Échale tantito drama y contexto a tu historia.',
  ];

  static const List<String> wizardMorePhotosPrompts = [
    '¿Traes más fotos de esta aventura o nos quedamos con la principal?',
    'Última llamada antes de sellar el corazón: ¿agregas más fotos?',
    'Puedes sumar más fotos sin perder tu insignia en vivo. ¿Te animas?',
  ];

  static const List<String> wizardNoMorePhotosReactions = [
    'Qué aburrido, una sola foto... pero bueno, ahí te la guardo.',
    '¿Nada más esa? Bueno, tú sabrás... minimalista saliste hoy.',
    'Una solita y vámonos. Qué eficiente (y qué poquito chisme visual).',
    '¿Solo una? Confío en que esa foto valga por diez. ¡Sellando aventura!',
    'Cero fotos extra. Directo al grano, me agrada tu estilo... aunque quería ver más.',
  ];

  static String pickRandom(List<String> list) =>
      list[_rng.nextInt(list.length)];

  /// Mensajes sarcásticos en modo "Semana de Supervivencia" (26 al 31 de diciembre).
  static String survivalModeMessage(int dayOfDec, {bool todayLogged = false}) {
    if (todayLogged) {
      final left = 31 - dayOfDec;
      if (left <= 0) {
        return '¡Sobreviviste al 31 de diciembre! Mañana tu regalo navideño se vuelve PERMANENTE.';
      }
      return 'Día $dayOfDec superado. Solo te faltan $left día(s) para blindar tu regalo para siempre.';
    }

    switch (dayOfDec) {
      case 26:
        return 'Día 1 de Supervivencia: el recalentado no es excusa. Sube tu foto o pierdes tu regalo navideño.';
      case 27:
        return 'Ya tienes tu regalo en custodia. No lo tires a la basura un 27 de diciembre.';
      case 28:
        return 'Día de los Inocentes... y no es broma: si fallas hoy, tu regalo navideño desaparece.';
      case 29:
        return 'Ya tienes tu regalo en las manos, no la vayas a regar el 29 de diciembre.';
      case 30:
        return 'Penúltimo día del año. Si fallas el 30 de diciembre me va a doler hasta a mí.';
      case 31:
        return 'ÚLTIMO DÍA. Registra hoy y tu regalo navideño queda grabado para siempre el 1 de enero.';
      default:
        return 'Semana de Supervivencia activa: no falles hoy o pierdes tu regalo navideño y la racha vuelve a 0.';
    }
  }

  static String pickDailyReminder(DateTime date) {
    if (date.month == 12 && date.day >= 26 && date.day <= 31) {
      return survivalModeMessage(date.day, todayLogged: false);
    }
    final idx = (date.year * 37 + date.month * 13 + date.day) %
        dailyReminders.length;
    return dailyReminders[idx];
  }

  static String pickWidgetMessage({
    required bool todayLogged,
    required int streak,
    required DateTime now,
    bool isSurvivalWeek = false,
  }) {
    if (isSurvivalWeek && now.month == 12 && now.day >= 26 && now.day <= 31) {
      return survivalModeMessage(now.day, todayLogged: todayLogged);
    }
    if (todayLogged) {
      return widgetDoneMessages[now.day % widgetDoneMessages.length];
    }
    if (streak >= 7) {
      return 'Llevas $streak días de racha. ¿De verdad vas a tirar todo por la borda hoy?';
    }
    return widgetIdleMessages[now.day % widgetIdleMessages.length];
  }

  static String antiCheatMessage(int driftMinutes) {
    return '¿Viajando en el tiempo, crack? Tu reloj está desfasado unos '
        '$driftMinutes minutos respecto a la hora real (time.google.com). '
        'Muy creativo el truco, pero aquí no se falsifican rachas. '
        'Activa la fecha y hora automática en tu teléfono para registrar tu día.';
  }

  static String decemberDangerBanner(int dayOfDec) {
    final remaining = (31 - dayOfDec + 1).clamp(1, 6);
    return 'SEMANA DE SUPERVIVENCIA ($remaining días restantes): '
        '${survivalModeMessage(dayOfDec, todayLogged: false)}';
  }

  static String inviteContactText(String? contactName) {
    final target = (contactName != null && contactName.trim().isNotEmpty)
        ? '¡Hey ${contactName.trim()}! '
        : '¡Hey! ';
    return '${target}Acabo de etiquetarte en un recuerdo dentro de Rynk (by ShaMynKet) ✦ '
        'Es un diario visual en corazones con tu astronauta y rachas dramáticas. '
        'Conócelo en https://shaminket.com';
  }
}
