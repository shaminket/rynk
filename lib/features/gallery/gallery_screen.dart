import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/calendar/special_dates.dart';
import '../../core/copy/sarcastic_copy.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/spatial_reveal_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../data/models/moment_model.dart';
import '../../shared/widgets/rynk_heart.dart';
import '../../shared/widgets/special_date_banner.dart';
import 'moment_viewer_screen.dart';

/// Galería Collage de Corazones de Rynk sobre fondo oscuro/morado,
/// con soporte para Revelado Espacial Sorpresa (niebla espacial + sello Rynk + desbloqueo por doble toque).
class GalleryScreen extends StatelessWidget {
  const GalleryScreen({
    super.key,
    required this.controller,
    required this.onOpenCapture,
    required this.onOpenWrapped,
    this.onBackToHome,
  });

  final RynkController controller;
  final VoidCallback onOpenCapture;
  final VoidCallback onOpenWrapped;
  final VoidCallback? onBackToHome;

  void _openMoment(BuildContext context, Moment moment) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MomentViewerScreen(
          moment: moment,
          controller: controller,
        ),
      ),
    );
  }

  void _notifySealedLocked(BuildContext context, Moment moment, DateTime now) {
    HapticFeedback.lightImpact();
    final remaining = moment.unlockAt != null
        ? SpatialRevealService.formatRemaining(moment.unlockAt!, now)
        : 'Aún en revelado espacial';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 2200),
          backgroundColor: RynkColors.surfaceElevated,
          content: Text(
            '🔒 Revelado Espacial · $remaining',
            style: const TextStyle(color: RynkColors.lavenderSoft),
          ),
        ),
      );
  }

  Future<void> _handleSealedDoubleTap(
    BuildContext context,
    Moment moment,
    DateTime now,
  ) async {
    if (!moment.isReadyToUnseal(now)) {
      _notifySealedLocked(context, moment, now);
      return;
    }

    // Romper el sello con vibración háptica, sonido espacial y animación
    HapticFeedback.heavyImpact();
    FeedbackService.playAchievementUnlocked();

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: RynkColors.pitchBlack.withValues(alpha: 0.88),
      transitionDuration: const Duration(milliseconds: 360),
      pageBuilder: (ctx, _, __) => const _SealBreakAnimationOverlay(),
    );

    await controller.unsealMoment(moment.id);
    if (!context.mounted) return;
    final revealed = controller.findMomentById(moment.id) ?? moment;
    _openMoment(context, revealed);
  }

  @override
  Widget build(BuildContext context) {
    final moments = controller.moments;
    final streak = controller.streak;
    final todayEvent = controller.todayEvent;
    final now = controller.referenceNow;
    final showDecDanger = now.month == 12 &&
        now.day >= 26 &&
        streak.christmasGift.isInCustody &&
        !streak.todayLogged;
    final showWrappedBanner = now.month == 12 && moments.isNotEmpty;

    return Stack(
      children: [
        RefreshIndicator(
          color: RynkColors.lavenderGlow,
          backgroundColor: RynkColors.surfaceElevated,
          onRefresh: () => controller.refresh(runNtpReconcile: true),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: _GalleryHeader(
                  controller: controller,
                  onBackToHome: onBackToHome,
                ),
              ),
              if (todayEvent != null)
                SliverToBoxAdapter(
                  child: SpecialDateBanner(
                    event: todayEvent,
                    onAcceptChallenge: onOpenCapture,
                  ),
                ),
              if (showDecDanger)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: RynkColors.dangerMuted.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: RynkColors.dangerMuted.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.warning_amber_rounded,
                          color: RynkColors.dangerMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            SarcasticCopy.decemberDangerBanner(now.day),
                            style: const TextStyle(
                              color: RynkColors.textPrimary,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (showWrappedBanner)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: RynkColors.purpleCardGradient,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: RynkColors.purpleBright),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: RynkColors.lavenderSoft,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tu Rynkear ${now.year} está listo',
                                style: const TextStyle(
                                  color: RynkColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              const Text(
                                'Explora RynkWeek, RynkMonth y Rynkear y comparte tus tarjetas 16:9.',
                                style: TextStyle(
                                  color: RynkColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton(
                          onPressed: onOpenWrapped,
                          child: const Text('Ver'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (moments.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyHeartGallery(
                    onOpenCapture: onOpenCapture,
                    now: now,
                  ),
                )
              else
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              Text(
                                'GALERÍA DE CORAZONES',
                                style: TextStyle(
                                  color: RynkColors.textMuted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              Spacer(),
                              Text(
                                'Doble toque en un corazón para abrir ✦',
                                style: TextStyle(
                                  color: RynkColors.lavenderGlow,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final columns = constraints.maxWidth >= 1050
                                ? 4
                                : constraints.maxWidth >= 660
                                    ? 3
                                    : 2;
                            return _HeartCollageGrid(
                              moments: moments,
                              referenceNow: now,
                              columns: columns,
                              maxWidth: constraints.maxWidth,
                              heartFrameColor:
                                  controller.heartFramePalette.accent,
                              onDoubleTapMoment: (m) {
                                if (m.isSealed) {
                                  _handleSealedDoubleTap(context, m, now);
                                } else {
                                  _openMoment(context, m);
                                }
                              },
                              onTapSealedLocked: (m) =>
                                  _notifySealedLocked(context, m, now),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),

        // Botón flotante de Corazón para capturar directamente desde la galería
        Positioned(
          right: 20,
          bottom: 22,
          child: RynkHeartCameraButton(
            onTap: onOpenCapture,
            accentColor: todayEvent?.accentColor ?? RynkColors.purplePrimary,
            size: 68,
          ),
        ),
      ],
    );
  }
}

class _GalleryHeader extends StatelessWidget {
  const _GalleryHeader({
    required this.controller,
    this.onBackToHome,
  });

  final RynkController controller;
  final VoidCallback? onBackToHome;

  @override
  Widget build(BuildContext context) {
    final streak = controller.streak;
    final dateText = DateFormat("EEEE d 'de' MMMM", 'es_MX')
        .format(controller.referenceNow);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (onBackToHome != null) ...[
                IconButton(
                  tooltip: 'Volver al Astronauta',
                  onPressed: onBackToHome,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(width: 2),
              ] else
                const SizedBox(width: 4),
              const MetallicPurpleHeart(size: 22),
              const SizedBox(width: 8),
              const Text(
                'Galería',
                style: TextStyle(
                  color: RynkColors.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: RynkColors.purplePrimary.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: RynkColors.purpleBright.withValues(alpha: 0.7),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.local_fire_department_rounded,
                      color: RynkColors.lavenderSoft,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${streak.currentStreak} d',
                      style: const TextStyle(
                        color: RynkColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${dateText[0].toUpperCase()}${dateText.substring(1)}',
                    style: const TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
                if (streak.isPre2027Season)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: RynkColors.midnightBlue,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: RynkColors.borderSubtle),
                    ),
                    child: Text(
                      '2027 en ${streak.daysUntil2027} días',
                      style: const TextStyle(
                        color: RynkColors.lavenderGlow,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (streak.totalPendingMoments > 0) ...[
            const SizedBox(height: 8),
            Container(
              margin: const EdgeInsets.only(left: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: RynkColors.warningMuted.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: RynkColors.warningMuted.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    color: RynkColors.warningMuted,
                    size: 17,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${streak.totalPendingMoments} momento(s) pendiente(s) de verificación NTP.',
                      style: const TextStyle(
                        color: RynkColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Collage escalonado de Corazones acoplados sobre fondo nocturno morado.
class _HeartCollageGrid extends StatelessWidget {
  const _HeartCollageGrid({
    required this.moments,
    required this.referenceNow,
    required this.columns,
    required this.maxWidth,
    required this.heartFrameColor,
    required this.onDoubleTapMoment,
    required this.onTapSealedLocked,
  });

  final List<Moment> moments;
  final DateTime referenceNow;
  final int columns;
  final double maxWidth;
  final Color heartFrameColor;
  final ValueChanged<Moment> onDoubleTapMoment;
  final ValueChanged<Moment> onTapSealedLocked;

  @override
  Widget build(BuildContext context) {
    final tileSize = maxWidth / (columns + 0.12);
    final rowStepY = tileSize * 0.78;

    final placed = <Widget>[];
    double maxBottom = 0;

    int index = 0;
    int row = 0;
    while (index < moments.length) {
      final isOddRow = row.isOdd;
      final rowCols = isOddRow ? math.max(1, columns - 1) : columns;
      final rowOffsetX = isOddRow ? tileSize * 0.50 : 0.0;
      final top = row * rowStepY;

      for (int col = 0; col < rowCols && index < moments.length; col++) {
        final moment = moments[index];
        final left = rowOffsetX + col * tileSize;
        final special = moment.specialDateId != null
            ? SpecialDatesCalendar.forDate(moment.createdAt)
            : null;
        final accent = special?.accentColor ?? heartFrameColor;
        final isSealed = moment.isSealed;
        final isReady = moment.isReadyToUnseal(referenceNow);

        placed.add(
          Positioned(
            left: left,
            top: top,
            width: tileSize,
            height: tileSize,
            child: GestureDetector(
              onDoubleTap: () => onDoubleTapMoment(moment),
              onTap: () {
                if (isSealed) {
                  if (isReady) {
                    HapticFeedback.selectionClick();
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          duration: Duration(milliseconds: 1600),
                          backgroundColor: RynkColors.surfaceElevated,
                          content: Text(
                            '✦ ¡Foto lista! Haz doble toque para romper el sello espacial',
                            style: TextStyle(color: RynkColors.lavenderSoft),
                          ),
                        ),
                      );
                  } else {
                    onTapSealedLocked(moment);
                  }
                  return;
                }
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    const SnackBar(
                      duration: Duration(milliseconds: 1400),
                      content: Text(
                        'Haz doble toque sobre el corazón para abrir la historia ✦',
                      ),
                    ),
                  );
              },
              child: isSealed
                  ? _SealedHeartTile(
                      size: tileSize * 0.97,
                      isReady: isReady,
                      dateLabel:
                          DateFormat('d MMM', 'es_MX').format(moment.createdAt),
                    )
                  : Stack(
                      alignment: Alignment.center,
                      children: [
                        RynkHeartPhoto(
                          photoPath: moment.photoPath,
                          size: tileSize * 0.97,
                          cropOffsetX: moment.cropOffsetX,
                          cropOffsetY: moment.cropOffsetY,
                          cropScale: moment.cropScale,
                          filterId: moment.filterId,
                          isLiveMoment: moment.isLiveMoment,
                          isPending: moment.isPending,
                          accentColor: accent,
                          strokeWidth: 2.2,
                        ),
                        if (moment.isLiveMoment)
                          Positioned(
                            bottom: tileSize * 0.16,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: RynkColors.pitchBlack
                                    .withValues(alpha: 0.78),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: RynkColors.lavenderGlow
                                      .withValues(alpha: 0.8),
                                  width: 0.8,
                                ),
                              ),
                              child: const Text(
                                'EN VIVO',
                                style: TextStyle(
                                  color: RynkColors.lavenderSoft,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.9,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          top: tileSize * 0.18,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  RynkColors.pitchBlack.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              DateFormat('d MMM', 'es_MX')
                                  .format(moment.createdAt),
                              style: const TextStyle(
                                color: RynkColors.textSecondary,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        );

        maxBottom = math.max(maxBottom, top + tileSize);
        index++;
      }
      row++;
    }

    return SizedBox(
      width: maxWidth,
      height: maxBottom + 16,
      child: Stack(
        clipBehavior: Clip.none,
        children: placed,
      ),
    );
  }
}

/// Corazón cubierto por niebla espacial + sello morado/azul de Rynk mientras espera Revelado Espacial.
class _SealedHeartTile extends StatelessWidget {
  const _SealedHeartTile({
    required this.size,
    required this.isReady,
    required this.dateLabel,
  });

  final double size;
  final bool isReady;
  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    final borderColor =
        isReady ? RynkColors.electricBlue : RynkColors.purpleBright;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipPath(
            clipper: const RynkHeartClipper(),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.15),
                  radius: 0.95,
                  colors: isReady
                      ? const [
                          Color(0xFF2D1B69),
                          Color(0xFF172554),
                          Color(0xFF0B0914),
                        ]
                      : const [
                          Color(0xFF1F1342),
                          Color(0xFF130F26),
                          Color(0xFF0B0914),
                        ],
                ),
              ),
              child: CustomPaint(
                painter: _SpaceMistPainter(isReady: isReady),
              ),
            ),
          ),
          CustomPaint(
            size: Size(size, size),
            painter: RynkHeartBorderPainter(
              borderColor: borderColor,
              isLiveMoment: isReady,
              strokeWidth: isReady ? 3.0 : 2.2,
            ),
          ),
          Positioned(
            top: size * 0.18,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: RynkColors.pitchBlack.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                dateLabel,
                style: const TextStyle(
                  color: RynkColors.textSecondary,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: size * 0.30,
                height: size * 0.30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isReady
                        ? const [
                            RynkColors.electricBlue,
                            RynkColors.purpleBright,
                          ]
                        : const [
                            RynkColors.purpleDeep,
                            RynkColors.midnightBlue,
                          ],
                  ),
                  border: Border.all(
                    color: isReady
                        ? RynkColors.lavenderSoft
                        : RynkColors.purpleBright.withValues(alpha: 0.75),
                    width: isReady ? 2.0 : 1.4,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (isReady
                              ? RynkColors.electricBlue
                              : RynkColors.purplePrimary)
                          .withValues(alpha: isReady ? 0.65 : 0.35),
                      blurRadius: isReady ? 18 : 10,
                    ),
                  ],
                ),
                child: Icon(
                  isReady ? Icons.auto_awesome_rounded : Icons.lock_rounded,
                  color: Colors.white,
                  size: size * 0.15,
                ),
              ),
              const SizedBox(height: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: RynkColors.pitchBlack.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: borderColor.withValues(alpha: 0.8),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  isReady ? 'LISTO ✦' : 'SELLADA',
                  style: TextStyle(
                    color: isReady
                        ? RynkColors.electricBlue
                        : RynkColors.lavenderSoft,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.9,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpaceMistPainter extends CustomPainter {
  const _SpaceMistPainter({required this.isReady});
  final bool isReady;

  @override
  void paint(Canvas canvas, Size size) {
    final mist1 = Paint()
      ..color = (isReady ? RynkColors.electricBlue : RynkColors.purpleBright)
          .withValues(alpha: isReady ? 0.22 : 0.16)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    canvas.drawCircle(
      Offset(size.width * 0.32, size.height * 0.38),
      size.width * 0.24,
      mist1,
    );

    final mist2 = Paint()
      ..color = RynkColors.purplePrimary.withValues(alpha: 0.20)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 20);
    canvas.drawCircle(
      Offset(size.width * 0.68, size.height * 0.56),
      size.width * 0.26,
      mist2,
    );

    final starPaint = Paint()
      ..color = RynkColors.lavenderSoft.withValues(alpha: isReady ? 0.8 : 0.45);
    final pts = [
      Offset(size.width * 0.26, size.height * 0.28),
      Offset(size.width * 0.74, size.height * 0.30),
      Offset(size.width * 0.40, size.height * 0.68),
      Offset(size.width * 0.62, size.height * 0.72),
    ];
    for (final p in pts) {
      canvas.drawCircle(p, isReady ? 1.8 : 1.3, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpaceMistPainter oldDelegate) =>
      oldDelegate.isReady != isReady;
}

class _SealBreakAnimationOverlay extends StatefulWidget {
  const _SealBreakAnimationOverlay();

  @override
  State<_SealBreakAnimationOverlay> createState() =>
      _SealBreakAnimationOverlayState();
}

class _SealBreakAnimationOverlayState extends State<_SealBreakAnimationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
    Future<void>.delayed(const Duration(milliseconds: 950), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Center(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) {
            final t = Curves.easeOutBack.transform(_ctrl.value);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.scale(
                  scale: 0.75 + t * 0.45,
                  child: Container(
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        colors: [
                          RynkColors.purpleBright,
                          RynkColors.electricBlue,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: RynkColors.electricBlue.withValues(alpha: 0.65),
                          blurRadius: 34 * _ctrl.value,
                          spreadRadius: 6 * _ctrl.value,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 52,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  '✦ Revelado Espacial completo',
                  style: TextStyle(
                    color: RynkColors.lavenderSoft,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _EmptyHeartGallery extends StatelessWidget {
  const _EmptyHeartGallery({
    required this.onOpenCapture,
    required this.now,
  });

  final VoidCallback onOpenCapture;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final line = SarcasticCopy
        .emptyGalleryLines[now.day % SarcasticCopy.emptyGalleryLines.length];

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: CustomPaint(
                  painter: const RynkHeartBorderPainter(
                    borderColor: RynkColors.purpleBright,
                    isLiveMoment: true,
                    strokeWidth: 2.6,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.favorite_border_rounded,
                      color: RynkColors.lavenderGlow,
                      size: 38,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Tu galería de corazones está vacía',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: RynkColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                line,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: RynkColors.textSecondary,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: onOpenCapture,
                icon: const Icon(Icons.camera_alt_rounded),
                label: const Text('Capturar mi primer corazón'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
