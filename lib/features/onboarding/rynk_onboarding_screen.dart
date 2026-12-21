import 'package:flutter/material.dart';

import '../../core/services/astronaut_prefs_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../shared/widgets/constellation_backdrop.dart';
import '../../shared/widgets/rynk_heart.dart';
import '../astronaut/astronaut_avatar_widget.dart';
import '../astronaut/visor_editor_sheet.dart';

/// Onboarding inicial en pantalla completa (Caso A: primera vez que el usuario abre Rynk).
/// Guía en 3 pasos rápidos con el humor del astronauta y sonido espacial al iniciar:
/// 1. Personalizar casco (foto o emoji).
/// 2. Explicación visual de la navegación en cruz (Cámara, Galería, Calendario, Rynkear).
/// 3. Racha y planetas-corazón en órbita.
class RynkOnboardingScreen extends StatefulWidget {
  const RynkOnboardingScreen({
    super.key,
    required this.controller,
    required this.onFinished,
  });

  final RynkController controller;
  final VoidCallback onFinished;

  @override
  State<RynkOnboardingScreen> createState() => _RynkOnboardingScreenState();
}

class _RynkOnboardingScreenState extends State<RynkOnboardingScreen> {
  int _step = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FeedbackService.playAchievementUnlocked();
    });
  }

  AstronautMood get _stepMood => switch (_step) {
        0 => AstronautMood.celebrando,
        1 => AstronautMood.normal,
        _ => AstronautMood.celebrando,
      };

  String get _astronautQuote => switch (_step) {
        0 =>
          '¡Por fin llegaste! Llevo horas flotando solo aquí arriba. Pon tu cara o un emoji en mi casco para que se note quién manda en esta misión 🚀',
        1 =>
          'Aquí no hay botones estorbosos: todo funciona deslizando en cruz desde tu pantalla principal. Mira qué fácil es moverte por tu universo ✦',
        _ =>
          'Cada día que registres un momento nace un nuevo planeta-corazón orbitando a mi alrededor. Si desapareces... bueno, digamos que me pongo dramático.',
      };

  Future<void> _openVisorPicker() async {
    final updated = await showVisorEditorSheet(
      context,
      current: widget.controller.visorConfig,
      mood: _stepMood,
    );
    if (updated != null && mounted) {
      widget.controller.updateVisorConfig(updated);
      FeedbackService.playCalendarHeartTap();
      setState(() {});
    }
  }

  void _nextStep() {
    FeedbackService.playCalendarHeartTap();
    if (_step < 2) {
      setState(() => _step++);
    } else {
      widget.onFinished();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: RynkColors.pitchBlack,
      body: ConstellationBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isLandscape =
                  constraints.maxWidth > constraints.maxHeight &&
                      constraints.maxWidth >= 640;
              final astroSize = isLandscape
                  ? (constraints.maxHeight * 0.48).clamp(160.0, 260.0)
                  : (constraints.maxWidth * 0.44).clamp(150.0, 220.0);

              final astronautSection = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AstronautAvatarWidget(
                    mood: _stepMood,
                    visorConfig: widget.controller.visorConfig,
                    size: astroSize,
                    enableFloatAnimation: true,
                    onTap: _step == 0 ? _openVisorPicker : null,
                  ),
                  const SizedBox(height: 12),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    child: Container(
                      key: ValueKey('onb_quote_$_step'),
                      constraints: const BoxConstraints(maxWidth: 420),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        gradient: RynkColors.purpleCardGradient,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.72),
                          width: 1.4,
                        ),
                      ),
                      child: Text(
                        _astronautQuote,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: RynkColors.lavenderSoft,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ],
              );

              final stepCard = AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: KeyedSubtree(
                  key: ValueKey('onb_card_$_step'),
                  child: switch (_step) {
                    0 => _buildStep1Helmet(scheme),
                    1 => _buildStep2CrossNavigation(scheme),
                    _ => _buildStep3PlanetsAndStreak(scheme),
                  },
                ),
              );

              return Column(
                children: [
                  // Barra superior con indicador de pasos y botón Omitir
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 14, 4),
                    child: Row(
                      children: [
                        const MetallicPurpleHeart(size: 18),
                        const SizedBox(width: 8),
                        const Text(
                          'BIENVENIDO A RYNK',
                          style: TextStyle(
                            color: RynkColors.lavenderGlow,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(3, (i) {
                            final active = i == _step;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: active ? 22 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: active
                                    ? scheme.primary
                                    : RynkColors.borderSubtle,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: widget.onFinished,
                          child: const Text(
                            'Omitir',
                            style: TextStyle(
                              color: RynkColors.textMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Cuerpo responsivo (vertical u horizontal)
                  Expanded(
                    child: isLandscape
                        ? Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Center(child: astronautSection),
                                ),
                                const SizedBox(width: 24),
                                Expanded(
                                  flex: 6,
                                  child: Center(
                                    child: SingleChildScrollView(
                                      child: stepCard,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 520),
                                child: Column(
                                  children: [
                                    astronautSection,
                                    const SizedBox(height: 20),
                                    stepCard,
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),

                  // Botones de navegación inferiores
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Row(
                          children: [
                            if (_step > 0) ...[
                              OutlinedButton(
                                onPressed: () => setState(() => _step--),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 15,
                                  ),
                                ),
                                child: const Text('Atrás'),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _nextStep,
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 16,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                icon: Icon(
                                  _step == 2
                                      ? Icons.rocket_launch_rounded
                                      : Icons.arrow_forward_rounded,
                                ),
                                label: Text(
                                  _step == 0
                                      ? 'Siguiente: Cómo moverte'
                                      : _step == 1
                                          ? 'Siguiente: Racha y planetas'
                                          : 'Comenzar misión ✦',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStep1Helmet(ColorScheme scheme) {
    final hasVisor = !widget.controller.visorConfig.isEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: RynkColors.surfaceCard.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: RynkColors.borderSubtle),
      ),
      child: Column(
        children: [
          const Text(
            '1. Personaliza tu casco',
            style: TextStyle(
              color: RynkColors.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasVisor
                ? '¡Listo! Tu casco ya tiene estilo propio. Puedes cambiarlo cuando quieras manteniendo presionado al astronauta.'
                : 'Coloca una foto tuya o un emoji favorito dentro del visor. También podrás hacerlo después desde Inicio o Configuración.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: RynkColors.textSecondary,
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _openVisorPicker,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
              side: BorderSide(color: scheme.primary.withValues(alpha: 0.75)),
            ),
            icon: Icon(
              hasVisor
                  ? Icons.check_circle_outline_rounded
                  : Icons.face_retouching_natural_rounded,
              color: RynkColors.lavenderSoft,
            ),
            label: Text(
              hasVisor
                  ? 'Cambiar foto o emoji del casco'
                  : 'Poner mi cara o emoji en el casco',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2CrossNavigation(ColorScheme scheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: RynkColors.surfaceCard.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: RynkColors.borderSubtle),
      ),
      child: Column(
        children: [
          const Text(
            '2. Navegación en cruz',
            style: TextStyle(
              color: RynkColors.textPrimary,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 14),
          // Diagrama visual limpio en cruz
          Column(
            children: [
              _CrossDirectionPill(
                icon: Icons.auto_awesome_rounded,
                arrow: '↑',
                label: 'Rynkear / RynkMonth / RynkWeek',
                accent: RynkColors.lavenderGlow,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: _CrossDirectionPill(
                      icon: Icons.camera_alt_rounded,
                      arrow: '←',
                      label: 'Cámara',
                      accent: RynkColors.electricBlue,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RynkColors.purpleCardGradient,
                        border: Border.all(color: scheme.primary, width: 1.5),
                      ),
                      child: const Center(
                        child: MetallicPurpleHeart(size: 20),
                      ),
                    ),
                  ),
                  const Expanded(
                    child: _CrossDirectionPill(
                      icon: Icons.favorite_rounded,
                      arrow: '→',
                      label: 'Galería',
                      accent: RynkColors.purpleBright,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const _CrossDirectionPill(
                icon: Icons.calendar_month_rounded,
                arrow: '↓',
                label: 'Calendario de racha',
                accent: RynkColors.lavenderSoft,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep3PlanetsAndStreak(ColorScheme scheme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: RynkColors.surfaceCard.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: RynkColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(
            child: Text(
              '3. Tu racha y planetas-corazón',
              style: TextStyle(
                color: RynkColors.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _FeatureBullet(
            icon: Icons.favorite_rounded,
            color: RynkColors.purpleBright,
            text:
                'Cada día que guardes un momento se enciende un nuevo planeta-corazón alrededor de tu astronauta.',
          ),
          const SizedBox(height: 10),
          _FeatureBullet(
            icon: Icons.shield_outlined,
            color: RynkColors.electricBlue,
            text:
                'Tu Tanque de Oxígeno protege tu racha si fallas un día normal (salvo la semana navideña del 25 al 31 de dic).',
          ),
          const SizedBox(height: 10),
          _FeatureBullet(
            icon: Icons.hourglass_bottom_rounded,
            color: RynkColors.lavenderSoft,
            text:
                'Todo es 100% privado y local en tu dispositivo, sin redes sociales ni cuentas obligatorias.',
          ),
        ],
      ),
    );
  }
}

class _CrossDirectionPill extends StatelessWidget {
  const _CrossDirectionPill({
    required this.icon,
    required this.arrow,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String arrow;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: RynkColors.obsidian,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            arrow,
            style: TextStyle(
              color: accent,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 6),
          Icon(icon, size: 15, color: accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: RynkColors.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureBullet extends StatelessWidget {
  const _FeatureBullet({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: RynkColors.textSecondary,
              fontSize: 12.8,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
