import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/calendar/special_dates.dart';
import '../../core/services/astronaut_prefs_service.dart';
import '../../core/theme/rynk_theme.dart';
import '../../core/theme/rynk_theme_palette.dart';
import '../../data/models/moment_model.dart';
import '../../features/astronaut/astronaut_avatar_widget.dart';
import 'rynk_heart.dart';

/// Las 6 proporciones exactas de exportación para redes sociales.
enum RynkExportFormat {
  vertical9x16(
    id: '9:16',
    label: '9:16',
    subtitle: 'Stories / Reels',
    canvasSize: Size(450, 800),
  ),
  horizontal16x9(
    id: '16:9',
    label: '16:9',
    subtitle: 'Horizontal',
    canvasSize: Size(800, 450),
  ),
  panoramic21x9(
    id: '21:9',
    label: '21:9',
    subtitle: 'Panorámica',
    canvasSize: Size(945, 405),
  ),
  classic4x3(
    id: '4:3',
    label: '4:3',
    subtitle: 'Clásico',
    canvasSize: Size(720, 540),
  ),
  portrait3x4(
    id: '3:4',
    label: '3:4',
    subtitle: 'Retrato Feed',
    canvasSize: Size(540, 720),
  ),
  square1x1(
    id: '1:1',
    label: '1:1',
    subtitle: 'Cuadrado',
    canvasSize: Size(640, 640),
  );

  const RynkExportFormat({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.canvasSize,
  });

  final String id;
  final String label;
  final String subtitle;
  final Size canvasSize;

  double get ratio => canvasSize.width / canvasSize.height;
  bool get isTall => ratio < 0.9;
  bool get isWide => ratio > 1.25;
  bool get isUltraWide => ratio >= 2.0;

  static RynkExportFormat byId(String? id) {
    for (final f in values) {
      if (f.id == id) return f;
    }
    return horizontal16x9;
  }
}

class ExportFormatPrefs {
  ExportFormatPrefs._();
  static const _kLastFormat = 'rynk_last_export_format';

  static Future<RynkExportFormat> load() async {
    final prefs = await SharedPreferences.getInstance();
    return RynkExportFormat.byId(prefs.getString(_kLastFormat));
  }

  static Future<void> save(RynkExportFormat format) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastFormat, format.id);
  }
}

/// Abre el selector limpio multi-formato (6 proporciones exactas) con vista previa
/// instantánea y exportación PNG en alta calidad (`RepaintBoundary` a 3x).
Future<bool> showMultiFormatExportSheet({
  required BuildContext context,
  required String sheetTitle,
  required String filePrefix,
  required String shareText,
  required Widget Function(RynkExportFormat format) cardBuilder,
}) async {
  final savedFormat = await ExportFormatPrefs.load();
  if (!context.mounted) return false;

  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MultiFormatExportModal(
      initialFormat: savedFormat,
      sheetTitle: sheetTitle,
      filePrefix: filePrefix,
      shareText: shareText,
      cardBuilder: cardBuilder,
    ),
  );
  return result == true;
}

class _MultiFormatExportModal extends StatefulWidget {
  const _MultiFormatExportModal({
    required this.initialFormat,
    required this.sheetTitle,
    required this.filePrefix,
    required this.shareText,
    required this.cardBuilder,
  });

  final RynkExportFormat initialFormat;
  final String sheetTitle;
  final String filePrefix;
  final String shareText;
  final Widget Function(RynkExportFormat format) cardBuilder;

  @override
  State<_MultiFormatExportModal> createState() =>
      _MultiFormatExportModalState();
}

class _MultiFormatExportModalState extends State<_MultiFormatExportModal> {
  final GlobalKey _exportKey = GlobalKey();
  late RynkExportFormat _format;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _format = widget.initialFormat;
  }

  Future<void> _selectFormat(RynkExportFormat format) async {
    if (_format == format) return;
    setState(() => _format = format);
    await ExportFormatPrefs.save(format);
  }

  Future<void> _exportAndShare() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final boundary = _exportKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw Exception('No se pudo capturar la vista previa.');
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw Exception('No se pudo codificar la imagen PNG.');
      }

      final tempDir = await getTemporaryDirectory();
      final ratioTag = _format.id.replaceAll(':', 'x');
      final outPath = p.join(
        tempDir.path,
        '${widget.filePrefix}_${ratioTag}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      final file = File(outPath);
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      await Share.shareXFiles(
        [XFile(outPath, mimeType: 'image/png')],
        text: widget.shareText,
      );

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo exportar la imagen: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mq = MediaQuery.of(context);
    final maxSheetHeight = mq.size.height * 0.90;

    return Container(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.45)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.secondary.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
              child: Row(
                children: [
                  const MetallicPurpleHeart(size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.sheetTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: RynkColors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),

            // Selector de las 6 proporciones exactas
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: RynkExportFormat.values.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (ctx, i) {
                  final fmt = RynkExportFormat.values[i];
                  final selected = fmt == _format;
                  return ChoiceChip(
                    selected: selected,
                    onSelected: (_) => _selectFormat(fmt),
                    selectedColor: scheme.primary.withValues(alpha: 0.34),
                    backgroundColor: RynkColors.obsidian,
                    side: BorderSide(
                      color: selected
                          ? scheme.secondary
                          : RynkColors.borderSubtle,
                      width: selected ? 1.5 : 1.0,
                    ),
                    label: Text(
                      '${fmt.label} · ${fmt.subtitle}',
                      style: TextStyle(
                        color: selected
                            ? Colors.white
                            : RynkColors.textSecondary,
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ),

            // Vista previa instantánea con RepaintBoundary
            Flexible(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: _format.ratio,
                    child: RepaintBoundary(
                      key: _exportKey,
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: _format.canvasSize.width,
                          height: _format.canvasSize.height,
                          child: widget.cardBuilder(_format),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Botón de compartir
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _exporting ? null : _exportAndShare,
                    icon: _exporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.share_rounded),
                    label: Text(
                      _exporting
                          ? 'Exportando (${_format.label})...'
                          : 'Compartir imagen (${_format.label})',
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta adaptable de Resúmenes (`RynkWeek`, `RynkMonth`, `Rynkear`) para las 6 proporciones.
class AdaptiveSummaryExportCard extends StatelessWidget {
  const AdaptiveSummaryExportCard({
    super.key,
    required this.format,
    required this.palette,
    required this.heartFrameColor,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.visorConfig,
    required this.astronautMood,
    this.highlightStat,
    this.highlightLabel,
    this.rankRows = const [],
    this.featuredMoment,
    this.missionBadgeText,
    this.duoCollageMoments = const [],
  });

  final RynkExportFormat format;
  final RynkThemePalette palette;
  final Color heartFrameColor;
  final String eyebrow;
  final String title;
  final String subtitle;
  final AstronautVisorConfig visorConfig;
  final AstronautMood astronautMood;
  final String? highlightStat;
  final String? highlightLabel;
  final List<MapEntry<String, String>> rankRows;
  final Moment? featuredMoment;
  final String? missionBadgeText;
  final List<Moment> duoCollageMoments;

  @override
  Widget build(BuildContext context) {
    final isTall = format.isTall;
    final isUltraWide = format.isUltraWide;
    final padding = isUltraWide ? 24.0 : (isTall ? 28.0 : 30.0);

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          gradient: palette.cardGradient,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: palette.glow.withValues(alpha: 0.65),
            width: 2.2,
          ),
        ),
        child: isTall ? _buildTallLayout() : _buildWideOrSquareLayout(),
      ),
    );
  }

  Widget _buildTallLayout() {
    final hasExtra = rankRows.isNotEmpty ||
        featuredMoment != null ||
        duoCollageMoments.isNotEmpty;
    final isVeryTall = format == RynkExportFormat.vertical9x16;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _eyebrowWidget(12.5),
        if (missionBadgeText != null) ...[
          const SizedBox(height: 8),
          _missionSealChip(),
        ],
        const SizedBox(height: 10),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: RynkColors.textPrimary,
            fontSize: isVeryTall ? 28 : 26,
            fontWeight: FontWeight.w900,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: RynkColors.textSecondary,
            fontSize: 14,
            height: 1.4,
          ),
        ),
        if (highlightStat != null && highlightLabel != null) ...[
          const SizedBox(height: 16),
          _statBadge(),
        ],
        const SizedBox(height: 16),
        Expanded(
          child: Center(
            child: duoCollageMoments.isNotEmpty
                ? _duoHeartCollage(itemSize: isVeryTall ? 116 : 98)
                : featuredMoment != null
                    ? RynkHeartPhoto(
                        photoPath: featuredMoment!.photoPath,
                        size: isVeryTall ? 260 : 210,
                        cropOffsetX: featuredMoment!.cropOffsetX,
                        cropOffsetY: featuredMoment!.cropOffsetY,
                        cropScale: featuredMoment!.cropScale,
                        filterId: featuredMoment!.filterId,
                        isLiveMoment: featuredMoment!.isLiveMoment,
                        accentColor: heartFrameColor,
                      )
                    : rankRows.isNotEmpty
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: rankRows
                            .asMap()
                            .entries
                            .map((e) => _rankItem(e.key + 1, e.value))
                            .toList(),
                      )
                    : AstronautAvatarWidget(
                        mood: astronautMood,
                        visorConfig: visorConfig,
                        size: isVeryTall ? 290 : 240,
                        enableFloatAnimation: false,
                      ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (hasExtra) ...[
              AstronautAvatarWidget(
                mood: astronautMood,
                visorConfig: visorConfig,
                size: 86,
                enableFloatAnimation: false,
              ),
              const SizedBox(width: 10),
            ],
            Expanded(child: _brandSeal()),
          ],
        ),
      ],
    );
  }

  Widget _buildWideOrSquareLayout() {
    final isUltraWide = format.isUltraWide;
    final isSquare = format == RynkExportFormat.square1x1;
    final hasExtra = rankRows.isNotEmpty ||
        featuredMoment != null ||
        duoCollageMoments.isNotEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: isUltraWide ? 12 : 11,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _eyebrowWidget(isUltraWide ? 12 : 13),
              if (missionBadgeText != null) ...[
                const SizedBox(height: 6),
                _missionSealChip(),
              ],
              SizedBox(height: isUltraWide ? 8 : 12),
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: RynkColors.textPrimary,
                  fontSize: isUltraWide ? 27 : (isSquare ? 26 : 30),
                  fontWeight: FontWeight.w900,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                maxLines: isUltraWide ? 2 : 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: RynkColors.textSecondary,
                  fontSize: isUltraWide ? 13.5 : 14.5,
                  height: 1.38,
                ),
              ),
              const Spacer(),
              if (highlightStat != null && highlightLabel != null) ...[
                _statBadge(),
                SizedBox(height: isUltraWide ? 10 : 14),
              ],
              _brandSeal(),
            ],
          ),
        ),
        SizedBox(width: isUltraWide ? 20 : 22),
        Expanded(
          flex: isUltraWide ? 10 : 9,
          child: !hasExtra
              ? Center(
                  child: AstronautAvatarWidget(
                    mood: astronautMood,
                    visorConfig: visorConfig,
                    size: isUltraWide ? 270 : (isSquare ? 260 : 300),
                    enableFloatAnimation: false,
                  ),
                )
              : Stack(
                  children: [
                    Positioned.fill(
                      child: Padding(
                        padding: EdgeInsets.only(bottom: isUltraWide ? 28 : 42),
                        child: Center(
                          child: duoCollageMoments.isNotEmpty
                              ? _duoHeartCollage(
                                  itemSize: isUltraWide ? 96 : 104,
                                )
                              : featuredMoment != null
                              ? RynkHeartPhoto(
                                  photoPath: featuredMoment!.photoPath,
                                  size: isUltraWide ? 210 : (isSquare ? 215 : 200),
                                  cropOffsetX: featuredMoment!.cropOffsetX,
                                  cropOffsetY: featuredMoment!.cropOffsetY,
                                  cropScale: featuredMoment!.cropScale,
                                  filterId: featuredMoment!.filterId,
                                  isLiveMoment: featuredMoment!.isLiveMoment,
                                  accentColor: heartFrameColor,
                                )
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: rankRows
                                      .asMap()
                                      .entries
                                      .map((e) => _rankItem(e.key + 1, e.value))
                                      .toList(),
                                ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: -4,
                      child: AstronautAvatarWidget(
                        mood: astronautMood,
                        visorConfig: visorConfig,
                        size: isUltraWide ? 96 : 112,
                        enableFloatAnimation: false,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _eyebrowWidget(double size) => Text(
        eyebrow,
        style: TextStyle(
          color: palette.glow,
          fontSize: size,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.5,
        ),
      );

  Widget _missionSealChip() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF1E3A8A).withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF38BDF8).withValues(alpha: 0.78),
          ),
        ),
        child: Text(
          missionBadgeText!,
          style: const TextStyle(
            color: Color(0xFFE0F2FE),
            fontSize: 10,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
          ),
        ),
      );

  Widget _duoHeartCollage({required double itemSize}) {
    final items = duoCollageMoments.take(4).toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: items
          .map(
            (m) => RynkHeartPhoto(
              photoPath: m.photoPath,
              size: itemSize,
              cropOffsetX: m.cropOffsetX,
              cropOffsetY: m.cropOffsetY,
              cropScale: m.cropScale,
              filterId: m.filterId,
              isLiveMoment: m.isLiveMoment,
              accentColor: heartFrameColor,
              strokeWidth: 2.2,
            ),
          )
          .toList(),
    );
  }

  Widget _statBadge() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: palette.accent.withValues(alpha: 0.24),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: palette.glow.withValues(alpha: 0.65)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.local_fire_department_rounded,
              color: palette.glow,
              size: 24,
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  highlightStat!,
                  style: const TextStyle(
                    color: RynkColors.textPrimary,
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  highlightLabel!,
                  style: TextStyle(
                    color: palette.glow,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _rankItem(int rank, MapEntry<String, String> entry) => Container(
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: palette.surfaceCard.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Row(
          children: [
            Text(
              '#$rank',
              style: TextStyle(
                color: palette.glow,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                entry.key,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: RynkColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            Text(
              entry.value,
              style: const TextStyle(
                color: RynkColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );

  Widget _brandSeal() => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MetallicPurpleHeart(
            size: 16,
            baseColor: palette.accent,
            glow: false,
          ),
          const SizedBox(width: 7),
          const Flexible(
            child: Text(
              'Rynk by ShaMynKet · rynk.shaminket.com',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: RynkColors.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
}

/// Tarjeta adaptable de Historia Individual para las 6 proporciones exactas.
class AdaptiveStoryExportCard extends StatelessWidget {
  const AdaptiveStoryExportCard({
    super.key,
    required this.format,
    required this.palette,
    required this.heartFrameColor,
    required this.moment,
    required this.activePhotoPath,
    required this.isPrimaryPhoto,
    required this.special,
    required this.dateFormatted,
    required this.visorConfig,
    required this.astronautMood,
  });

  final RynkExportFormat format;
  final RynkThemePalette palette;
  final Color heartFrameColor;
  final Moment moment;
  final String activePhotoPath;
  final bool isPrimaryPhoto;
  final SpecialDateEvent? special;
  final String dateFormatted;
  final AstronautVisorConfig visorConfig;
  final AstronautMood astronautMood;

  @override
  Widget build(BuildContext context) {
    final companionsLabel = moment.companions.isNotEmpty
        ? moment.companions.map((c) => c.name).join(', ')
        : moment.isSolo
            ? 'Plan en solitario'
            : null;
    final isTall = format.isTall;
    final isUltraWide = format.isUltraWide;

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: EdgeInsets.all(isUltraWide ? 22 : 26),
        decoration: BoxDecoration(
          gradient: palette.cardGradient,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(
            color: palette.glow.withValues(alpha: 0.7),
            width: 2.2,
          ),
        ),
        child: isTall
            ? _buildTallStory(companionsLabel)
            : _buildWideOrSquareStory(companionsLabel),
      ),
    );
  }

  Widget _buildTallStory(String? companionsLabel) {
    final isVeryTall = format == RynkExportFormat.vertical9x16;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _headerRow(),
        SizedBox(height: isVeryTall ? 20 : 14),
        Center(
          child: RynkHeartPhoto(
            photoPath: activePhotoPath,
            size: isVeryTall ? 290 : 250,
            cropOffsetX: isPrimaryPhoto ? moment.cropOffsetX : 0,
            cropOffsetY: isPrimaryPhoto ? moment.cropOffsetY : 0,
            cropScale: isPrimaryPhoto ? moment.cropScale : 1.0,
            filterId: moment.filterId,
            isLiveMoment: moment.isLiveMoment,
            isPending: moment.isPending,
            accentColor: heartFrameColor,
            strokeWidth: 3.0,
          ),
        ),
        SizedBox(height: isVeryTall ? 18 : 12),
        _locationAndCompanions(companionsLabel),
        const SizedBox(height: 10),
        Expanded(
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.surfaceCard.withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Text(
              moment.story,
              maxLines: isVeryTall ? 6 : 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: RynkColors.textPrimary,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _footerWithAstronaut(78),
      ],
    );
  }

  Widget _buildWideOrSquareStory(String? companionsLabel) {
    final isUltraWide = format.isUltraWide;
    final isSquare = format == RynkExportFormat.square1x1;
    final heartSize = isUltraWide ? 280.0 : (isSquare ? 260.0 : 300.0);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: RynkHeartPhoto(
            photoPath: activePhotoPath,
            size: heartSize,
            cropOffsetX: isPrimaryPhoto ? moment.cropOffsetX : 0,
            cropOffsetY: isPrimaryPhoto ? moment.cropOffsetY : 0,
            cropScale: isPrimaryPhoto ? moment.cropScale : 1.0,
            filterId: moment.filterId,
            isLiveMoment: moment.isLiveMoment,
            isPending: moment.isPending,
            accentColor: heartFrameColor,
            strokeWidth: 3.0,
          ),
        ),
        const SizedBox(width: 22),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _headerRow(),
              const SizedBox(height: 12),
              _locationAndCompanions(companionsLabel),
              const SizedBox(height: 10),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surfaceCard.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Text(
                    moment.story,
                    maxLines: isUltraWide ? 4 : 6,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: isUltraWide ? 13 : 14,
                      height: 1.45,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _footerWithAstronaut(isUltraWide ? 66 : 74),
            ],
          ),
        ),
      ],
    );
  }

  Widget _headerRow() => Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.glow.withValues(alpha: 0.7)),
            ),
            child: Text(
              special?.frameLabel ?? 'RYNK · MOMENTO ✦',
              style: TextStyle(
                color: palette.glow,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
          ),
          const Spacer(),
          Flexible(
            child: Text(
              dateFormatted,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: RynkColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );

  Widget _locationAndCompanions(String? companionsLabel) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.place_rounded, size: 16, color: palette.glow),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  moment.locationName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: RynkColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (companionsLabel != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.people_outline_rounded,
                  size: 15,
                  color: palette.glow,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    companionsLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      );

  Widget _footerWithAstronaut(double astroSize) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          AstronautAvatarWidget(
            mood: astronautMood,
            visorConfig: visorConfig,
            size: astroSize,
            enableFloatAnimation: false,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    MetallicPurpleHeart(
                      size: 15,
                      baseColor: palette.accent,
                      glow: false,
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Rynk',
                      style: TextStyle(
                        color: RynkColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
                Text(
                  '✦ by ShaMynKet · rynk.shaminket.com',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.glow,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}
