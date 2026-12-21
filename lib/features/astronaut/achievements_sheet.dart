import 'package:flutter/material.dart';

import '../../core/services/achievements_service.dart';
import '../../core/services/astronaut_prefs_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../core/theme/rynk_theme_palette.dart';
import '../../shared/widgets/export_format_sheet.dart';
import '../../shared/widgets/rynk_heart.dart';
import 'astronaut_avatar_widget.dart';

/// Hoja discreta de Logros Secretos Compartibles:
/// - Los logros bloqueados permanecen ocultos hasta desbloquearse.
/// - Cada logro desbloqueado puede compartirse en los 6 formatos exactos
///   (`9:16`, `16:9`, `21:9`, `4:3`, `3:4`, `1:1`) usando el tema de tarjeta elegido
///   y el astronauta personalizado del usuario.
Future<void> showSecretAchievementsSheet(
  BuildContext context, {
  required RynkController controller,
}) async {
  final snapshot = controller.achievements;
  final unlocked = snapshot.unlockedList;
  final scheme = Theme.of(context).colorScheme;

  await showModalBottomSheet<void>(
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
                Icon(Icons.auto_awesome_rounded, color: scheme.secondary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Logros Secretos',
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Chip(
                  backgroundColor: RynkColors.surfaceElevated,
                  side: BorderSide(color: scheme.primary),
                  label: Text(
                    '${snapshot.unlockedCount}/${snapshot.totalCount}',
                    style: TextStyle(
                      color: scheme.secondary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Permanecen ocultos hasta que los descubres en tu bitácora. Toca Compartir para exportarlos en 6 formatos.',
              style: TextStyle(
                color: RynkColors.textMuted,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            if (unlocked.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: RynkColors.surfaceCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: RynkColors.borderSubtle),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 32,
                      color: scheme.secondary.withValues(alpha: 0.72),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Aún no descubres ningún logro secreto',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: RynkColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Sigue registrando tus días, horarios inesperados, lugares nuevos y personas especiales.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: RynkColors.textSecondary,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...unlocked.map(
                (achievement) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: controller.cardStylePalette.cardGradient,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: controller.cardStylePalette.glow
                            .withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: controller.cardStylePalette.accent
                                .withValues(alpha: 0.25),
                            border: Border.all(
                              color: controller.cardStylePalette.glow,
                            ),
                          ),
                          child: Icon(
                            _iconFor(achievement.id),
                            color: controller.cardStylePalette.glow,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      achievement.title,
                                      style: const TextStyle(
                                        color: RynkColors.textPrimary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  if (achievement.detailTag != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black
                                            .withValues(alpha: 0.35),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        achievement.detailTag!,
                                        style: TextStyle(
                                          color:
                                              controller.cardStylePalette.glow,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                achievement.description,
                                style: const TextStyle(
                                  color: RynkColors.textSecondary,
                                  fontSize: 12,
                                  height: 1.35,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    _shareAchievement(
                                      context,
                                      controller: controller,
                                      achievement: achievement,
                                    );
                                  },
                                  icon: const Icon(Icons.share_rounded, size: 16),
                                  label: const Text('Compartir logro'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

IconData _iconFor(SecretAchievementId id) => switch (id) {
      SecretAchievementId.alLimite => Icons.timer_outlined,
      SecretAchievementId.buhoEspacial => Icons.nights_stay_rounded,
      SecretAchievementId.nomada => Icons.public_rounded,
      SecretAchievementId.inseparables => Icons.favorite_rounded,
      SecretAchievementId.duoPerfecto => Icons.auto_awesome_rounded,
    };

Future<void> _shareAchievement(
  BuildContext context, {
  required RynkController controller,
  required SecretAchievement achievement,
}) async {
  await showMultiFormatExportSheet(
    context: context,
    sheetTitle: 'Compartir logro: ${achievement.title}',
    filePrefix: 'rynk_logro_${achievement.id.name}',
    shareText:
        'Desbloqueé el logro secreto "${achievement.title}" en Rynk (by ShaMynKet) ✦',
    cardBuilder: (format) => _AdaptiveAchievementExportCard(
      format: format,
      palette: controller.cardStylePalette,
      visorConfig: controller.visorConfig,
      achievement: achievement,
    ),
  );
}

class _AdaptiveAchievementExportCard extends StatelessWidget {
  const _AdaptiveAchievementExportCard({
    required this.format,
    required this.palette,
    required this.visorConfig,
    required this.achievement,
  });

  final RynkExportFormat format;
  final RynkThemePalette palette;
  final AstronautVisorConfig visorConfig;
  final SecretAchievement achievement;

  @override
  Widget build(BuildContext context) {
    final isWide = format.isWide;
    final isUltraWide = format == RynkExportFormat.panoramic21x9;

    return Container(
      decoration: BoxDecoration(
        gradient: palette.cardGradient,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: palette.glow.withValues(alpha: 0.65),
          width: 2.2,
        ),
      ),
      padding: EdgeInsets.all(isUltraWide ? 24 : 30),
      child: isWide
          ? Row(
              children: [
                Expanded(
                  flex: 6,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _eyebrow(),
                      const SizedBox(height: 12),
                      Text(
                        achievement.title,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: isUltraWide ? 34 : 38,
                          fontWeight: FontWeight.w900,
                          height: 1.08,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        achievement.description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: RynkColors.textSecondary,
                          fontSize: 15.5,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _footerSeal(),
                    ],
                  ),
                ),
                const SizedBox(width: 22),
                AstronautAvatarWidget(
                  mood: AstronautMood.celebrando,
                  visorConfig: visorConfig,
                  size: isUltraWide ? 190 : 230,
                  enableFloatAnimation: false,
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _eyebrow(),
                const Spacer(),
                AstronautAvatarWidget(
                  mood: AstronautMood.celebrando,
                  visorConfig: visorConfig,
                  size: format == RynkExportFormat.vertical9x16 ? 250 : 210,
                  enableFloatAnimation: false,
                ),
                const SizedBox(height: 18),
                Text(
                  achievement.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    height: 1.08,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  achievement.description,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: RynkColors.textSecondary,
                    fontSize: 15.5,
                    height: 1.42,
                  ),
                ),
                const Spacer(),
                _footerSeal(),
              ],
            ),
    );
  }

  Widget _eyebrow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: palette.accent.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.glow.withValues(alpha: 0.65)),
      ),
      child: Text(
        'LOGRO SECRETO DESBLOQUEADO ✦',
        style: TextStyle(
          color: palette.glow,
          fontSize: 11.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
        ),
      ),
    );
  }

  Widget _footerSeal() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MetallicPurpleHeart(size: 16, baseColor: palette.accent),
        const SizedBox(width: 6),
        Text(
          'RYNK · BY SHAMYNKET · rynk.shaminket.com',
          style: TextStyle(
            color: palette.glow.withValues(alpha: 0.82),
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
      ],
    );
  }
}
