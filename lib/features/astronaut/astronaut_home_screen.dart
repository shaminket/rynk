import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/copy/sarcastic_copy.dart';
import '../../core/services/app_update_service.dart';
import '../../core/services/astronaut_prefs_service.dart';
import '../../core/services/christmas_gift_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/onboarding_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../shared/widgets/oxygen_tank_widget.dart';
import '../../shared/widgets/rynk_heart.dart';
import '../../shared/widgets/special_date_banner.dart';
import '../capsule/time_capsule_screen.dart';
import '../gallery/moment_viewer_screen.dart';
import 'achievements_sheet.dart';
import 'astronaut_avatar_widget.dart';
import 'edge_wave_indicators.dart';
import 'streak_heart_universe.dart';
import 'visor_editor_sheet.dart';

/// Pantalla Principal minimalista de Rynk:
/// - Únicamente: Astronauta protagonista con planetas-corazón, contador animado de racha,
///   botón minimalista de líneas de Configuración y ondas flotantes configurables en los 4 bordes.
/// - Navegación en cruz 100% fluida:
///   Izquierda -> Cámara · Derecha -> Galería · Abajo -> Calendario · Arriba -> Rynkear / Resúmenes.
class AstronautHomeScreen extends StatefulWidget {
  const AstronautHomeScreen({
    super.key,
    required this.controller,
    required this.onOpenCapture,
    required this.onOpenGallery,
    required this.onOpenCalendar,
    required this.onOpenSettings,
    required this.onOpenSummaries,
  });

  final RynkController controller;
  final VoidCallback onOpenCapture;
  final VoidCallback onOpenGallery;
  final VoidCallback onOpenCalendar;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenSummaries;

  @override
  State<AstronautHomeScreen> createState() => _AstronautHomeScreenState();
}

class _AstronautHomeScreenState extends State<AstronautHomeScreen>
    with TickerProviderStateMixin {
  String? _speechBubble;
  int _tapCount = 0;
  int _gratitudeSeed = 0;
  bool _onboardingDialogShown = false;
  int _updateHighlightIndex = 0;
  bool _updateWelcomeSoundPlayed = false;

  late final AnimationController _streakAnimCtrl;
  late final AnimationController _universeOrbitCtrl;
  late final AnimationController _newPlanetAnimCtrl;
  late final AnimationController _wavePulseCtrl;

  int _lastObservedMomentEventId = 0;
  bool _highlightNewestPlanet = false;
  bool _celebrationOverride = false;
  Timer? _celebrationTimer;

  @override
  void initState() {
    super.initState();
    _streakAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _universeOrbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 32),
    )..repeat();

    _wavePulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat();

    _newPlanetAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
      value: 1.0,
    );

    _lastObservedMomentEventId = widget.controller.momentSavedEventId;
    widget.controller.addListener(_onControllerUpdated);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybePromptInitialVisor();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdated);
    _celebrationTimer?.cancel();
    _streakAnimCtrl.dispose();
    _universeOrbitCtrl.dispose();
    _wavePulseCtrl.dispose();
    _newPlanetAnimCtrl.dispose();
    super.dispose();
  }

  void _onControllerUpdated() {
    final currentEventId = widget.controller.momentSavedEventId;
    final banner = widget.controller.consumePendingAstronautBanner();
    if (currentEventId > _lastObservedMomentEventId) {
      _lastObservedMomentEventId = currentEventId;
      _triggerNewPlanetCelebration(overridePhrase: banner);
      return;
    }
    if (banner != null && mounted) {
      setState(() => _speechBubble = banner);
    }
  }

  void _triggerNewPlanetCelebration({String? overridePhrase}) {
    if (!mounted) return;
    FeedbackService.playNewHeartPlanet();
    final days = widget.controller.streak.currentStreak;
    _gratitudeSeed++;

    final String phrase;
    if (days <= 1) {
      phrase =
          '¡Nuestro primer planeta-corazón! Gracias por no dejarme flotando solo aquí arriba ✦';
    } else {
      final celebrationPool = <String>[
        '¡Otro planeta-corazón! Gracias por no dejarme flotando solo aquí arriba ✦',
        'Ya somos $days planetas... prometo no ponerme cursi, pero gracias.',
        'Se siente mucho menos vacío el espacio contigo. Gracias por el día $days ✦',
        'Planeta #$days en órbita. Qué buen equipo hacemos en esta galaxia.',
        'Gracias por volver hoy. Ya tengo $days planetas-corazón haciéndome compañía.',
      ];
      phrase = celebrationPool[_gratitudeSeed % celebrationPool.length];
    }

    _celebrationTimer?.cancel();
    setState(() {
      _highlightNewestPlanet = true;
      _celebrationOverride = true;
      _speechBubble = overridePhrase ?? phrase;
    });
    _newPlanetAnimCtrl.forward(from: 0);

    _celebrationTimer = Timer(const Duration(seconds: 6), () {
      if (!mounted) return;
      setState(() {
        _celebrationOverride = false;
        _highlightNewestPlanet = false;
      });
    });
  }

  bool get _isShowingUpdateHighlights {
    final w = widget.controller.welcomeExperience;
    return w.type == WelcomeExperienceType.updateHighlights &&
        w.highlights.isNotEmpty;
  }

  bool get _isShowingRemoteUpdate =>
      !_isShowingUpdateHighlights && widget.controller.availableUpdate != null;

  void _advanceUpdateHighlight() {
    final highlights = widget.controller.welcomeExperience.highlights;
    if (highlights.isEmpty) return;
    FeedbackService.playCalendarHeartTap();
    if (_updateHighlightIndex + 1 < highlights.length) {
      setState(() => _updateHighlightIndex++);
    } else {
      setState(() {
        _updateHighlightIndex = 0;
        _speechBubble = null;
      });
      widget.controller.completeWelcomeExperience();
    }
  }

  Future<void> _openTimeCapsuleScreen() async {
    final cap = widget.controller.timeCapsuleStatus;
    if (cap.canOpenPreviousYear && cap.previousYearToOpen != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TimeCapsuleScreen(
            controller: widget.controller,
            initialMode: TimeCapsuleScreenMode.openPrevious,
            capsule: cap.previousYearToOpen,
          ),
        ),
      );
      return;
    }
    if (cap.canWriteCurrentYear) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TimeCapsuleScreen(
            controller: widget.controller,
            initialMode: TimeCapsuleScreenMode.writeInitial,
          ),
        ),
      );
      return;
    }
    if (cap.openedCapsules.isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TimeCapsuleScreen(
            controller: widget.controller,
            initialMode: TimeCapsuleScreenMode.comparison,
            capsule: cap.openedCapsules.first,
          ),
        ),
      );
      return;
    }
    if (cap.currentYearCapsule != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TimeCapsuleScreen(
            controller: widget.controller,
            initialMode: TimeCapsuleScreenMode.lockedInfo,
            capsule: cap.currentYearCapsule,
          ),
        ),
      );
    }
  }

  Future<void> _maybePromptInitialVisor() async {
    if (_isShowingUpdateHighlights && !_updateWelcomeSoundPlayed) {
      _updateWelcomeSoundPlayed = true;
      FeedbackService.playAchievementUnlocked();
      return;
    }
    final banner = widget.controller.consumePendingAstronautBanner();
    if (banner != null && mounted) {
      setState(() => _speechBubble = banner);
    }
    if (_onboardingDialogShown || !mounted) return;
    final cfg = widget.controller.visorConfig;
    if (cfg.isEmpty && !cfg.onboardingPrompted) {
      _onboardingDialogShown = true;
      await AstronautPrefsService.markOnboardingPrompted();
      if (!mounted) return;
      setState(() {
        _speechBubble =
            '¡Hola! Mantén presionado mi casco para poner tu foto o un emoji dentro 🚀';
      });
    }
  }

  Widget _buildInteractiveSpeechBubble({
    required Color accent,
    required double maxWidth,
    required bool centered,
  }) {
    if (_isShowingUpdateHighlights) {
      final highlights = widget.controller.welcomeExperience.highlights;
      final idx = _updateHighlightIndex.clamp(0, highlights.length - 1);
      final isLast = idx + 1 >= highlights.length;
      final text = highlights[idx];
      return GestureDetector(
        onTap: _advanceUpdateHighlight,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: Container(
            key: ValueKey('update_highlight_$idx'),
            constraints: BoxConstraints(maxWidth: maxWidth),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: RynkColors.purpleCardGradient,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: RynkColors.lavenderGlow.withValues(alpha: 0.78),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: RynkColors.purpleBright.withValues(alpha: 0.25),
                  blurRadius: 14,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: centered
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  textAlign: centered ? TextAlign.center : TextAlign.start,
                  style: const TextStyle(
                    color: RynkColors.lavenderSoft,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isLast
                      ? 'NOVEDAD ${idx + 1}/${highlights.length} · TOCA PARA CERRAR ✦'
                      : 'NOVEDAD ${idx + 1}/${highlights.length} · TOCA PARA SEGUIR ✦',
                  style: const TextStyle(
                    color: RynkColors.electricBlue,
                    fontSize: 9.8,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_isShowingRemoteUpdate) {
      final update = widget.controller.availableUpdate!;
      return Container(
        key: ValueKey('remote_update_${update.latestVersion}'),
        constraints: BoxConstraints(maxWidth: maxWidth),
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 10),
        decoration: BoxDecoration(
          gradient: RynkColors.purpleCardGradient,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: RynkColors.electricBlue.withValues(alpha: 0.78),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: RynkColors.purpleBright.withValues(alpha: 0.25),
              blurRadius: 14,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: centered
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            Text(
              '¡Nueva actualización v${update.latestVersion} lista! 🚀',
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: const TextStyle(
                color: RynkColors.lavenderSoft,
                fontSize: 12.8,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              update.notes,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: RynkColors.textSecondary,
                fontSize: 11.8,
                height: 1.32,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: centered ? WrapAlignment.center : WrapAlignment.start,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () =>
                      AppUpdateService.openExternalUrl(update.downloadUrl),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    minimumSize: const Size(0, 32),
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 15),
                  label: const Text('Descargar actualización'),
                ),
                TextButton(
                  onPressed: widget.controller.dismissAvailableUpdate,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 30),
                  ),
                  child: const Text(
                    'Ahora no',
                    style: TextStyle(
                      color: RynkColors.textMuted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: Container(
        key: ValueKey(_speechBubble),
        constraints: BoxConstraints(maxWidth: maxWidth),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: RynkColors.surfaceCard.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: accent.withValues(alpha: 0.65)),
        ),
        child: Text(
          _speechBubble ?? '',
          textAlign: centered ? TextAlign.center : TextAlign.start,
          style: const TextStyle(
            color: RynkColors.lavenderSoft,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
      ),
    );
  }

  void _onTapFloatingOxygenTank() {
    HapticFeedback.lightImpact();
    final ox = widget.controller.oxygenTank;
    final pct = (ox.fillProgress * 100).round();
    final String message;
    if (ox.isChristmasLockout) {
      message =
          'Semana de Supervivencia (25 al 31 de dic): los tanques de oxígeno no aplican esta semana. ¡Aquí depende 100% de tu racha!';
    } else if (ox.tanksAvailable >= ox.maxTanks) {
      message =
          '¡Oxígeno al máximo! Tienes ${ox.tanksAvailable} tanques listos para salvarte la racha si algún día fallas ✦';
    } else if (ox.tanksAvailable > 0) {
      message =
          'Tienes ${ox.tanksAvailable} tanque listo para salvarte la racha. El siguiente va al $pct%: te faltan ${ox.daysRemainingForNext} día${ox.daysRemainingForNext == 1 ? '' : 's'} en vivo para llenarlo ✦';
    } else {
      message =
          'Tanque al $pct%: te faltan ${ox.daysRemainingForNext} día${ox.daysRemainingForNext == 1 ? '' : 's'} en vivo para llenarlo ✦';
    }
    setState(() {
      _speechBubble = message;
    });
  }

  void _onTapAstronaut() {
    if (_isShowingUpdateHighlights) {
      _advanceUpdateHighlight();
      return;
    }
    final streak = widget.controller.streak;
    final now = widget.controller.referenceNow;
    final days = streak.currentStreak;
    _tapCount++;

    final sarcasticPool = <String>[
      SarcasticCopy.pickWidgetMessage(
        todayLogged: streak.todayLogged,
        streak: days,
        now: now,
        isSurvivalWeek: streak.isSurvivalWeek,
      ),
      if (streak.todayLogged) ...[
        'Hoy sí cumpliste. Me quito el casco... bueno no, me quedo sin oxígeno.',
        'Tu corazón de hoy ya brilla. Mañana no te hagas pato.',
        'Racha de $days día${days == 1 ? '' : 's'}. Casi pareces persona responsable.',
      ] else ...[
        '¿Me tocas a mí pero no deslizas a la cámara? Prioridades raras, eh.',
        'Aquí flotando esperando tu foto del día. No tengo prisa, solo oxígeno limitado.',
        'Un corazón al día mantiene el drama lejos. ¡Desliza a la cámara ya!',
      ],
    ];

    final gratitudePool = days > 0
        ? <String>[
            'Hoy me acompañan $days planeta${days == 1 ? '' : 's'}-corazón gracias a ti. Se agradece no flotar solo ✦',
            'Ya somos $days planetas en órbita... prometo no ponerme cursi, pero gracias.',
            'Se siente mucho menos vacío el espacio con tus $days planeta${days == 1 ? '' : 's'}-corazón. Gracias por seguir aquí.',
            'Cada que miro estos $days planetas recuerdo que no me abandonaste en el espacio. ¡Gracias!',
          ]
        : <String>[
            'El espacio está vacío hoy (0 planetas-corazón). Desliza a la cámara y acompáñame un rato.',
            'Sin planetas-corazón se siente enorme este vacío... ¿creamos el primero hoy?',
          ];

    final showGratitude = _tapCount.isEven;
    final chosen = showGratitude
        ? gratitudePool[(_tapCount ~/ 2) % gratitudePool.length]
        : sarcasticPool[(_tapCount ~/ 2) % sarcasticPool.length];

    setState(() {
      _speechBubble = chosen;
    });
  }

  Future<void> _openVisorEditor(AstronautMood mood) async {
    final updated = await showVisorEditorSheet(
      context,
      current: widget.controller.visorConfig,
      mood: mood,
    );
    if (updated != null) {
      widget.controller.updateVisorConfig(updated);
      if (mounted) {
        setState(() {
          _speechBubble = '¡Nuevo look en el casco! Ahora sí somos equipo ✦';
        });
      }
    }
  }

  void _showProgressAndSealsSheet(BuildContext context) {
    final streak = widget.controller.streak;
    final gift = streak.christmasGift;
    final now = widget.controller.referenceNow;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: RynkColors.obsidian,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: RynkColors.borderSubtle,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Text(
                    'Tu progreso espacial',
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  Chip(
                    backgroundColor: RynkColors.surfaceElevated,
                    side: const BorderSide(color: RynkColors.purpleBright),
                    label: Text(
                      '${streak.currentStreak} días',
                      style: const TextStyle(
                        color: RynkColors.lavenderSoft,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: RynkColors.purpleCardGradient,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: gift.isInCustody
                        ? RynkColors.lavenderGlow
                        : RynkColors.purpleBright.withValues(alpha: 0.6),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          gift.isRevoked
                              ? Icons.heart_broken_rounded
                              : Icons.card_giftcard_rounded,
                          color: gift.isRevoked
                              ? RynkColors.electricBlue
                              : RynkColors.lavenderSoft,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Regalo Navideño ${now.year} · ${ChristmasGiftService.tierName(gift.currentTier)}',
                            style: const TextStyle(
                              color: RynkColors.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      gift.isInCustody
                          ? 'En custodia (Semana de Supervivencia 25-31 dic). No falles ningún día o se revoca antes del 1 de enero.'
                          : gift.isRevoked
                              ? 'Regalo revocado en la Semana de Supervivencia. El próximo año tendrás una nueva edición única.'
                              : 'Edición ${gift.edition.editionName}. Al llegar al 25 de diciembre con racha activa escalas entre Chispa, Órbita, Nebulosa, Galaxia y Supernova.',
                      style: const TextStyle(
                        color: RynkColors.textSecondary,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: ChristmasGiftTier.values
                          .where((t) => t != ChristmasGiftTier.none)
                          .map((tier) {
                        final minDays =
                            ChristmasGiftService.minDaysForTier(tier);
                        final reached = streak.currentStreak >= minDays;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: reached
                                ? RynkColors.purplePrimary
                                    .withValues(alpha: 0.35)
                                : RynkColors.obsidian,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: reached
                                  ? RynkColors.lavenderGlow
                                  : RynkColors.borderSubtle,
                            ),
                          ),
                          child: Text(
                            '${ChristmasGiftService.tierName(tier)} (${minDays}d+)',
                            style: TextStyle(
                              color: reached
                                  ? RynkColors.lavenderSoft
                                  : RynkColors.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'COLECCIÓN DE SELLOS ANUALES',
                style: TextStyle(
                  color: RynkColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              if (gift.permanentHistory.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: RynkColors.surfaceCard,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: RynkColors.borderSubtle),
                  ),
                  child: const Text(
                    'Aún no tienes sellos permanentes. Sobrevive del 25 al 31 de diciembre con tu racha viva para sellar tu primera edición el 1 de enero.',
                    style: TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: gift.permanentHistory
                      .map(
                        (award) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: RynkColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: RynkColors.purpleBright),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '✦ ${award.year} · ${ChristmasGiftService.tierName(award.tier)}',
                                style: const TextStyle(
                                  color: RynkColors.lavenderSoft,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${award.edition.editionName} (${award.streakDaysAtChristmas}d)',
                                style: const TextStyle(
                                  color: RynkColors.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final streak = widget.controller.streak;
    final now = widget.controller.referenceNow;
    final todayEvent = widget.controller.todayEvent;
    final baseMood = AstronautMood.fromStatus(
      streak: streak,
      now: now,
      isAnniversaryMode: widget.controller.isAnniversaryMode,
    );
    final mood = (_celebrationOverride ||
            _isShowingUpdateHighlights ||
            _isShowingRemoteUpdate)
        ? AstronautMood.celebrando
        : baseMood;
    final capsuleStatus = widget.controller.timeCapsuleStatus;
    final accent = todayEvent?.accentColor ?? RynkColors.purpleBright;
    final showDecDanger = now.month == 12 &&
        now.day >= 26 &&
        streak.christmasGift.isInCustody &&
        !streak.todayLogged;
    final dateText = DateFormat("EEE d MMM", 'es_MX').format(now);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscape = constraints.maxWidth > constraints.maxHeight;

        return Stack(
          fit: StackFit.expand,
          children: [
            // 1. Universo evolutivo de planetas-corazón (1 por cada día de racha)
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _newPlanetAnimCtrl,
                builder: (context, _) {
                  return StreakHeartUniverse(
                    orbitAnimation: _universeOrbitCtrl,
                    streakDays: streak.currentStreak,
                    newPlanetProgress: _newPlanetAnimCtrl.value,
                    highlightNewest: _highlightNewestPlanet,
                    isLandscape: isLandscape,
                    hasDuoPerfectoRing:
                        widget.controller.achievements.hasDuoPerfecto,
                    hasWeeklyCosmicTrail:
                        widget.controller.weeklyMission?.completed == true,
                  );
                },
              ),
            ),

            // 2. Contenido minimalista central (Astronauta + Racha + Botón discreto de Configuración)
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 2),
                  child: Row(
                    children: [
                      const MetallicPurpleHeart(size: 19),
                      const SizedBox(width: 7),
                      const Text(
                        'RYNK',
                        style: TextStyle(
                          color: RynkColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.8,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${dateText[0].toUpperCase()}${dateText.substring(1)}',
                        style: const TextStyle(
                          color: RynkColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      // Cápsula del Tiempo Anual
                      if (capsuleStatus.hasAnyAction ||
                          capsuleStatus.currentYearCapsule != null)
                        IconButton(
                          tooltip: 'Cápsula del Tiempo',
                          onPressed: _openTimeCapsuleScreen,
                          icon: Badge(
                            isLabelVisible: capsuleStatus.canOpenPreviousYear ||
                                capsuleStatus.canWriteCurrentYear,
                            backgroundColor: capsuleStatus.canOpenPreviousYear
                                ? RynkColors.electricBlue
                                : RynkColors.purpleBright,
                            smallSize: 8,
                            child: const Icon(
                              Icons.hourglass_bottom_rounded,
                              color: RynkColors.lavenderGlow,
                              size: 20,
                            ),
                          ),
                        ),
                      // Logros secretos discretos
                      IconButton(
                        tooltip: 'Logros secretos',
                        onPressed: () => showSecretAchievementsSheet(
                          context,
                          controller: widget.controller,
                        ),
                        icon: Badge(
                          isLabelVisible:
                              widget.controller.achievements.unlockedCount > 0,
                          backgroundColor: RynkColors.purplePrimary,
                          label: Text(
                            '${widget.controller.achievements.unlockedCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: const Icon(
                            Icons.auto_awesome_outlined,
                            color: RynkColors.lavenderGlow,
                            size: 21,
                          ),
                        ),
                      ),
                      // Botón minimalista de líneas de Configuración
                      IconButton(
                        tooltip: 'Configuración',
                        onPressed: widget.onOpenSettings,
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: RynkColors.textSecondary,
                          size: 23,
                        ),
                      ),
                    ],
                  ),
                ),

                if (todayEvent != null && !isLandscape)
                  SpecialDateBanner(
                    event: todayEvent,
                    onAcceptChallenge: widget.onOpenCapture,
                  ),

                // Micro-indicador discreto de Misión Semanal del Astronauta
                if (widget.controller.weeklyMission != null && !isLandscape)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
                    child: GestureDetector(
                      onTap: () {
                        final m = widget.controller.weeklyMission!;
                        setState(() {
                          _speechBubble = m.completed
                              ? '✦ Misión cumplida: ${m.title} (+3 días de O₂ y estela semanal activos).'
                              : 'Misión de la semana (${m.currentProgress}/${m.targetProgress}): ${m.title}';
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF140B29).withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: widget.controller.weeklyMission!.completed
                                ? RynkColors.electricBlue.withValues(alpha: 0.72)
                                : RynkColors.purpleBright.withValues(alpha: 0.42),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              widget.controller.weeklyMission!.completed
                                  ? Icons.verified_rounded
                                  : Icons.flag_outlined,
                              size: 13,
                              color: widget.controller.weeklyMission!.completed
                                  ? RynkColors.electricBlue
                                  : RynkColors.lavenderGlow,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                widget.controller.weeklyMission!.completed
                                    ? 'Misión semanal cumplida ✦'
                                    : 'Misión: ${widget.controller.weeklyMission!.title} (${widget.controller.weeklyMission!.currentProgress}/${widget.controller.weeklyMission!.targetProgress})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: RynkColors.lavenderSoft,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Aviso discreto de Cápsula del Tiempo (apertura 1 de enero o carta del año pendiente)
                if ((capsuleStatus.canOpenPreviousYear ||
                        capsuleStatus.canWriteCurrentYear) &&
                    !isLandscape)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _openTimeCapsuleScreen,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          gradient: RynkColors.purpleCardGradient,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: capsuleStatus.canOpenPreviousYear
                                ? RynkColors.electricBlue.withValues(alpha: 0.78)
                                : RynkColors.purpleBright.withValues(alpha: 0.52),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              capsuleStatus.canOpenPreviousYear
                                  ? Icons.lock_open_rounded
                                  : Icons.hourglass_bottom_rounded,
                              size: 15,
                              color: RynkColors.lavenderSoft,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                capsuleStatus.canOpenPreviousYear
                                    ? '✦ ¡Ya puedes abrir tu Cápsula del Tiempo ${capsuleStatus.previousYearToOpen!.year}!'
                                    : 'Cápsula del Tiempo ${capsuleStatus.currentYear} · Escribe tu carta al futuro',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: RynkColors.textPrimary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: RynkColors.lavenderGlow,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Tarjeta discreta de Flashback ("Un día como hoy")
                if (widget.controller.todayFlashback != null && !isLandscape)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        final fb = widget.controller.todayFlashback!;
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MomentViewerScreen(
                              moment: fb.moment,
                              controller: widget.controller,
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          gradient: RynkColors.purpleCardGradient,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: RynkColors.lavenderGlow.withValues(alpha: 0.48),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.history_rounded,
                              size: 16,
                              color: RynkColors.lavenderSoft,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.controller.todayFlashback!.headline,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: RynkColors.textPrimary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: RynkColors.lavenderGlow,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                if (showDecDanger && !isLandscape)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 2, 16, 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: RynkColors.electricBlue.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: RynkColors.electricBlue.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Text(
                      SarcasticCopy.decemberDangerBanner(now.day),
                      style: const TextStyle(
                        color: RynkColors.textPrimary,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ),

                Expanded(
                  child: LayoutBuilder(
                    builder: (context, stage) {
                      if (isLandscape) {
                        final astroSize =
                            (stage.maxHeight * 0.86).clamp(190.0, 440.0);
                        return Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  FloatingOxygenTankOrbiter(
                                    state: widget.controller.oxygenTank,
                                    waveAnimation: _streakAnimCtrl,
                                    floatAnimation: _universeOrbitCtrl,
                                    isLandscape: true,
                                    onTap: _onTapFloatingOxygenTank,
                                  ),
                                  const SizedBox(width: 14),
                                  AstronautAvatarWidget(
                                    mood: mood,
                                    visorConfig: widget.controller.visorConfig,
                                    size: astroSize,
                                    onTap: _onTapAstronaut,
                                    onLongPress: () => _openVisorEditor(mood),
                                  ),
                                  const SizedBox(width: 14),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _AnimatedStreakHero(
                                        animation: _streakAnimCtrl,
                                        streakDays: streak.currentStreak,
                                        todayLogged: streak.todayLogged,
                                        tierLabel:
                                            ChristmasGiftService.tierName(
                                          streak.christmasGift.currentTier,
                                        ),
                                        onTap: () =>
                                            _showProgressAndSealsSheet(context),
                                      ),
                                      if (_isShowingUpdateHighlights ||
                                          _isShowingRemoteUpdate ||
                                          _speechBubble != null) ...[
                                        const SizedBox(height: 12),
                                        _buildInteractiveSpeechBubble(
                                          accent: accent,
                                          maxWidth: 270,
                                          centered: false,
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }

                      // VERTICAL: Pantalla totalmente limpia con el astronauta protagonista
                      final astroSize = math.min(
                        stage.maxWidth * 0.90,
                        (stage.maxHeight - 36).clamp(240.0, 560.0) * 0.88,
                      );

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_isShowingUpdateHighlights ||
                                _isShowingRemoteUpdate ||
                                _speechBubble != null)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  0,
                                  24,
                                  6,
                                ),
                                child: _buildInteractiveSpeechBubble(
                                  accent: accent,
                                  maxWidth: 330,
                                  centered: true,
                                ),
                              ),
                            Expanded(
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  AstronautAvatarWidget(
                                    mood: mood,
                                    visorConfig: widget.controller.visorConfig,
                                    size: astroSize,
                                    onTap: _onTapAstronaut,
                                    onLongPress: () => _openVisorEditor(mood),
                                  ),
                                  Positioned(
                                    left: 20,
                                    bottom: 24,
                                    child: FloatingOxygenTankOrbiter(
                                      state: widget.controller.oxygenTank,
                                      waveAnimation: _streakAnimCtrl,
                                      floatAnimation: _universeOrbitCtrl,
                                      isLandscape: false,
                                      onTap: _onTapFloatingOxygenTank,
                                    ),
                                  ),
                                  Positioned(
                                    right: 22,
                                    bottom: 18,
                                    child: _AnimatedStreakHero(
                                      animation: _streakAnimCtrl,
                                      streakDays: streak.currentStreak,
                                      todayLogged: streak.todayLogged,
                                      tierLabel: ChristmasGiftService.tierName(
                                        streak.christmasGift.currentTier,
                                      ),
                                      onTap: () =>
                                          _showProgressAndSealsSheet(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (widget.controller.visorConfig.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: TextButton.icon(
                                  onPressed: () => _openVisorEditor(mood),
                                  icon: const Icon(
                                    Icons.face_retouching_natural_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Mantén presionado el casco para personalizar',
                                    style: TextStyle(fontSize: 11.5),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),

            // 3. Ondas flotantes configurables en los 4 bordes de dirección
            Positioned.fill(
              child: EdgeWaveIndicators(
                animation: _wavePulseCtrl,
                settings: widget.controller.waveSettings,
                galleryPhotoCount: widget.controller.showGalleryPhotoCount
                    ? widget.controller.totalPhotosCount
                    : null,
                onTapCamera: widget.onOpenCapture,
                onTapGallery: widget.onOpenGallery,
                onTapCalendar: widget.onOpenCalendar,
                onTapSummaries: widget.onOpenSummaries,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Contador de racha grande, llamativo y animado con pulso + partículas moradas.
class _AnimatedStreakHero extends StatelessWidget {
  const _AnimatedStreakHero({
    required this.animation,
    required this.streakDays,
    required this.todayLogged,
    required this.tierLabel,
    required this.onTap,
  });

  final Animation<double> animation;
  final int streakDays;
  final bool todayLogged;
  final String tierLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          final pulse = 1.0 + 0.045 * math.sin(animation.value * 2 * math.pi);
          return CustomPaint(
            painter: _PurpleStreakParticlesPainter(progress: animation.value),
            child: Transform.scale(
              scale: pulse,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF341870),
                      Color(0xFF1A0F3B),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: todayLogged
                        ? RynkColors.lavenderGlow
                        : RynkColors.purpleBright,
                    width: 1.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: RynkColors.purpleBright.withValues(
                        alpha: 0.30 +
                            0.18 *
                                math.sin(animation.value * 2 * math.pi).abs(),
                      ),
                      blurRadius: 18,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.local_fire_department_rounded,
                          color: RynkColors.lavenderSoft,
                          size: 24,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$streakDays',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            height: 1.0,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      streakDays == 1 ? 'DÍA DE RACHA' : 'DÍAS DE RACHA',
                      style: const TextStyle(
                        color: RynkColors.lavenderGlow,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PurpleStreakParticlesPainter extends CustomPainter {
  const _PurpleStreakParticlesPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    for (int i = 0; i < 6; i++) {
      final angle = progress * 2 * math.pi + i * (math.pi / 3);
      final rx = size.width * 0.56 + 5 * math.sin(progress * 4 * math.pi + i);
      final ry = size.height * 0.62 + 4 * math.cos(progress * 4 * math.pi + i);
      final pt = Offset(cx + math.cos(angle) * rx, cy + math.sin(angle) * ry);
      final alpha =
          0.25 + 0.45 * ((math.sin(progress * 2 * math.pi + i) + 1) / 2);
      canvas.drawCircle(
        pt,
        i.isEven ? 2.4 : 1.7,
        Paint()
          ..color =
              (i.isEven ? RynkColors.lavenderSoft : RynkColors.purpleBright)
                  .withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PurpleStreakParticlesPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
