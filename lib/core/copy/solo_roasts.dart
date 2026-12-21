import 'dart:math';

/// Generador de más de 1,000 frases sarcásticas y chistosas estilo Duolingo
/// cuando el usuario elige "Estoy solo" al registrar un momento.
class SoloRoastGenerator {
  SoloRoastGenerator._();

  static final Random _rng = Random();

  /// Frases clásicas directas (incluyendo las favoritas de Rynk).
  static const List<String> signatureClassics = [
    'Solito, ¿qué no tienes amigos?',
    'Estar solo está bien, pero con amigos mucho mejor.',
    'Modo lobo solitario activado. Al menos no tienes que compartir la comida.',
    '¿Solo otra vez? Tranqui, yo tampoco me invito a fiestas.',
    'Cita contigo mismo. Ojalá te caigas bien.',
    'Cero invitados, cero dramas. Igual un amigo no te haría daño.',
    'Tú, tu cámara y el eco de tus pensamientos. Poético... o preocupante.',
    'Aventura en solitario. Nadie podrá contradecir tu versión de la historia.',
    '¿Todos te cancelaron o ni avisaste? No respondas, ya sé la respuesta.',
    'Protagonista independiente... aunque un personaje secundario ayudaría.',
  ];

  /// 10 aperturas × 10 núcleos × 10 remates = 1,000 variantes combinatorias únicas
  /// + 10 clásicas = 1,010 frases distintas, todas naturales en español.
  static const List<String> _openings = [
    'Solito otra vez:',
    'Plan en solitario detectado:',
    'Anotado, vas solo:',
    '¿De verdad estás solo?',
    'Modo solitario confirmado:',
    'Sin compañía hoy:',
    'Solo contra el mundo:',
    'Cita VIP contigo mismo:',
    'Nivel de compañía: cero.',
    'Registrando momento individual:',
  ];

  static const List<String> _middles = [
    '¿qué no tienes amigos o hoy les diste descanso?',
    'estar solo está bien, pero con amigos es mucho mejor,',
    'al menos nadie te va a arruinar la foto con los ojos cerrados,',
    'no pasa nada, a veces la mejor compañía es el silencio,',
    'igual ahorras batería social para todo el mes,',
    'suena misterioso y profundo, aunque todos sabemos que te dio flojera avisar,',
    'tu constelación no juzga, pero yo sí un poquito,',
    'mínimo no tienes que negociar a dónde ir a comer,',
    'un poco dramático el asunto, pero respetable,',
    'la agenda de amistades se quedó en blanco hoy,',
  ];

  static const List<String> _closings = [
    '¡para la próxima invita a alguien!',
    'disfruta tu propia compañía (espero que te caigas bien).',
    'pero oye, igual cuenta para tu racha.',
    'te dejo el botón de "Agregar nueva amistad" por si acaso.',
    'al menos Rynk sí te hace caso todos los días.',
    'promete que algún día saldrás con alguien más.',
    'un 10 en independencia, un 0 en vida social.',
    'mientras no hables con la pared, todo bajo control.',
    'no te preocupes, las estrellas también brillan solas... a millones de kilómetros.',
    'sigue así y te voy a regalar un amigo imaginario en Navidad.',
  ];

  /// Total exacto de variantes distintas disponibles (1,010).
  static int get totalVariants =>
      signatureClassics.length +
      (_openings.length * _middles.length * _closings.length);

  /// Devuelve la frase exacta por índice [0 .. totalVariants - 1].
  static String byIndex(int index) {
    final safe = index.abs() % totalVariants;
    if (safe < signatureClassics.length) {
      return signatureClassics[safe];
    }
    final combo = safe - signatureClassics.length;
    final cIdx = combo % _closings.length;
    final mIdx = (combo ~/ _closings.length) % _middles.length;
    final oIdx = combo ~/ (_closings.length * _middles.length);
    return '${_openings[oIdx]} ${_middles[mIdx]} ${_closings[cIdx]}';
  }

  /// Elige una variante aleatoria entre las 1,010 disponibles.
  static String randomRoast() => byIndex(_rng.nextInt(totalVariants));
}
