import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/calendar/special_dates.dart';
import '../../core/filters/rynk_filters.dart';
import '../../core/services/astronaut_prefs_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../core/theme/rynk_theme_palette.dart';
import '../../data/models/moment_model.dart';
import '../../shared/widgets/ambient_audio_widgets.dart';
import '../../shared/widgets/constellation_backdrop.dart';
import '../../shared/widgets/export_format_sheet.dart';
import '../../shared/widgets/rynk_heart.dart';

/// Visor de momento con interacción encadenada de doble toque:
/// - Al abrirse: foto en corazón grande (arriba en vertical, izquierda en horizontal) + historia completa.
/// - Segundo doble toque sobre la foto: revela la fotografía completa original sin recorte.
/// - Botón "Compartir historia como imagen": abre el selector multi-formato (6 proporciones exactas)
///   con el estilo de tarjeta elegido en Configuración y el astronauta personalizado del usuario.
/// Mantiene la regla de inmutabilidad (sin botón eliminar).
class MomentViewerScreen extends StatefulWidget {
  const MomentViewerScreen({
    super.key,
    required this.moment,
    this.controller,
  });

  final Moment moment;
  final RynkController? controller;

  @override
  State<MomentViewerScreen> createState() => _MomentViewerScreenState();
}

class _MomentViewerScreenState extends State<MomentViewerScreen> {
  bool _showFullOriginal = false;
  int _selectedPhotoIndex = 0;
  int _shareRotationIndex = 0;

  void _toggleFullOriginal() {
    setState(() {
      _showFullOriginal = !_showFullOriginal;
    });
  }

  AstronautMood _currentShareMood() {
    final seed = widget.moment.id.hashCode.abs() + _shareRotationIndex;
    return AstronautMood.values[seed % AstronautMood.values.length];
  }

  Future<void> _openStoryExportSheet({
    required SpecialDateEvent? special,
    required String dateFormatted,
  }) async {
    final m = widget.moment;
    final activePhotoPath = m.allPhotoPaths[
        _selectedPhotoIndex.clamp(0, m.allPhotoPaths.length - 1)];
    final isPrimary = _selectedPhotoIndex == 0;
    final cardPalette =
        widget.controller?.cardStylePalette ?? RynkThemePalette.moradoRynk;
    final heartFrameColor = special?.accentColor ??
        widget.controller?.heartFramePalette.accent ??
        RynkColors.purpleBright;
    final visorConfig =
        widget.controller?.visorConfig ?? const AstronautVisorConfig();
    final mood = _currentShareMood();

    final shared = await showMultiFormatExportSheet(
      context: context,
      sheetTitle: 'Compartir historia',
      filePrefix: 'rynk_historia_${m.dateKey}',
      shareText: 'Mi momento en Rynk (by ShaMynKet) ✦',
      cardBuilder: (format) => AdaptiveStoryExportCard(
        format: format,
        palette: cardPalette,
        heartFrameColor: heartFrameColor,
        moment: m,
        activePhotoPath: activePhotoPath,
        isPrimaryPhoto: isPrimary,
        special: special,
        dateFormatted: dateFormatted,
        visorConfig: visorConfig,
        astronautMood: mood,
      ),
    );

    if (shared && mounted) {
      setState(() => _shareRotationIndex++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.moment;
    final special = m.specialDateId != null
        ? SpecialDatesCalendar.forDate(m.createdAt)
        : null;
    final accent = special?.accentColor ??
        widget.controller?.heartFramePalette.accent ??
        RynkColors.purpleBright;
    final dateFormatted =
        DateFormat("d 'de' MMMM yyyy · HH:mm", 'es_MX').format(m.createdAt);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          _showFullOriginal ? 'Foto original completa' : 'Momento guardado',
          style: const TextStyle(fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Compartir historia como imagen',
            onPressed: () => _openStoryExportSheet(
              special: special,
              dateFormatted: dateFormatted,
            ),
            icon: const Icon(Icons.ios_share_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              backgroundColor: RynkColors.surfaceElevated,
              side: BorderSide(color: accent.withValues(alpha: 0.6)),
              label: Text(
                _showFullOriginal ? 'Original 100%' : 'Corazón ✦',
                style: const TextStyle(
                  color: RynkColors.lavenderSoft,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
      body: ConstellationBackdrop(
        specialEvent: special,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isLandscape =
                  constraints.maxWidth > constraints.maxHeight &&
                      constraints.maxWidth >= 680;
              final photoSection = _buildPhotoArea(
                context,
                accent: accent,
                special: special,
                dateFormatted: dateFormatted,
                maxWidth: isLandscape
                    ? constraints.maxWidth * 0.48
                    : constraints.maxWidth,
                isPortrait: !isLandscape,
              );
              final detailsSection = _buildDetailsPanel(
                accent: accent,
                special: special,
                dateFormatted: dateFormatted,
              );

              if (isLandscape) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: photoSection,
                        ),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: detailsSection,
                      ),
                    ),
                  ],
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        photoSection,
                        const SizedBox(height: 18),
                        detailsSection,
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoArea(
    BuildContext context, {
    required Color accent,
    required SpecialDateEvent? special,
    required String dateFormatted,
    required double maxWidth,
    required bool isPortrait,
  }) {
    final m = widget.moment;
    final photos = m.allPhotoPaths;
    final activePath = photos[_selectedPhotoIndex.clamp(0, photos.length - 1)];
    final heartSize = isPortrait
        ? (maxWidth - 20).clamp(270.0, 440.0)
        : (maxWidth - 28).clamp(240.0, 400.0);
    final filter = RynkFilters.byId(m.filterId);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onDoubleTap: _toggleFullOriginal,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 340),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _showFullOriginal
                ? Container(
                    key: ValueKey('full_original_$_selectedPhotoIndex'),
                    constraints: BoxConstraints(
                      maxHeight: 460,
                      maxWidth: maxWidth,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: accent, width: 1.5),
                      color: RynkColors.obsidian,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InteractiveViewer(
                      minScale: 1.0,
                      maxScale: 4.0,
                      child: ColorFiltered(
                        colorFilter: filter.colorFilter,
                        child: File(activePath).existsSync()
                            ? Image.file(
                                File(activePath),
                                fit: BoxFit.contain,
                              )
                            : const SizedBox(
                                height: 280,
                                child: Center(
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    size: 48,
                                    color: RynkColors.textMuted,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  )
                : Column(
                    key: ValueKey('heart_framed_$_selectedPhotoIndex'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RynkHeartPhoto(
                        photoPath: activePath,
                        size: heartSize,
                        cropOffsetX:
                            _selectedPhotoIndex == 0 ? m.cropOffsetX : 0,
                        cropOffsetY:
                            _selectedPhotoIndex == 0 ? m.cropOffsetY : 0,
                        cropScale:
                            _selectedPhotoIndex == 0 ? m.cropScale : 1.0,
                        filterId: m.filterId,
                        isLiveMoment: m.isLiveMoment,
                        isPending: m.isPending,
                        accentColor: accent,
                        strokeWidth: m.isLiveMoment ? 3.2 : 2.6,
                      ),
                      if (m.isLiveMoment || special != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: RynkColors.surfaceCard.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (m.isLiveMoment) ...[
                                    const Icon(
                                      Icons.verified_rounded,
                                      size: 16,
                                      color: RynkColors.lavenderSoft,
                                    ),
                                    const SizedBox(width: 6),
                                    const Text(
                                      'MOMENTO EN VIVO',
                                      style: TextStyle(
                                        color: RynkColors.lavenderSoft,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.1,
                                      ),
                                    ),
                                  ],
                                  if (m.isLiveMoment && special != null)
                                    const Text(
                                      '  ·  ',
                                      style: TextStyle(
                                        color: RynkColors.textMuted,
                                      ),
                                    ),
                                  if (special != null)
                                    Text(
                                      special.frameLabel,
                                      style: TextStyle(
                                        color: accent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                ],
                              ),
                              if (m.isLiveMoment) ...[
                                const SizedBox(height: 3),
                                Text(
                                  '$dateFormatted · ${m.locationName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: RynkColors.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        if (photos.length > 1) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 62,
            child: ListView.separated(
              shrinkWrap: true,
              scrollDirection: Axis.horizontal,
              itemCount: photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final selected = i == _selectedPhotoIndex;
                return GestureDetector(
                  onTap: () => setState(() => _selectedPhotoIndex = i),
                  child: Container(
                    width: 58,
                    height: 62,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? accent : RynkColors.borderSubtle,
                        width: selected ? 2.2 : 1.0,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: File(photos[i]).existsSync()
                        ? Image.file(File(photos[i]), fit: BoxFit.cover)
                        : const Icon(Icons.broken_image_outlined),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 10),
        Text(
          _showFullOriginal
              ? 'Doble toque para volver al marco de corazón ✦ (puedes hacer zoom)'
              : 'Haz doble toque sobre el corazón para ver la foto completa original ✦',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: RynkColors.lavenderGlow,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailsPanel({
    required Color accent,
    required SpecialDateEvent? special,
    required String dateFormatted,
  }) {
    final m = widget.moment;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: RynkColors.surfaceCard.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: RynkColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 16,
                color: RynkColors.lavenderGlow,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  dateFormatted,
                  style: const TextStyle(
                    color: RynkColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (m.isPending)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: RynkColors.warningMuted.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Pendiente NTP',
                    style: TextStyle(
                      color: RynkColors.warningMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.place_rounded,
                size: 17,
                color: RynkColors.lavenderGlow,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  m.locationName,
                  style: const TextStyle(
                    color: RynkColors.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (m.isSolo && m.companions.isEmpty) ...[
            const SizedBox(height: 12),
            Chip(
              avatar: const Icon(
                Icons.person_rounded,
                size: 16,
                color: RynkColors.lavenderSoft,
              ),
              backgroundColor: RynkColors.surfaceElevated,
              side: BorderSide(color: accent.withValues(alpha: 0.45)),
              label: const Text(
                'Plan en solitario',
                style: TextStyle(
                  color: RynkColors.textPrimary,
                  fontSize: 12,
                ),
              ),
            ),
          ] else if (m.companions.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: m.companions
                  .map(
                    (c) => Chip(
                      avatar: const Icon(
                        Icons.person_rounded,
                        size: 16,
                        color: RynkColors.lavenderSoft,
                      ),
                      backgroundColor: RynkColors.surfaceElevated,
                      side: BorderSide(color: accent.withValues(alpha: 0.45)),
                      label: Text(
                        c.name,
                        style: const TextStyle(
                          color: RynkColors.textPrimary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'HISTORIA DEL MOMENTO',
            style: TextStyle(
              color: RynkColors.textMuted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            m.story,
            style: const TextStyle(
              color: RynkColors.textPrimary,
              fontSize: 15,
              height: 1.55,
            ),
          ),
          if (m.hasAudio) ...[
            const SizedBox(height: 16),
            AmbientAudioPlayerCard(
              audioPath: m.audioPath!,
              accentColor: accent,
            ),
          ],
          const SizedBox(height: 18),

          // Botón para compartir historia abriendo el selector multi-formato (6 proporciones)
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => _openStoryExportSheet(
                special: special,
                dateFormatted: dateFormatted,
              ),
              icon: const Icon(Icons.share_rounded),
              label: const Text('Compartir historia (elegir formato)'),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: RynkColors.obsidian,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: RynkColors.borderSubtle),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: RynkColors.textMuted,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Memoria sellada en tu bitácora local. Las aventuras guardadas en Rynk no se borran.',
                    style: TextStyle(
                      color: RynkColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
