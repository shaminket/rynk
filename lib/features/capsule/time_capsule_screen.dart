import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/services/astronaut_prefs_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/time_capsule_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../core/theme/rynk_theme_palette.dart';
import '../../data/models/time_capsule_model.dart';
import '../../shared/widgets/constellation_backdrop.dart';
import '../../shared/widgets/export_format_sheet.dart';
import '../../shared/widgets/rynk_heart.dart';
import '../astronaut/astronaut_avatar_widget.dart';

enum TimeCapsuleScreenMode {
  writeInitial,
  openPrevious,
  comparison,
  lockedInfo,
}

/// Pantalla de la Cápsula del Tiempo Anual de Rynk:
/// - Escritura guiada con preguntas rotativas en el globo del astronauta (tocar el globo
///   inserta la pregunta como título en el texto y enfoca el cursor justo debajo).
/// - Modal obligatorio de advertencia con cuenta regresiva de 3 segundos antes de sellar.
/// - Apertura el 1 de enero (validada con NTP) exigiendo primero el resumen real del año,
///   seguido de revelación animada lado a lado / arriba-abajo + tarjeta compartible en 6 formatos.
class TimeCapsuleScreen extends StatefulWidget {
  const TimeCapsuleScreen({
    super.key,
    required this.controller,
    required this.initialMode,
    this.capsule,
  });

  final RynkController controller;
  final TimeCapsuleScreenMode initialMode;
  final TimeCapsule? capsule;

  @override
  State<TimeCapsuleScreen> createState() => _TimeCapsuleScreenState();
}

class _TimeCapsuleScreenState extends State<TimeCapsuleScreen> {
  late TimeCapsuleScreenMode _mode;
  TimeCapsule? _capsule;

  final _textController = TextEditingController();
  final _textFocusNode = FocusNode();

  int _promptIndex = 0;
  Timer? _promptRotationTimer;
  bool _saving = false;
  bool _justUnlocked = false;

  List<String> get _activePrompts =>
      _mode == TimeCapsuleScreenMode.openPrevious
          ? TimeCapsuleService.yearEndSummaryPrompts
          : TimeCapsuleService.initialLetterPrompts;

  String get _currentPrompt =>
      _activePrompts[_promptIndex % _activePrompts.length];

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _capsule = widget.capsule;
    _startPromptRotation();
  }

  void _startPromptRotation() {
    _promptRotationTimer?.cancel();
    _promptRotationTimer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted) return;
      if (_mode == TimeCapsuleScreenMode.writeInitial ||
          _mode == TimeCapsuleScreenMode.openPrevious) {
        setState(() => _promptIndex = (_promptIndex + 1) % _activePrompts.length);
      }
    });
  }

  @override
  void dispose() {
    _promptRotationTimer?.cancel();
    _textController.dispose();
    _textFocusNode.dispose();
    super.dispose();
  }

  /// Tocar el globo de diálogo del astronauta inserta la pregunta como encabezado
  /// y coloca el cursor justo debajo para responder de inmediato.
  void _insertPromptIntoEditor() {
    FeedbackService.playCalendarHeartTap();
    final question = _currentPrompt;
    final currentText = _textController.text;
    final prefix = currentText.trim().isEmpty
        ? ''
        : (currentText.endsWith('\n\n')
            ? ''
            : (currentText.endsWith('\n') ? '\n' : '\n\n'));
    final inserted = '$prefix✦ $question\n';
    final newText = '$currentText$inserted';

    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newText.length),
    );
    _textFocusNode.requestFocus();
  }

  void _nextPromptManually() {
    FeedbackService.playCalendarHeartTap();
    setState(() => _promptIndex = (_promptIndex + 1) % _activePrompts.length);
  }

  Future<void> _onTapSealCapsule() async {
    final text = _textController.text.trim();
    if (text.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Escríbele al menos unas palabras a tu yo del futuro antes de sellar ✦',
          ),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _SealCountdownWarningDialog(),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    try {
      final year = widget.controller.referenceNow.year;
      final sealed = await widget.controller.sealTimeCapsule(
        year: year,
        initialLetter: text,
      );
      FeedbackService.playAchievementUnlocked();
      if (!mounted) return;
      setState(() {
        _capsule = sealed;
        _mode = TimeCapsuleScreenMode.lockedInfo;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cápsula $year sellada hasta el 1 de enero de ${year + 1} ✦',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo sellar la cápsula: $e')),
        );
      }
    }
  }

  Future<void> _onTapUnlockPreviousCapsule() async {
    final prev = _capsule;
    if (prev == null) return;
    final summary = _textController.text.trim();
    if (summary.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Escribe primero cómo fue realmente tu año para desbloquear tu carta anterior ✦',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final opened = await widget.controller.openTimeCapsule(
        previousCapsule: prev,
        yearEndSummary: summary,
      );
      FeedbackService.playAchievementUnlocked();
      if (!mounted) return;
      setState(() {
        _capsule = opened;
        _mode = TimeCapsuleScreenMode.comparison;
        _justUnlocked = true;
        _saving = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo abrir la cápsula: $e')),
        );
      }
    }
  }

  Future<void> _shareComparisonCard() async {
    final cap = _capsule;
    if (cap == null) return;
    final palette = widget.controller.cardStylePalette;
    final visor = widget.controller.visorConfig;

    await showMultiFormatExportSheet(
      context: context,
      sheetTitle: 'Compartir Cápsula ${cap.year}',
      filePrefix: 'rynk_capsula_${cap.year}',
      shareText: 'Mi Cápsula del Tiempo ${cap.year} en Rynk by ShaMynKet ✦',
      cardBuilder: (format) => _AdaptiveCapsuleExportCard(
        format: format,
        palette: palette,
        capsule: cap,
        visorConfig: visor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_mode) {
      TimeCapsuleScreenMode.writeInitial =>
        'Cápsula del Tiempo ${widget.controller.referenceNow.year}',
      TimeCapsuleScreenMode.openPrevious =>
        'Abrir Cápsula ${_capsule?.year ?? ''}',
      TimeCapsuleScreenMode.comparison =>
        'Comparativa ${_capsule?.year ?? ''}',
      TimeCapsuleScreenMode.lockedInfo =>
        'Cápsula ${_capsule?.year ?? ''} sellada',
    };

    return Scaffold(
      backgroundColor: RynkColors.pitchBlack,
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontSize: 18)),
        actions: [
          if (_mode == TimeCapsuleScreenMode.comparison && _capsule != null)
            IconButton(
              tooltip: 'Compartir tarjeta conmemorativa',
              onPressed: _shareComparisonCard,
              icon: const Icon(Icons.ios_share_rounded),
            ),
        ],
      ),
      body: ConstellationBackdrop(
        child: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 520),
            switchInCurve: Curves.easeOutCubic,
            child: switch (_mode) {
              TimeCapsuleScreenMode.writeInitial ||
              TimeCapsuleScreenMode.openPrevious =>
                _buildGuidedWritingLayout(),
              TimeCapsuleScreenMode.comparison => _buildComparisonLayout(),
              TimeCapsuleScreenMode.lockedInfo => _buildLockedInfoLayout(),
            },
          ),
        ),
      ),
    );
  }

  Widget _buildGuidedWritingLayout() {
    final isOpeningPrev = _mode == TimeCapsuleScreenMode.openPrevious;
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      key: ValueKey('capsule_write_$_mode'),
      builder: (context, constraints) {
        final isLandscape = constraints.maxWidth > constraints.maxHeight &&
            constraints.maxWidth >= 660;
        final astroSize = isLandscape
            ? (constraints.maxHeight * 0.44).clamp(150.0, 240.0)
            : (constraints.maxWidth * 0.34).clamp(120.0, 175.0);

        final astronautGuide = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AstronautAvatarWidget(
              mood: isOpeningPrev
                  ? AstronautMood.celebrando
                  : AstronautMood.normal,
              visorConfig: widget.controller.visorConfig,
              size: astroSize,
              enableFloatAnimation: true,
            ),
            const SizedBox(height: 10),
            // Globo interactivo: tocar inserta la pregunta directo en el editor
            GestureDetector(
              onTap: _insertPromptIntoEditor,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                child: Container(
                  key: ValueKey('prompt_$_promptIndex'),
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  decoration: BoxDecoration(
                    gradient: RynkColors.purpleCardGradient,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.8),
                      width: 1.4,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.24),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            size: 14,
                            color: RynkColors.lavenderSoft,
                          ),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'TOCA PARA INSERTAR ESTA PREGUNTA',
                              style: TextStyle(
                                color: RynkColors.lavenderGlow,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: _nextPromptManually,
                            borderRadius: BorderRadius.circular(12),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.refresh_rounded,
                                size: 16,
                                color: RynkColors.lavenderSoft,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '«$_currentPrompt»',
                        style: const TextStyle(
                          color: RynkColors.lavenderSoft,
                          fontSize: 13.8,
                          fontWeight: FontWeight.w800,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );

        final editorSection = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isOpeningPrev
                  ? 'Paso previo obligatorio: ¿cómo fue realmente tu ${_capsule?.year}?'
                  : 'Carta a tu yo de ${widget.controller.referenceNow.year + 1}',
              style: const TextStyle(
                color: RynkColors.textPrimary,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isOpeningPrev
                  ? 'Antes de revelar lo que escribiste al iniciar ${_capsule?.year}, narra cómo terminó siendo tu año en realidad.'
                  : 'Esta carta quedará sellada hasta el próximo 1 de enero. Toca el globo del astronauta si necesitas inspiración.',
              style: const TextStyle(
                color: RynkColors.textSecondary,
                fontSize: 12.8,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _textController,
              focusNode: _textFocusNode,
              maxLines: isLandscape ? 8 : 9,
              minLines: 6,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(fontSize: 15.5, height: 1.48),
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.all(16),
                hintText: isOpeningPrev
                    ? 'Escribe tu resumen real del año... (puedes tocar las preguntas del astronauta)'
                    : 'Querido yo del futuro...',
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving
                    ? null
                    : (isOpeningPrev
                        ? _onTapUnlockPreviousCapsule
                        : _onTapSealCapsule),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 16,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        isOpeningPrev
                            ? Icons.lock_open_rounded
                            : Icons.lock_clock_rounded,
                      ),
                label: Text(
                  isOpeningPrev
                      ? 'Guardar resumen y abrir Cápsula ${_capsule?.year}'
                      : 'Sellar Cápsula',
                ),
              ),
            ),
          ],
        );

        if (isLandscape) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  flex: 4,
                  child: SingleChildScrollView(child: astronautGuide),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 7,
                  child: SingleChildScrollView(child: editorSection),
                ),
              ],
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                children: [
                  astronautGuide,
                  const SizedBox(height: 18),
                  editorSection,
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildLockedInfoLayout() {
    final cap = _capsule;
    final nextYear = (cap?.year ?? widget.controller.referenceNow.year) + 1;
    final sealedDate = cap != null
        ? DateFormat("d 'de' MMMM yyyy", 'es_MX').format(cap.sealedAt)
        : '';

    return Center(
      key: const ValueKey('capsule_locked'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: RynkColors.purpleCardGradient,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: RynkColors.lavenderGlow.withValues(alpha: 0.55),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AstronautAvatarWidget(
                  mood: AstronautMood.celebrando,
                  visorConfig: widget.controller.visorConfig,
                  size: 145,
                  enableFloatAnimation: true,
                ),
                const SizedBox(height: 14),
                const Icon(
                  Icons.lock_clock_rounded,
                  color: RynkColors.lavenderSoft,
                  size: 30,
                ),
                const SizedBox(height: 10),
                Text(
                  'Cápsula ${cap?.year ?? ''} sellada y cifrada',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: RynkColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sellada el $sealedDate.\n\nSolo podrá abrirse exactamente el 1 de enero de $nextYear (validado por hora NTP). Ni antes ni después.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: RynkColors.textSecondary,
                    fontSize: 13.5,
                    height: 1.48,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Volver al espacio'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildComparisonLayout() {
    final cap = _capsule;
    if (cap == null) return const SizedBox.shrink();

    final sealedStr =
        DateFormat("d 'de' MMM yyyy", 'es_MX').format(cap.sealedAt);
    final openedStr = cap.openedAt != null
        ? DateFormat("d 'de' MMM yyyy", 'es_MX').format(cap.openedAt!)
        : '1 de ene ${cap.year + 1}';

    final initialCard = _CapsuleLetterPanel(
      badge: 'AL INICIAR ${cap.year}',
      dateLabel: 'Sellada el $sealedStr',
      body: cap.initialLetter,
      accent: RynkColors.purpleBright,
      icon: Icons.mail_lock_outlined,
    );

    final summaryCard = _CapsuleLetterPanel(
      badge: 'CÓMO FUE EN REALIDAD',
      dateLabel: 'Abierta el $openedStr',
      body: cap.yearEndSummary ?? '',
      accent: RynkColors.electricBlue,
      icon: Icons.auto_awesome_rounded,
    );

    return LayoutBuilder(
      key: const ValueKey('capsule_comparison'),
      builder: (context, constraints) {
        final isLandscape = constraints.maxWidth > constraints.maxHeight &&
            constraints.maxWidth >= 660;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: isLandscape ? 980 : 620),
              child: Column(
                children: [
                  if (_justUnlocked)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        gradient: RynkColors.purpleCardGradient,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: RynkColors.lavenderGlow.withValues(alpha: 0.7),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            color: RynkColors.lavenderSoft,
                            size: 18,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '¡Cápsula desbloqueada! Mira cuánto cambió tu historia ✦',
                              style: TextStyle(
                                color: RynkColors.lavenderSoft,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (isLandscape)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: initialCard),
                        const SizedBox(width: 16),
                        Expanded(child: summaryCard),
                      ],
                    )
                  else ...[
                    initialCard,
                    const SizedBox(height: 14),
                    summaryCard,
                  ],
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _shareComparisonCard,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 16,
                        ),
                      ),
                      icon: const Icon(Icons.share_rounded),
                      label: const Text(
                        'Compartir tarjeta conmemorativa (6 formatos)',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CapsuleLetterPanel extends StatelessWidget {
  const _CapsuleLetterPanel({
    required this.badge,
    required this.dateLabel,
    required this.body,
    required this.accent,
    required this.icon,
  });

  final String badge;
  final String dateLabel;
  final String body;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: RynkColors.surfaceCard.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  badge,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            dateLabel,
            style: const TextStyle(
              color: RynkColors.textMuted,
              fontSize: 11.5,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: const TextStyle(
              color: RynkColors.textPrimary,
              fontSize: 14.5,
              height: 1.52,
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal obligatorio de advertencia con cuenta regresiva visible de 3 segundos (3... 2... 1...)
/// antes de habilitar el botón "Aceptar y Sellar".
class _SealCountdownWarningDialog extends StatefulWidget {
  const _SealCountdownWarningDialog();

  @override
  State<_SealCountdownWarningDialog> createState() =>
      _SealCountdownWarningDialogState();
}

class _SealCountdownWarningDialogState
    extends State<_SealCountdownWarningDialog> {
  int _secondsLeft = 3;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        t.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = _secondsLeft == 0;
    return AlertDialog(
      backgroundColor: RynkColors.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
          color: RynkColors.purpleBright.withValues(alpha: 0.72),
        ),
      ),
      title: const Row(
        children: [
          Icon(Icons.lock_clock_rounded, color: RynkColors.lavenderSoft),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Antes de sellar tu cápsula',
              style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
      content: const Text(
        'Tu cápsula quedará cifrada y bloqueada. Solo podrá abrirse exactamente el 1 de enero del próximo año (ni antes ni después). Asegúrate de seguir aquí ese día.',
        style: TextStyle(
          color: RynkColors.textSecondary,
          fontSize: 13.8,
          height: 1.48,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text(
            'Seguir editando',
            style: TextStyle(color: RynkColors.textMuted),
          ),
        ),
        FilledButton(
          onPressed: ready ? () => Navigator.of(context).pop(true) : null,
          child: Text(
            ready ? 'Aceptar y Sellar' : 'Aceptar y Sellar ($_secondsLeft...)',
          ),
        ),
      ],
    );
  }
}

/// Tarjeta conmemorativa adaptable a los 6 formatos de exportación (`9:16`, `16:9`, `21:9`, `4:3`, `3:4`, `1:1`).
class _AdaptiveCapsuleExportCard extends StatelessWidget {
  const _AdaptiveCapsuleExportCard({
    required this.format,
    required this.palette,
    required this.capsule,
    required this.visorConfig,
  });

  final RynkExportFormat format;
  final RynkThemePalette palette;
  final TimeCapsule capsule;
  final AstronautVisorConfig visorConfig;

  @override
  Widget build(BuildContext context) {
    final isWide = format.isWide;
    return Container(
      decoration: BoxDecoration(
        gradient: palette.cardGradient,
        border: Border.all(
          color: palette.glow.withValues(alpha: 0.45),
          width: 2,
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 36 : 28,
        vertical: isWide ? 24 : 32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              MetallicPurpleHeart(size: 20, baseColor: palette.accent),
              const SizedBox(width: 8),
              Text(
                'CÁPSULA DEL TIEMPO ${capsule.year}',
                style: TextStyle(
                  color: palette.glow,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.6,
                ),
              ),
              const Spacer(),
              AstronautAvatarWidget(
                mood: AstronautMood.celebrando,
                visorConfig: visorConfig,
                size: isWide ? 54 : 62,
                enableFloatAnimation: false,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: isWide
                ? Row(
                    children: [
                      Expanded(
                        child: _ExportQuoteBox(
                          label: 'LO QUE ESCRIBÍ AL INICIAR',
                          text: capsule.initialLetter,
                          accent: palette.accent,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _ExportQuoteBox(
                          label: 'CÓMO FUE EN REALIDAD',
                          text: capsule.yearEndSummary ?? '',
                          accent: palette.glow,
                        ),
                      ),
                    ],
                  )
                : Column(
                    children: [
                      Expanded(
                        child: _ExportQuoteBox(
                          label: 'LO QUE ESCRIBÍ AL INICIAR',
                          text: capsule.initialLetter,
                          accent: palette.accent,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: _ExportQuoteBox(
                          label: 'CÓMO FUE EN REALIDAD',
                          text: capsule.yearEndSummary ?? '',
                          accent: palette.glow,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          Text(
            'RYNK · BY SHAMYNKET · rynk.shaminket.com',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: palette.glow.withValues(alpha: 0.78),
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExportQuoteBox extends StatelessWidget {
  const _ExportQuoteBox({
    required this.label,
    required this.text,
    required this.accent,
  });

  final String label;
  final String text;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.48)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: accent,
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 8,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                height: 1.42,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
