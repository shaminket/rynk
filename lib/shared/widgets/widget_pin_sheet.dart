import 'package:flutter/material.dart';

import '../../core/services/astronaut_prefs_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/home_widget_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../features/astronaut/astronaut_avatar_widget.dart';

/// Modal selector del astronauta para fijar cualquiera de los 7 widgets de Rynk
/// en la pantalla de inicio con 1 toque (`requestPinAppWidget`), o mostrar una
/// mini guía visual de 2 pasos si el launcher del dispositivo no soporta fijado directo.
Future<void> showWidgetPinCenterSheet(
  BuildContext context, {
  required RynkController controller,
  bool isInvitation = false,
}) async {
  if (isInvitation) {
    await HomeWidgetService.markInviteShown();
  }
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: RynkColors.obsidian,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _WidgetPinCenterSheetBody(
      controller: controller,
      isInvitation: isInvitation,
    ),
  );
}

class _WidgetPinCenterSheetBody extends StatefulWidget {
  const _WidgetPinCenterSheetBody({
    required this.controller,
    required this.isInvitation,
  });

  final RynkController controller;
  final bool isInvitation;

  @override
  State<_WidgetPinCenterSheetBody> createState() =>
      _WidgetPinCenterSheetBodyState();
}

class _WidgetPinCenterSheetBodyState extends State<_WidgetPinCenterSheetBody> {
  String? _pinningProvider;

  IconData _iconFor(String providerName) => switch (providerName) {
        HomeWidgetService.androidStreakOxygenWidgetName =>
          Icons.local_fire_department_rounded,
        HomeWidgetService.androidCarouselWidgetName =>
          Icons.photo_library_outlined,
        HomeWidgetService.androidWeekHeartsWidgetName =>
          Icons.favorite_rounded,
        HomeWidgetService.androidCountdownWidgetName =>
          Icons.hourglass_bottom_rounded,
        HomeWidgetService.androidMissionWidgetName => Icons.flag_rounded,
        HomeWidgetService.androidCaptureWidgetName =>
          Icons.camera_alt_rounded,
        HomeWidgetService.androidQuoteWidgetName => Icons.format_quote_rounded,
        HomeWidgetService.androidMiniUniverseWidgetName =>
          Icons.auto_awesome_rounded,
        HomeWidgetService.androidSealedWidgetName => Icons.lock_clock_rounded,
        _ => Icons.rocket_launch_rounded,
      };

  Future<void> _pinWidget(RynkWidgetCatalogItem item) async {
    if (_pinningProvider != null) return;
    setState(() => _pinningProvider = item.providerName);
    FeedbackService.playCalendarHeartTap();
    try {
      final requested =
          await HomeWidgetService.requestPinWidget(item.providerName);
      if (!mounted) return;
      if (requested) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: RynkColors.surfaceElevated,
            content: Text(
              'Confirma en tu pantalla de inicio para fijar «${item.title}» ✦',
              style: const TextStyle(color: RynkColors.lavenderSoft),
            ),
          ),
        );
      } else {
        await _showFallbackGuideDialog(item.title);
      }
    } finally {
      if (mounted) setState(() => _pinningProvider = null);
    }
  }

  Future<void> _showFallbackGuideDialog(String widgetTitle) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: RynkColors.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(
            color: RynkColors.purpleBright.withValues(alpha: 0.72),
          ),
        ),
        title: const Row(
          children: [
            Icon(Icons.widgets_rounded, color: RynkColors.lavenderSoft),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Agrégalo en 2 pasos',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: Text(
          'Tu launcher no admite fijado directo desde la app, pero puedes añadir «$widgetTitle» en segundos:\n\n'
          '1. Mantén presionado un espacio vacío en tu pantalla de inicio y toca «Widgets».\n'
          '2. Busca «Rynk» y arrastra «$widgetTitle» donde prefieras ✦',
          style: const TextStyle(
            color: RynkColors.textSecondary,
            fontSize: 13.5,
            height: 1.48,
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxH = MediaQuery.of(context).size.height * 0.86;

    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: RynkColors.borderSubtle,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
              child: Row(
                children: [
                  AstronautAvatarWidget(
                    mood: AstronautMood.celebrando,
                    visorConfig: widget.controller.visorConfig,
                    size: 60,
                    enableFloatAnimation: false,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isInvitation
                              ? '¡Llévame a tu pantalla de inicio!'
                              : 'Widgets de pantalla de inicio',
                          style: const TextStyle(
                            color: RynkColors.textPrimary,
                            fontSize: 17.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.isInvitation
                              ? 'Fija cualquiera de mis widgets con un toque para no perder tu racha ✦'
                              : 'Todos son redimensionables y se sincronizan solos con tu bitácora.',
                          style: const TextStyle(
                            color: RynkColors.textSecondary,
                            fontSize: 12,
                            height: 1.32,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                itemCount: HomeWidgetService.catalog.length,
                separatorBuilder: (_, __) => const SizedBox(height: 9),
                itemBuilder: (ctx, i) {
                  final item = HomeWidgetService.catalog[i];
                  final busy = _pinningProvider == item.providerName;
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: RynkColors.surfaceCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: scheme.primary.withValues(alpha: 0.42),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: scheme.primary.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: scheme.secondary.withValues(alpha: 0.55),
                            ),
                          ),
                          child: Icon(
                            _iconFor(item.providerName),
                            color: scheme.secondary,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: const TextStyle(
                                  color: RynkColors.textPrimary,
                                  fontSize: 13.8,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.subtitle,
                                style: const TextStyle(
                                  color: RynkColors.textSecondary,
                                  fontSize: 11.5,
                                  height: 1.3,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.sizeHint,
                                style: const TextStyle(
                                  color: RynkColors.electricBlue,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _pinningProvider != null
                              ? null
                              : () => _pinWidget(item),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 8,
                            ),
                            minimumSize: const Size(0, 34),
                            textStyle: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          child: busy
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Fijar'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (widget.isInvitation)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () async {
                        await HomeWidgetService.markInviteNeverShowAgain();
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: const Text(
                        'No volver a mostrar',
                        style: TextStyle(
                          color: RynkColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Ahora no'),
                    ),
                  ],
                ),
              )
            else
              const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}
