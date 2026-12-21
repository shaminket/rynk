import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/models/space_weather.dart';
import '../../core/services/astronaut_prefs_service.dart';
import '../../core/services/streak_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../data/models/moment_model.dart';
import '../../shared/widgets/constellation_backdrop.dart';
import '../../shared/widgets/export_format_sheet.dart';
import '../../shared/widgets/rynk_heart.dart';
import '../astronaut/astronaut_avatar_widget.dart';
import 'timelapse_player_screen.dart';

/// Periodos oficiales de resúmenes locales en Rynk:
/// - RynkWeek: últimos 7 días / semana actual.
/// - RynkMonth: mes actual.
/// - Rynkear: año actual (especial completo desde el 1 de diciembre y vista previa acumulada).
enum RynkSummaryPeriod {
  week('RynkWeek'),
  month('RynkMonth'),
  year('Rynkear');

  const RynkSummaryPeriod(this.label);
  final String label;
}

/// Pantalla de Resúmenes oficiales (**RynkWeek**, **RynkMonth** y **Rynkear**),
/// calculada 100% en local desde `sqflite`, con Clima Espacial dominante,
/// reproductor Timelapse ("Tu vida en segundos") y exportación en 6 proporciones exactas.
class RynkSummariesScreen extends StatefulWidget {
  const RynkSummariesScreen({
    super.key,
    required this.controller,
    this.isEmbedded = false,
    this.onBackToHome,
  });

  final RynkController controller;
  final bool isEmbedded;
  final VoidCallback? onBackToHome;

  @override
  State<RynkSummariesScreen> createState() => _RynkSummariesScreenState();
}

class _RynkSummariesScreenState extends State<RynkSummariesScreen> {
  final PageController _cardPageController = PageController();

  RynkSummaryPeriod _selectedPeriod = RynkSummaryPeriod.year;
  int _currentCardIndex = 0;

  @override
  void dispose() {
    _cardPageController.dispose();
    super.dispose();
  }

  void _selectPeriod(RynkSummaryPeriod period) {
    if (_selectedPeriod == period) return;
    setState(() {
      _selectedPeriod = period;
      _currentCardIndex = 0;
    });
    if (_cardPageController.hasClients) {
      _cardPageController.jumpToPage(0);
    }
  }

  List<Moment> _filterMomentsForPeriod(
    List<Moment> allMoments,
    DateTime now,
    RynkSummaryPeriod period,
  ) {
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    return switch (period) {
      RynkSummaryPeriod.week => () {
          final start = DateTime(now.year, now.month, now.day)
              .subtract(const Duration(days: 6));
          return allMoments
              .where(
                (m) =>
                    !m.createdAt.isBefore(start) &&
                    !m.createdAt.isAfter(todayEnd),
              )
              .toList();
        }(),
      RynkSummaryPeriod.month => allMoments
          .where(
            (m) =>
                m.createdAt.year == now.year && m.createdAt.month == now.month,
          )
          .toList(),
      RynkSummaryPeriod.year =>
        allMoments.where((m) => m.createdAt.year == now.year).toList(),
    };
  }

  _PeriodStats _computeStats(
    List<Moment> moments,
    DateTime now,
    RynkSummaryPeriod period,
  ) {
    final peopleCount = <String, int>{};
    final placeCount = <String, int>{};
    final moodCount = <SpaceWeather, int>{};
    Moment? featured;

    for (final m in moments) {
      for (final c in m.companions) {
        peopleCount[c.name] = (peopleCount[c.name] ?? 0) + 1;
      }
      final place = m.locationName.trim();
      if (place.isNotEmpty) {
        placeCount[place] = (placeCount[place] ?? 0) + 1;
      }
      final mood = SpaceWeather.fromId(m.moodWeather);
      if (mood != null) {
        moodCount[mood] = (moodCount[mood] ?? 0) + 1;
      }
      if (!m.isSealed) {
        if (featured == null) {
          featured = m;
        } else if (m.isLiveMoment && !featured.isLiveMoment) {
          featured = m;
        } else if (m.specialDateId != null && featured.specialDateId == null) {
          featured = m;
        }
      }
    }

    final sortedPeople = peopleCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedPlaces = placeCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedMoods = moodCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final refDate = switch (period) {
      RynkSummaryPeriod.year => DateTime(now.year, 12, 31),
      RynkSummaryPeriod.month => DateTime(now.year, now.month + 1, 0),
      RynkSummaryPeriod.week => now,
    };

    final streakSummary = StreakService.calculate(moments, refDate);
    final uniqueDays = moments.map((m) => m.dateKey).toSet().length;
    final revealedList =
        moments.where((m) => !m.isSealed).toList(growable: false);

    return _PeriodStats(
      moments: moments,
      revealedMoments: revealedList,
      uniqueDays: uniqueDays,
      bestStreak: streakSummary.longestStreak,
      topPeople: sortedPeople.take(4).toList(),
      topPlaces: sortedPlaces.take(4).toList(),
      moodBreakdown: sortedMoods,
      dominantMood: sortedMoods.isNotEmpty ? sortedMoods.first.key : null,
      dominantMoodCount: sortedMoods.isNotEmpty ? sortedMoods.first.value : 0,
      featuredMoment: featured,
    );
  }

  String _periodTagline(DateTime now, RynkSummaryPeriod period) {
    final monthName = DateFormat('MMMM', 'es_MX').format(now);
    final capMonth = '${monthName[0].toUpperCase()}${monthName.substring(1)}';
    return switch (period) {
      RynkSummaryPeriod.week => 'Últimos 7 días',
      RynkSummaryPeriod.month => '$capMonth ${now.year}',
      RynkSummaryPeriod.year => '${now.year}',
    };
  }

  List<_SummaryCardSpec> _buildCardSpecs({
    required _PeriodStats stats,
    required String periodLabel,
    required String periodTag,
  }) {
    const poses = [
      AstronautMood.celebrando,
      AstronautMood.normal,
      AstronautMood.juzgando,
      AstronautMood.navidad,
      AstronautMood.panico,
      AstronautMood.dormido,
    ];

    final missionCompletedBadge =
        (_selectedPeriod == RynkSummaryPeriod.week &&
                widget.controller.weeklyMission?.completed == true)
            ? '✦ MISIÓN SEMANAL CUMPLIDA'
            : null;
    final duoOfTheYear = _selectedPeriod == RynkSummaryPeriod.year
        ? widget.controller.achievements.duoOfTheYear
        : null;

    final showMoodCard = (_selectedPeriod == RynkSummaryPeriod.month ||
            _selectedPeriod == RynkSummaryPeriod.year) &&
        stats.dominantMood != null;

    return [
      _SummaryCardSpec(
        eyebrow: '${periodLabel.toUpperCase()} · ${periodTag.toUpperCase()} ✦',
        missionBadgeText: missionCompletedBadge,
        title:
            '${stats.uniqueDays} día${stats.uniqueDays == 1 ? '' : 's'} convertidos en corazones',
        subtitle:
            'Guardaste ${stats.moments.length} recuerdo${stats.moments.length == 1 ? '' : 's'} con una mejor racha de ${stats.bestStreak} día${stats.bestStreak == 1 ? '' : 's'} en este periodo.',
        mood: poses[0],
        highlightStat: '${stats.bestStreak} d',
        highlightLabel: 'MEJOR RACHA',
      ),
      if (showMoodCard)
        _SummaryCardSpec(
          eyebrow: 'CLIMA ESPACIAL · ${periodLabel.toUpperCase()} ✦',
          title: 'Clima dominante: ${stats.dominantMood!.label}',
          subtitle:
              '${stats.dominantMood!.subtitle} · Registrado en ${stats.dominantMoodCount} recuerdo${stats.dominantMoodCount == 1 ? '' : 's'} de $periodTag.',
          mood: poses[1],
          rankRows: stats.moodBreakdown
              .take(4)
              .map((e) => MapEntry(e.key.label, '${e.value}x'))
              .toList(),
        ),
      _SummaryCardSpec(
        eyebrow: 'TRIPULACIÓN · ${periodLabel.toUpperCase()}',
        title: stats.topPeople.isEmpty
            ? 'Modo explorador solitario'
            : 'Tus personas más frecuentes',
        subtitle: stats.topPeople.isEmpty
            ? 'No etiquetaste contactos en este periodo. Misterioso, me gusta.'
            : 'Quienes más aparecieron en tus recuerdos:',
        mood: stats.topPeople.isEmpty ? poses[2] : poses[1],
        rankRows: stats.topPeople
            .map((e) => MapEntry(e.key, '${e.value} veces'))
            .toList(),
      ),
      _SummaryCardSpec(
        eyebrow: 'MAPA ESTELAR · ${periodLabel.toUpperCase()}',
        title: stats.topPlaces.isEmpty
            ? 'Sin coordenadas registradas'
            : 'Tus lugares repetidos',
        subtitle: 'Los escenarios donde más brilló tu bitácora:',
        mood: poses[3],
        rankRows: stats.topPlaces
            .map((e) => MapEntry(e.key, '${e.value}x'))
            .toList(),
      ),
      if (duoOfTheYear != null)
        _SummaryCardSpec(
          eyebrow: 'DÚO DEL AÑO · ${duoOfTheYear.year} ✦',
          title: 'Tú y ${duoOfTheYear.personName}',
          subtitle:
              'Compartieron ${duoOfTheYear.count} recuerdos juntos este año. ¡Logro secreto Dúo Perfecto desbloqueado!',
          mood: poses[0],
          duoCollageMoments: duoOfTheYear.moments,
        ),
      if (stats.featuredMoment != null)
        _SummaryCardSpec(
          eyebrow: 'FOTO DESTACADA · ${periodLabel.toUpperCase()} ✦',
          title: stats.featuredMoment!.locationName.isEmpty
              ? 'Recuerdo destacado'
              : stats.featuredMoment!.locationName,
          subtitle: stats.featuredMoment!.story,
          mood: poses[4],
          featuredMoment: stats.featuredMoment,
        ),
    ];
  }

  void _openTimelapse(_PeriodStats stats, String periodLabel, String periodTag) {
    if (stats.revealedMoments.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TimelapsePlayerScreen(
          title: '$periodLabel · $periodTag',
          moments: stats.revealedMoments,
          heartFrameColor: widget.controller.heartFramePalette.accent,
        ),
      ),
    );
  }

  Future<void> _openExportSheet(
    _SummaryCardSpec spec,
    String periodLabel,
    String periodTag,
  ) async {
    final cardPalette = widget.controller.cardStylePalette;
    final heartFrameColor = widget.controller.heartFramePalette.accent;
    final visorConfig = widget.controller.visorConfig;

    await showMultiFormatExportSheet(
      context: context,
      sheetTitle: 'Exportar $periodLabel',
      filePrefix: 'rynk_${periodLabel.toLowerCase()}',
      shareText: 'Mi $periodLabel $periodTag en Rynk (by ShaMynKet) ✦',
      cardBuilder: (format) => AdaptiveSummaryExportCard(
        format: format,
        palette: cardPalette,
        heartFrameColor: heartFrameColor,
        eyebrow: spec.eyebrow,
        title: spec.title,
        subtitle: spec.subtitle,
        visorConfig: visorConfig,
        astronautMood: spec.mood,
        highlightStat: spec.highlightStat,
        highlightLabel: spec.highlightLabel,
        rankRows: spec.rankRows,
        featuredMoment: spec.featuredMoment,
        missionBadgeText: spec.missionBadgeText,
        duoCollageMoments: spec.duoCollageMoments,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.controller.referenceNow;
    final periodMoments = _filterMomentsForPeriod(
      widget.controller.moments,
      now,
      _selectedPeriod,
    );
    final stats = _computeStats(periodMoments, now, _selectedPeriod);
    final periodLabel = _selectedPeriod.label;
    final periodTag = _periodTagline(now, _selectedPeriod);
    final isRynkearOfficial =
        _selectedPeriod == RynkSummaryPeriod.year && now.month == 12;
    final canPlayTimelapse = (_selectedPeriod == RynkSummaryPeriod.month ||
            _selectedPeriod == RynkSummaryPeriod.year) &&
        stats.revealedMoments.isNotEmpty;
    final visorConfig = widget.controller.visorConfig;
    final cardPalette = widget.controller.cardStylePalette;
    final heartFrameColor = widget.controller.heartFramePalette.accent;
    final scheme = Theme.of(context).colorScheme;

    final specs = _buildCardSpecs(
      stats: stats,
      periodLabel: periodLabel,
      periodTag: periodTag,
    );
    final clampedIndex = _currentCardIndex.clamp(0, specs.length - 1);

    final content = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Row(
            children: [
              MetallicPurpleHeart(
                size: 20,
                baseColor: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$periodLabel · $periodTag',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: RynkColors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (canPlayTimelapse)
                Tooltip(
                  message: 'Timelapse: tu vida en segundos',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () =>
                        _openTimelapse(stats, periodLabel, periodTag),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: RynkColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: RynkColors.electricBlue.withValues(alpha: 0.65),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.play_arrow_rounded,
                            color: RynkColors.electricBlue,
                            size: 16,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Timelapse',
                            style: TextStyle(
                              color: RynkColors.lavenderSoft,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (widget.onBackToHome != null)
                IconButton(
                  tooltip: 'Volver a Inicio',
                  onPressed: widget.onBackToHome,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: scheme.secondary,
                    size: 26,
                  ),
                ),
            ],
          ),
        ),

        // Selector estilo píldora: RynkWeek · RynkMonth · Rynkear
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: RynkColors.surfaceCard.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: RynkColors.borderSubtle),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: RynkSummaryPeriod.values.map((period) {
                final selected = _selectedPeriod == period;
                return GestureDetector(
                  onTap: () => _selectPeriod(period),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: selected
                          ? LinearGradient(
                              colors: [
                                scheme.primary,
                                RynkColors.electricBlue,
                              ],
                            )
                          : null,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      period.label,
                      style: TextStyle(
                        color: selected
                            ? Colors.white
                            : RynkColors.textSecondary,
                        fontSize: 12.5,
                        fontWeight:
                            selected ? FontWeight.w900 : FontWeight.w700,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),

        if ((_selectedPeriod == RynkSummaryPeriod.month ||
                _selectedPeriod == RynkSummaryPeriod.year) &&
            stats.dominantMood != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: stats.dominantMood!.color.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: stats.dominantMood!.color.withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    stats.dominantMood!.icon,
                    size: 15,
                    color: stats.dominantMood!.color,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Clima espacial dominante: ${stats.dominantMood!.label} (${stats.dominantMood!.subtitle})',
                    style: const TextStyle(
                      color: RynkColors.lavenderSoft,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),

        if (_selectedPeriod == RynkSummaryPeriod.year && !isRynkearOfficial)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: RynkColors.surfaceElevated.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: RynkColors.borderSubtle),
              ),
              child: Text(
                'Vista previa acumulada · El Rynkear completo se desbloquea el 1 de diciembre.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: scheme.secondary,
                  fontSize: 11.5,
                ),
              ),
            ),
          ),

        Expanded(
          child: stats.moments.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AstronautAvatarWidget(
                          mood: AstronautMood.dormido,
                          visorConfig: visorConfig,
                          size: 150,
                          enableFloatAnimation: true,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Aún no hay recuerdos en $periodLabel',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RynkColors.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Cuando guardes fotos en $periodTag, aquí aparecerán tus tarjetas listas para compartir en 6 formatos.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: RynkColors.textSecondary,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 820),
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: PageView.builder(
                                controller: _cardPageController,
                                physics: const BouncingScrollPhysics(),
                                itemCount: specs.length,
                                onPageChanged: (i) =>
                                    setState(() => _currentCardIndex = i),
                                itemBuilder: (context, idx) {
                                  final spec = specs[idx];
                                  return FittedBox(
                                    fit: BoxFit.contain,
                                    child: SizedBox(
                                      width: 800,
                                      height: 450,
                                      child: AdaptiveSummaryExportCard(
                                        format: RynkExportFormat.horizontal16x9,
                                        palette: cardPalette,
                                        heartFrameColor: heartFrameColor,
                                        eyebrow: spec.eyebrow,
                                        title: spec.title,
                                        subtitle: spec.subtitle,
                                        visorConfig: visorConfig,
                                        astronautMood: spec.mood,
                                        highlightStat: spec.highlightStat,
                                        highlightLabel: spec.highlightLabel,
                                        rankRows: spec.rankRows,
                                        featuredMoment: spec.featuredMoment,
                                        missionBadgeText: spec.missionBadgeText,
                                        duoCollageMoments:
                                            spec.duoCollageMoments,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        specs.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: clampedIndex == i ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: clampedIndex == i
                                ? scheme.primary
                                : RynkColors.borderSubtle,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () => _openExportSheet(
                              specs[clampedIndex],
                              periodLabel,
                              periodTag,
                            ),
                            icon: const Icon(Icons.share_rounded),
                            label: Text(
                              'Compartir $periodLabel (elegir formato)',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),

        if (widget.isEmbedded)
          GestureDetector(
            onTap: widget.onBackToHome,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.keyboard_arrow_up_rounded,
                    size: 16,
                    color: scheme.secondary.withValues(alpha: 0.52),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Desliza arriba para volver a Inicio',
                    style: TextStyle(
                      color: scheme.secondary.withValues(alpha: 0.48),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );

    if (widget.isEmbedded) {
      return content;
    }

    return Scaffold(
      body: ConstellationBackdrop(
        child: SafeArea(child: content),
      ),
    );
  }
}

class _PeriodStats {
  const _PeriodStats({
    required this.moments,
    required this.revealedMoments,
    required this.uniqueDays,
    required this.bestStreak,
    required this.topPeople,
    required this.topPlaces,
    required this.moodBreakdown,
    required this.dominantMood,
    required this.dominantMoodCount,
    required this.featuredMoment,
  });

  final List<Moment> moments;
  final List<Moment> revealedMoments;
  final int uniqueDays;
  final int bestStreak;
  final List<MapEntry<String, int>> topPeople;
  final List<MapEntry<String, int>> topPlaces;
  final List<MapEntry<SpaceWeather, int>> moodBreakdown;
  final SpaceWeather? dominantMood;
  final int dominantMoodCount;
  final Moment? featuredMoment;
}

class _SummaryCardSpec {
  const _SummaryCardSpec({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.mood,
    this.highlightStat,
    this.highlightLabel,
    this.rankRows = const [],
    this.featuredMoment,
    this.missionBadgeText,
    this.duoCollageMoments = const [],
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final AstronautMood mood;
  final String? highlightStat;
  final String? highlightLabel;
  final List<MapEntry<String, String>> rankRows;
  final Moment? featuredMoment;
  final String? missionBadgeText;
  final List<Moment> duoCollageMoments;
}
