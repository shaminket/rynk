import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../core/calendar/special_dates.dart';
import '../../core/services/astronaut_prefs_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/streak_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../data/models/moment_model.dart';
import '../../shared/widgets/rynk_heart.dart';
import '../astronaut/astronaut_avatar_widget.dart';
import '../gallery/moment_viewer_screen.dart';

/// Calendario de Racha Vertical Infinito con Corazones Morados Metálicos:
/// - Scroll vertical continuo e infinito (`ListView.builder` sin límite superior)
///   para avanzar o retroceder entre meses y años siguiendo el gesto natural de apertura.
/// - Regreso fluido a Inicio al deslizar hacia abajo desde el tope (`OverscrollNotification`)
///   o desde el encabezado deslizable superior.
/// - En horizontal el astronauta permanece **fijo en el costado izquierdo** para máxima fluidez visual.
class StreakCalendarScreen extends StatefulWidget {
  const StreakCalendarScreen({
    super.key,
    required this.controller,
    required this.onOpenCapture,
    this.onBackToHome,
    this.onPullDownToHome,
  });

  final RynkController controller;
  final VoidCallback onOpenCapture;
  final VoidCallback? onBackToHome;
  final VoidCallback? onPullDownToHome;

  @override
  State<StreakCalendarScreen> createState() => _StreakCalendarScreenState();
}

class _StreakCalendarScreenState extends State<StreakCalendarScreen>
    with SingleTickerProviderStateMixin {
  static const double _estimatedMonthCardHeight = 372.0;

  late final AnimationController _holidayBlinkCtrl;
  late final ScrollController _scrollController;
  late final int _startYear;
  late final int _startMonth;
  late int _visibleMonthOffset;
  bool _returningToHome = false;

  @override
  void initState() {
    super.initState();
    _holidayBlinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    )..repeat(reverse: true);

    final now = widget.controller.referenceNow;
    final first = _computeFirstDate();
    _startYear = first?.year ?? now.year;
    _startMonth = first?.month ?? now.month;

    final initialOffset = math.max(
      0,
      (now.year - _startYear) * 12 + (now.month - _startMonth),
    );
    _visibleMonthOffset = initialOffset;
    _scrollController = ScrollController(
      initialScrollOffset: initialOffset * _estimatedMonthCardHeight,
    );
    _scrollController.addListener(_onScrollChanged);
  }

  DateTime? _computeFirstDate() {
    DateTime? first;
    for (final m in widget.controller.moments) {
      final d = DateTime(m.createdAt.year, m.createdAt.month, m.createdAt.day);
      if (first == null || d.isBefore(first)) {
        first = d;
      }
    }
    return first;
  }

  void _onScrollChanged() {
    if (!_scrollController.hasClients) return;
    final estimated =
        (_scrollController.offset / _estimatedMonthCardHeight).round().clamp(
              0,
              100000,
            );
    if (estimated != _visibleMonthOffset && mounted) {
      setState(() => _visibleMonthOffset = estimated);
    }
  }

  DateTime _monthForIndex(int index) =>
      DateTime(_startYear, _startMonth + index, 1);

  void _triggerPullDownToHome() {
    if (_returningToHome) return;
    final callback = widget.onPullDownToHome ?? widget.onBackToHome;
    if (callback == null) return;
    _returningToHome = true;
    callback();
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      _returningToHome = false;
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScrollChanged);
    _scrollController.dispose();
    _holidayBlinkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moments = widget.controller.moments;
    final now = widget.controller.referenceNow;
    final today = DateTime(now.year, now.month, now.day);
    final userHeartColor = widget.controller.calendarHeartColor.color;

    final momentsByDate = <String, Moment>{};
    DateTime? firstDate;
    for (final m in moments) {
      final d = DateTime(m.createdAt.year, m.createdAt.month, m.createdAt.day);
      if (firstDate == null || d.isBefore(firstDate)) {
        firstDate = d;
      }
      momentsByDate.putIfAbsent(m.dateKey, () => m);
    }

    final effectiveStart = firstDate ?? today;
    final visibleMonth = _monthForIndex(_visibleMonthOffset);
    final monthMemoriesCount = moments
        .where(
          (m) =>
              m.createdAt.year == visibleMonth.year &&
              m.createdAt.month == visibleMonth.month,
        )
        .length;
    final totalMemories = moments.length;
    final monthName = DateFormat('MMMM', 'es_MX').format(visibleMonth);
    final capMonth = '${monthName[0].toUpperCase()}${monthName.substring(1)}';
    final isFutureMonth =
        visibleMonth.isAfter(DateTime(today.year, today.month, 1));

    final String speechText;
    if (totalMemories == 0) {
      speechText =
          'Aún llevas 0 recuerdos guardados. Captura el primero para encender tu calendario.';
    } else if (isFutureMonth) {
      speechText = visibleMonth.month == 12
          ? 'Llevas $totalMemories recuerdo${totalMemories == 1 ? '' : 's'} · ¡En diciembre ${visibleMonth.year} llega el regalo navideño del 25!'
          : 'Llevas $totalMemories recuerdo${totalMemories == 1 ? '' : 's'} guardados · Explorando $capMonth ${visibleMonth.year}.';
    } else {
      speechText =
          'Llevas $totalMemories recuerdo${totalMemories == 1 ? '' : 's'} en total · En $capMonth llevas $monthMemoriesCount.';
    }

    final AstronautMood astroMood = visibleMonth.month == 12
        ? AstronautMood.navidad
        : (monthMemoriesCount > 0
            ? AstronautMood.celebrando
            : AstronautMood.normal);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isLandscape =
            constraints.maxWidth > constraints.maxHeight &&
                constraints.maxWidth >= 640;

        // Encabezado deslizable superior (fuera del ListView -> arrastra directo el PageView vertical)
        final header = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: widget.onPullDownToHome ?? widget.onBackToHome,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 2),
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: RynkColors.lavenderGlow.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 16, 6),
              child: Row(
                children: [
                  if (widget.onBackToHome != null) ...[
                    IconButton(
                      tooltip: 'Volver al Astronauta',
                      onPressed: widget.onBackToHome,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 2),
                  ] else
                    const SizedBox(width: 4),
                  const MetallicPurpleHeart(size: 22),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Calendario de Racha',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: RynkColors.textPrimary,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: userHeartColor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: userHeartColor.withValues(alpha: 0.78),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MetallicPurpleHeart(
                          size: 16,
                          baseColor: userHeartColor,
                          glow: false,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${widget.controller.streak.currentStreak} d',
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
            ),
          ],
        );

        final astronautWidget = _CalendarAstronautPanel(
          isLandscape: isLandscape,
          mood: astroMood,
          visorConfig: widget.controller.visorConfig,
          speechText: speechText,
          maxHeight: constraints.maxHeight,
        );

        // Lista vertical continua e infinita de meses + detección limpia de overscroll superior
        final verticalMonthList = NotificationListener<OverscrollNotification>(
          onNotification: (notification) {
            if (notification.metrics.axis == Axis.vertical &&
                notification.metrics.pixels <= 0.5 &&
                notification.overscroll < -14) {
              _triggerPullDownToHome();
            }
            return false;
          },
          child: ListView.builder(
            key: const PageStorageKey<String>('rynk_calendar_vertical_list'),
            controller: _scrollController,
            physics: const ClampingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 100),
            itemCount: null, // Infinito hacia el futuro
            itemBuilder: (context, index) {
              final month = _monthForIndex(index);
              final mName = DateFormat('MMMM', 'es_MX').format(month);
              final mCap = '${mName[0].toUpperCase()}${mName.substring(1)}';

              return Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(left: 6, bottom: 8),
                          child: Text(
                            '$mCap ${month.year}',
                            style: const TextStyle(
                              color: RynkColors.textPrimary,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        _MonthHeartCard(
                          month: month,
                          firstDate: effectiveStart,
                          today: today,
                          momentsByDate: momentsByDate,
                          userHeartColor: userHeartColor,
                          blinkAnimation: _holidayBlinkCtrl,
                          onTapMoment: (m) {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => MomentViewerScreen(
                                  moment: m,
                                  controller: widget.controller,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );

        return Column(
          children: [
            header,
            if (!isLandscape) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                child: astronautWidget,
              ),
              Expanded(child: verticalMonthList),
            ] else
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  // En horizontal, el astronauta queda SIEMPRE FIJO a la izquierda
                  // para máxima fluidez visual sin saltos de layout.
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width:
                            (constraints.maxWidth * 0.30).clamp(210.0, 310.0),
                        child: Center(child: astronautWidget),
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: verticalMonthList),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CalendarAstronautPanel extends StatelessWidget {
  const _CalendarAstronautPanel({
    required this.isLandscape,
    required this.mood,
    required this.visorConfig,
    required this.speechText,
    required this.maxHeight,
  });

  final bool isLandscape;
  final AstronautMood mood;
  final AstronautVisorConfig visorConfig;
  final String speechText;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final bubble = AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: Container(
        key: ValueKey(speechText),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          gradient: RynkColors.purpleCardGradient,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: RynkColors.purpleBright.withValues(alpha: 0.78),
            width: 1.3,
          ),
        ),
        child: Text(
          speechText,
          textAlign: isLandscape ? TextAlign.center : TextAlign.left,
          style: const TextStyle(
            color: RynkColors.lavenderSoft,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            height: 1.35,
          ),
        ),
      ),
    );

    if (isLandscape) {
      final astroSize = (maxHeight * 0.42).clamp(155.0, 240.0);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          bubble,
          const SizedBox(height: 10),
          AstronautAvatarWidget(
            mood: mood,
            visorConfig: visorConfig,
            size: astroSize,
            enableFloatAnimation: true,
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AstronautAvatarWidget(
          mood: mood,
          visorConfig: visorConfig,
          size: 94,
          enableFloatAnimation: true,
        ),
        const SizedBox(width: 10),
        Expanded(child: bubble),
      ],
    );
  }
}

class _MonthHeartCard extends StatelessWidget {
  const _MonthHeartCard({
    required this.month,
    required this.firstDate,
    required this.today,
    required this.momentsByDate,
    required this.userHeartColor,
    required this.blinkAnimation,
    required this.onTapMoment,
  });

  final DateTime month;
  final DateTime firstDate;
  final DateTime today;
  final Map<String, Moment> momentsByDate;
  final Color userHeartColor;
  final Animation<double> blinkAnimation;
  final ValueChanged<Moment> onTapMoment;

  static const _weekdays = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingBlanks = (month.weekday - 1) % 7; // Lunes = 0

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: RynkColors.surfaceCard.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: RynkColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: _weekdays
                .map(
                  (w) => Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: const TextStyle(
                          color: RynkColors.textMuted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 6,
              childAspectRatio: 0.92,
            ),
            itemCount: leadingBlanks + daysInMonth,
            itemBuilder: (context, index) {
              if (index < leadingBlanks) {
                return const SizedBox.shrink();
              }
              final dayNum = index - leadingBlanks + 1;
              final date = DateTime(month.year, month.month, dayNum);
              final isBeforeStart = date.isBefore(firstDate);
              final isFuture = date.isAfter(today);
              final dateKey = StreakService.formatDateKey(date);
              final moment = momentsByDate[dateKey];
              final isLogged = moment != null;
              final special = SpecialDatesCalendar.forDate(date);
              final isHoliday = special != null;
              final isChristmasGiftDay = date.month == 12 && date.day == 25;

              if (isBeforeStart) {
                return Opacity(
                  opacity: 0.18,
                  child: Center(
                    child: Text(
                      '$dayNum',
                      style: const TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ),
                );
              }

              return GestureDetector(
                onTap: moment != null
                    ? () {
                        FeedbackService.playCalendarHeartTap();
                        onTapMoment(moment);
                      }
                    : isHoliday
                        ? () {
                            FeedbackService.playCalendarHeartTap();
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '✦ ${special.title}: ${special.subtitle}',
                                  ),
                                ),
                              );
                          }
                        : null,
                child: AnimatedBuilder(
                  animation: blinkAnimation,
                  builder: (context, _) {
                    final pulse =
                        Curves.easeInOut.transform(blinkAnimation.value);
                    final holidayScale =
                        isHoliday && !isLogged ? (0.92 + 0.20 * pulse) : 1.0;

                    final Color fillColor;
                    final Color borderColor;
                    double glowStrength = 0.0;

                    if (isHoliday) {
                      fillColor = isLogged
                          ? RynkColors.purplePrimary
                          : Color.lerp(
                              const Color(0xFF1F0D42),
                              const Color(0xFF8B5CF6),
                              0.18 + 0.72 * pulse,
                            )!;
                      borderColor = Color.lerp(
                        const Color(0xFF5B21B6),
                        const Color(0xFFE9D5FF),
                        pulse,
                      )!;
                      glowStrength = isLogged ? 0.65 : (0.18 + 0.78 * pulse);
                    } else if (isLogged) {
                      fillColor = userHeartColor;
                      borderColor = userHeartColor;
                      glowStrength = 0.5;
                    } else {
                      fillColor = RynkColors.obsidian
                          .withValues(alpha: isFuture ? 0.35 : 0.78);
                      borderColor = RynkColors.purpleDeep
                          .withValues(alpha: isFuture ? 0.35 : 0.68);
                    }

                    return Transform.scale(
                      scale: holidayScale,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 39,
                            height: 39,
                            child: CustomPaint(
                              painter: _CalendarHeartCellPainter(
                                fillColor: fillColor,
                                borderColor: borderColor,
                                glowStrength: glowStrength,
                                metallic: isLogged || isHoliday,
                              ),
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Text(
                                    '$dayNum',
                                    style: TextStyle(
                                      color: isLogged
                                          ? (userHeartColor.computeLuminance() >
                                                      0.7 &&
                                                  !isHoliday
                                              ? RynkColors.pitchBlack
                                              : Colors.white)
                                          : isHoliday
                                              ? Colors.white
                                              : (isFuture
                                                  ? RynkColors.textMuted
                                                  : RynkColors.textSecondary),
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (isHoliday)
                            Positioned(
                              top: 0,
                              right: 0,
                              child: Container(
                                width: 15,
                                height: 15,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Color.lerp(
                                    RynkColors.purplePrimary,
                                    RynkColors.lavenderGlow,
                                    pulse,
                                  ),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(
                                      alpha: 0.65 + 0.35 * pulse,
                                    ),
                                    width: 1.0,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: RynkColors.purpleBright
                                          .withValues(alpha: 0.4 + 0.55 * pulse),
                                      blurRadius: 7,
                                    ),
                                  ],
                                ),
                                child: Text(
                                  isChristmasGiftDay ? '🎁' : '✦',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: isChristmasGiftDay ? 7.5 : 8.5,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              MetallicPurpleHeart(
                size: 14,
                baseColor: userHeartColor,
                glow: false,
              ),
              const SizedBox(width: 5),
              const Text(
                'Completado',
                style: TextStyle(color: RynkColors.textMuted, fontSize: 11),
              ),
              const SizedBox(width: 14),
              const MetallicPurpleHeart(size: 14, glow: true),
              const SizedBox(width: 5),
              const Text(
                '✦ Fecha especial / Regalo 25 dic',
                style: TextStyle(color: RynkColors.lavenderGlow, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CalendarHeartCellPainter extends CustomPainter {
  const _CalendarHeartCellPainter({
    required this.fillColor,
    required this.borderColor,
    required this.glowStrength,
    required this.metallic,
  });

  final Color fillColor;
  final Color borderColor;
  final double glowStrength;
  final bool metallic;

  @override
  void paint(Canvas canvas, Size size) {
    final path = buildRynkHeartPath(size, inset: 1.2);
    if (glowStrength > 0.01) {
      canvas.drawPath(
        path,
        Paint()
          ..color = borderColor.withValues(alpha: glowStrength.clamp(0.0, 0.95))
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            4 + glowStrength * 6,
          ),
      );
    }

    if (metallic) {
      final hsl = HSLColor.fromColor(fillColor);
      final dark = hsl
          .withLightness((hsl.lightness * 0.5).clamp(0.10, 0.85))
          .toColor();
      final light = hsl
          .withLightness((hsl.lightness * 1.25).clamp(0.32, 0.95))
          .toColor();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [dark, fillColor, light, dark],
          ).createShader(Offset.zero & size),
      );
    } else {
      canvas.drawPath(path, Paint()..color = fillColor);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(covariant _CalendarHeartCellPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.glowStrength != glowStrength ||
      oldDelegate.metallic != metallic;
}
