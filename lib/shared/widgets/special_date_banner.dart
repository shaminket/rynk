import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/calendar/special_dates.dart';
import '../../core/theme/rynk_theme.dart';

/// Tarjeta destacada para fechas especiales y Modo Aniversario de ShaMynKet (20 de mayo).
class SpecialDateBanner extends StatelessWidget {
  const SpecialDateBanner({
    super.key,
    required this.event,
    required this.onAcceptChallenge,
  });

  final SpecialDateEvent event;
  final VoidCallback onAcceptChallenge;

  IconData _iconForStyle(SpecialParticleStyle style) {
    switch (style) {
      case SpecialParticleStyle.rockets:
        return Icons.rocket_launch_rounded;
      case SpecialParticleStyle.hearts:
        return Icons.favorite_rounded;
      case SpecialParticleStyle.crowns:
        return Icons.workspace_premium_rounded;
      case SpecialParticleStyle.snow:
        return Icons.ac_unit_rounded;
      case SpecialParticleStyle.bats:
        return Icons.nights_stay_rounded;
      case SpecialParticleStyle.marigolds:
        return Icons.local_florist_rounded;
      case SpecialParticleStyle.petals:
        return Icons.spa_rounded;
      case SpecialParticleStyle.confetti:
        return Icons.celebration_rounded;
      case SpecialParticleStyle.sparkles:
      case SpecialParticleStyle.none:
        return Icons.auto_awesome_rounded;
    }
  }

  Future<void> _openUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir shaminket.com')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAnniversary = event.isAnniversaryMode;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isAnniversary
              ? [
                  RynkColors.purpleDeep,
                  const Color(0xFF281259),
                  RynkColors.midnightBlue,
                ]
              : [
                  event.accentColor.withValues(alpha: 0.28),
                  RynkColors.surfaceCard,
                  RynkColors.darkNavy,
                ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: event.accentColor.withValues(alpha: isAnniversary ? 0.95 : 0.6),
          width: isAnniversary ? 1.8 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: event.accentColor.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: event.accentColor.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  _iconForStyle(event.particleStyle),
                  color: RynkColors.lavenderSoft,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: const TextStyle(
                        color: RynkColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      event.subtitle,
                      style: const TextStyle(
                        color: RynkColors.lavenderGlow,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (isAnniversary)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: RynkColors.lavenderSoft.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: RynkColors.lavenderGlow),
                  ),
                  child: const Text(
                    '24H LIBRE',
                    style: TextStyle(
                      color: RynkColors.lavenderSoft,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            event.challengePrompt,
            style: const TextStyle(
              color: RynkColors.textSecondary,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onAcceptChallenge,
                icon: const Icon(Icons.camera_alt_rounded, size: 18),
                label: const Text('Aceptar reto'),
              ),
              if (event.actionUrl != null)
                OutlinedButton.icon(
                  onPressed: () => _openUrl(context, event.actionUrl!),
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: Text(event.actionLabel ?? 'Abrir shaminket.com'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
