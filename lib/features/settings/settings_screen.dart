import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/app_update_service.dart';
import '../../core/services/astronaut_prefs_service.dart';
import '../../core/services/backup_service.dart';
import '../../core/services/biometric_lock_service.dart';
import '../../core/services/calendar_prefs_service.dart';
import '../../core/services/dock_prefs_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/home_widget_service.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/spatial_reveal_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../core/theme/rynk_theme_palette.dart';
import '../../shared/widgets/rynk_heart.dart';
import '../astronaut/visor_editor_sheet.dart';

/// Pantalla de Configuración organizada en un menú compacto de 5 tarjetas desplegables
/// (acordeón colapsado por defecto) con personalización independiente de paletas,
/// desbloqueo anual exclusivo, control granular de ondas y ancho centrado en tablet.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    this.onBackToHome,
  });

  final RynkController controller;
  final VoidCallback? onBackToHome;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 30);
  bool _busyBackup = false;
  bool _busyNtp = false;
  bool _busyUpdateCheck = false;
  String? _pinningWidgetProvider;

  @override
  void initState() {
    super.initState();
    _loadNotificationPrefs();
  }

  Future<void> _loadNotificationPrefs() async {
    final prefs = await NotificationService.getPreferences();
    if (!mounted) return;
    setState(() {
      _notificationsEnabled = prefs.enabled;
      _reminderTime = TimeOfDay(hour: prefs.hour, minute: prefs.minute);
    });
  }

  Future<void> _updateNotifications({
    bool? enabled,
    TimeOfDay? time,
  }) async {
    final newEnabled = enabled ?? _notificationsEnabled;
    final newTime = time ?? _reminderTime;
    setState(() {
      _notificationsEnabled = newEnabled;
      _reminderTime = newTime;
    });
    await NotificationService.savePreferences(
      enabled: newEnabled,
      hour: newTime.hour,
      minute: newTime.minute,
      todayLogged: widget.controller.streak.todayLogged,
      sealedMoments: widget.controller.sealedMoments,
    );
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (picked != null) {
      await _updateNotifications(time: picked);
    }
  }

  Future<void> _openVisorPersonalization() async {
    final mood = AstronautMood.fromStatus(
      streak: widget.controller.streak,
      now: widget.controller.referenceNow,
      isAnniversaryMode: widget.controller.isAnniversaryMode,
    );
    final updated = await showVisorEditorSheet(
      context,
      current: widget.controller.visorConfig,
      mood: mood,
    );
    if (updated != null) {
      widget.controller.updateVisorConfig(updated);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Visor del astronauta actualizado ✦'),
          ),
        );
      }
    }
  }

  Future<void> _exportBackup() async {
    setState(() => _busyBackup = true);
    try {
      await BackupService.exportBackupToShareSheet();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Copia .zip generada. Elige Google Drive en el menú para guardarla ✦',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _importBackup() async {
    setState(() => _busyBackup = true);
    try {
      final restored = await BackupService.importBackupFromZip();
      if (restored) {
        await widget.controller.refresh(runNtpReconcile: true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Copia de seguridad restaurada correctamente ✦'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _verifyPendingNow() async {
    setState(() => _busyNtp = true);
    try {
      final count = await widget.controller.reconcilePendingInBackground();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              count > 0
                  ? 'Se verificaron $count momento(s) pendientes contra time.google.com ✦'
                  : 'No había momentos pendientes por validar (o aún sin conexión).',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyNtp = false);
    }
  }

  Future<void> _toggleBiometricLock(bool enable) async {
    if (enable) {
      final supported = await BiometricLockService.isDeviceSupported();
      if (!supported) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Este dispositivo no tiene huella, rostro ni PIN configurado.',
              ),
            ),
          );
        }
        return;
      }
      final verified = await BiometricLockService.authenticate(
        reason: 'Confirma tu identidad para activar el candado de Rynk',
      );
      if (!verified) return;
    }
    await widget.controller.setBiometricLockEnabled(enable);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enable
                ? 'Candado biométrico / PIN activado ✦'
                : 'Candado biométrico desactivado',
          ),
        ),
      );
    }
  }

  Future<void> _openShaMynKet() async {
    await launchUrl(
      Uri.parse('https://shaminket.com'),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> _openOfficialRynkSite() async {
    final ok = await AppUpdateService.openExternalUrl(
      AppUpdateService.officialWebsiteUrl,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo abrir rynk.shaminket.com en este momento.',
          ),
        ),
      );
    }
  }

  Future<void> _inviteFriend() async {
    await Share.share(
      '¡Mi astronauta me tiene vigilando mi racha diaria en Rynk! 🚀💜 Descarga tu bitácora visual de vida y únete a la órbita en https://rynk.shaminket.com',
      subject: 'Prueba Rynk by ShaMynKet ✦',
    );
  }

  Future<void> _checkUpdatesManually() async {
    if (_busyUpdateCheck) return;
    setState(() => _busyUpdateCheck = true);
    try {
      final result = await AppUpdateService.checkForUpdates();
      if (!mounted) return;
      switch (result.status) {
        case UpdateCheckStatus.unreachable:
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: RynkColors.surfaceElevated,
              content: Text(
                'No se pudo conectar con la estación orbital, intenta más tarde ✦',
                style: TextStyle(color: RynkColors.lavenderSoft),
              ),
            ),
          );
        case UpdateCheckStatus.upToDate:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: RynkColors.surfaceElevated,
              content: Text(
                '¡Estás en la última versión orbital de Rynk (v${AppUpdateService.currentVersion})! ✦',
                style: const TextStyle(color: RynkColors.lavenderSoft),
              ),
            ),
          );
        case UpdateCheckStatus.updateAvailable:
          final info = result.info!;
          widget.controller.registerAvailableUpdate(info);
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
              title: Row(
                children: [
                  const Icon(
                    Icons.system_update_rounded,
                    color: RynkColors.lavenderSoft,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Nueva versión v${info.latestVersion}',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              content: Text(
                info.notes,
                style: const TextStyle(
                  color: RynkColors.textSecondary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text(
                    'Más tarde',
                    style: TextStyle(color: RynkColors.textMuted),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    AppUpdateService.openExternalUrl(info.downloadUrl);
                  },
                  icon: const Icon(Icons.download_rounded, size: 17),
                  label: const Text('Descargar actualización'),
                ),
              ],
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _busyUpdateCheck = false);
    }
  }

  IconData _widgetIconFor(String providerName) => switch (providerName) {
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
        HomeWidgetService.androidQuoteWidgetName =>
          Icons.format_quote_rounded,
        HomeWidgetService.androidMiniUniverseWidgetName =>
          Icons.auto_awesome_rounded,
        HomeWidgetService.androidSealedWidgetName => Icons.lock_clock_rounded,
        _ => Icons.rocket_launch_rounded,
      };

  Future<void> _pinWidgetFromSettings(RynkWidgetCatalogItem item) async {
    if (_pinningWidgetProvider != null) return;
    setState(() => _pinningWidgetProvider = item.providerName);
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
              'Tu launcher no admite fijado directo desde la app, pero puedes añadir «${item.title}» así:\n\n'
              '1. Mantén presionado un espacio vacío en tu pantalla de inicio y toca «Widgets».\n'
              '2. Busca «Rynk» y arrastra «${item.title}» donde prefieras ✦',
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
    } finally {
      if (mounted) setState(() => _pinningWidgetProvider = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dockSettings = widget.controller.dockSettings;
    final branding = widget.controller.branding;
    final unlockedPalettes = widget.controller.themeProvider.unlockedPalettes();
    final annualStatus = widget.controller.currentYearAnnualStatus();
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (widget.onBackToHome != null) ...[
                    IconButton(
                      tooltip: 'Volver al Astronauta',
                      onPressed: widget.onBackToHome,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const SizedBox(width: 4),
                  ],
                  const Text(
                    'Configuración',
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 1. Pantalla Principal y Apariencia (colapsado por defecto)
              _SettingsAccordionCard(
                icon: Icons.palette_outlined,
                title: 'Pantalla Principal y Apariencia',
                subtitle: 'Temas, marcos de corazones, tarjetas, ondas y visor',
                children: [
                  // Tono Exclusivo Anual del año actual
                  _AnnualExclusiveCard(status: annualStatus),
                  const SizedBox(height: 14),

                  // 1A. Tema general de la aplicación
                  const Text(
                    'Tema general de la aplicación',
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Cambia fondos, acentos, ondas flotantes y bordes del Dock en toda la app.',
                    style: TextStyle(
                      color: RynkColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _PaletteSwatchGrid(
                    palettes: unlockedPalettes,
                    selectedId: branding.appThemeId,
                    onSelected: widget.controller.setAppTheme,
                  ),
                  const SizedBox(height: 14),
                  const Divider(color: RynkColors.borderSubtle),
                  const SizedBox(height: 6),

                  // 1B. Color de los marcos de corazones
                  const Text(
                    'Color de los marcos de corazones',
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Aplica a los bordes metálicos en Galería, cámara y vista de detalle.',
                    style: TextStyle(
                      color: RynkColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _PaletteSwatchGrid(
                    palettes: unlockedPalettes,
                    selectedId: branding.heartFrameId,
                    onSelected: widget.controller.setHeartFrameTheme,
                  ),
                  const SizedBox(height: 14),
                  const Divider(color: RynkColors.borderSubtle),
                  const SizedBox(height: 6),

                  // 1C. Estilo de tarjetas compartibles
                  const Text(
                    'Estilo de tarjetas compartibles',
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Para RynkWeek, RynkMonth, Rynkear e historias individuales compartidas.',
                    style: TextStyle(
                      color: RynkColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _PaletteSwatchGrid(
                    palettes: unlockedPalettes,
                    selectedId: branding.cardStyleId,
                    allowFollowAppTheme: true,
                    onSelected: widget.controller.setCardStyleTheme,
                    onSelectFollowAppTheme: () =>
                        widget.controller.setCardStyleTheme(null),
                  ),
                  const SizedBox(height: 14),
                  const Divider(color: RynkColors.borderSubtle),

                  // Contador de fotos en Galería
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: widget.controller.showGalleryPhotoCount,
                    activeThumbColor: scheme.primary,
                    title: const Text(
                      'Mostrar contador de fotos en Galería',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Muestra el total de fotos guardadas (${widget.controller.totalPhotosCount}) de forma discreta junto a la onda de Galería en Inicio.',
                      style: const TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    onChanged: widget.controller.setShowGalleryPhotoCount,
                  ),
                  const Divider(color: RynkColors.borderSubtle),
                  const SizedBox(height: 6),

                  // Indicadores de deslizamiento (Ondas)
                  const Text(
                    'Indicadores de deslizamiento (Ondas)',
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Ondas sutiles en los bordes de Inicio para indicar cada dirección de deslizamiento.',
                    style: TextStyle(
                      color: RynkColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: widget.controller.waveSettings.showAll,
                    activeThumbColor: scheme.primary,
                    title: const Text(
                      'Mostrar todas las ondas',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onChanged: (v) {
                      widget.controller.updateWaveSettings(
                        widget.controller.waveSettings.copyWith(showAll: v),
                      );
                    },
                  ),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity:
                        widget.controller.waveSettings.showAll ? 1.0 : 0.42,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Column(
                        children: [
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: widget.controller.waveSettings.showCamera,
                            activeThumbColor: scheme.primary,
                            title: const Text(
                              'Onda de Cámara',
                              style: TextStyle(fontSize: 13),
                            ),
                            onChanged: widget.controller.waveSettings.showAll
                                ? (v) => widget.controller.updateWaveSettings(
                                      widget.controller.waveSettings
                                          .copyWith(showCamera: v),
                                    )
                                : null,
                          ),
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: widget.controller.waveSettings.showGallery,
                            activeThumbColor: scheme.primary,
                            title: const Text(
                              'Onda de Galería',
                              style: TextStyle(fontSize: 13),
                            ),
                            onChanged: widget.controller.waveSettings.showAll
                                ? (v) => widget.controller.updateWaveSettings(
                                      widget.controller.waveSettings
                                          .copyWith(showGallery: v),
                                    )
                                : null,
                          ),
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: widget.controller.waveSettings.showCalendar,
                            activeThumbColor: scheme.primary,
                            title: const Text(
                              'Onda de Calendario',
                              style: TextStyle(fontSize: 13),
                            ),
                            onChanged: widget.controller.waveSettings.showAll
                                ? (v) => widget.controller.updateWaveSettings(
                                      widget.controller.waveSettings
                                          .copyWith(showCalendar: v),
                                    )
                                : null,
                          ),
                          SwitchListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: widget.controller.waveSettings.showSummaries,
                            activeThumbColor: scheme.primary,
                            title: const Text(
                              'Onda de Rynkear / Resúmenes',
                              style: TextStyle(fontSize: 13),
                            ),
                            onChanged: widget.controller.waveSettings.showAll
                                ? (v) => widget.controller.updateWaveSettings(
                                      widget.controller.waveSettings
                                          .copyWith(showSummaries: v),
                                    )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(color: RynkColors.borderSubtle),
                  const SizedBox(height: 6),

                  // Color de corazones del calendario (preserva días festivos parpadeantes)
                  const Text(
                    'Color de corazones del calendario',
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Las 12 fechas especiales conservan siempre su corazón morado parpadeante (✦).',
                    style: TextStyle(
                      color: RynkColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: CalendarHeartColor.values.map((option) {
                      final selected =
                          widget.controller.calendarHeartColor == option;
                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () =>
                            widget.controller.updateCalendarHeartColor(option),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? option.color.withValues(alpha: 0.24)
                                : RynkColors.obsidian,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected
                                  ? option.color
                                  : RynkColors.borderSubtle,
                              width: selected ? 1.8 : 1.0,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: option.color,
                                  shape: BoxShape.circle,
                                ),
                                child: selected
                                    ? const Icon(
                                        Icons.check_rounded,
                                        size: 11,
                                        color: RynkColors.pitchBlack,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                option.label,
                                style: TextStyle(
                                  color: selected
                                      ? RynkColors.textPrimary
                                      : RynkColors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: RynkColors.borderSubtle),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.face_retouching_natural_rounded,
                      color: scheme.secondary,
                    ),
                    title: const Text(
                      'Personalizar visor del astronauta',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Coloca tu foto recortada o un emoji dentro del casco.',
                      style: TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    trailing: OutlinedButton(
                      onPressed: _openVisorPersonalization,
                      child: const Text('Editar'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Galería desplegable de Widgets de pantalla de inicio (los 10 widgets oficiales)
              _SettingsAccordionCard(
                icon: Icons.widgets_outlined,
                title: 'Widgets de pantalla de inicio',
                subtitle:
                    'Galería de los ${HomeWidgetService.catalog.length} widgets adaptables de Rynk',
                children: [
                  const Text(
                    'Toca «Agregar» para fijar cualquier widget con 1 toque en tu pantalla de inicio.',
                    style: TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 12,
                      height: 1.38,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...HomeWidgetService.catalog.map((item) {
                    final busy = _pinningWidgetProvider == item.providerName;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 9),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: RynkColors.obsidian,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.36),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              _widgetIconFor(item.providerName),
                              color: scheme.secondary,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: const TextStyle(
                                    color: RynkColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.subtitle,
                                  style: const TextStyle(
                                    color: RynkColors.textMuted,
                                    fontSize: 11,
                                    height: 1.3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _pinningWidgetProvider != null
                                ? null
                                : () => _pinWidgetFromSettings(item),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              minimumSize: const Size(0, 32),
                              textStyle: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            child: busy
                                ? const SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Agregar'),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
              const SizedBox(height: 12),

              // Revelado Espacial Sorpresa (tiempo configurable de 1 a 365 días)
              _SettingsAccordionCard(
                icon: Icons.auto_awesome_rounded,
                title: 'Revelado Espacial Sorpresa',
                subtitle:
                    'Tiempo de espera: ${SpatialRevealService.formatDurationLabel(widget.controller.spatialRevealDays)}',
                children: [
                  const Text(
                    'De forma automática e impredecible, algunas fotos entran en Revelado Espacial y quedan cubiertas por niebla cósmica hasta cumplir el tiempo elegido.',
                    style: TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [1, 3, 7, 14, 30, 90, 365].map((days) {
                      final selected =
                          widget.controller.spatialRevealDays == days;
                      final label = days == 1
                          ? '24 h'
                          : days == 365
                              ? '1 año'
                              : '${days}d';
                      return ChoiceChip(
                        label: Text(label),
                        selected: selected,
                        selectedColor: scheme.primary.withValues(alpha: 0.35),
                        side: BorderSide(
                          color: selected
                              ? scheme.secondary
                              : RynkColors.borderSubtle,
                        ),
                        onSelected: (_) {
                          FeedbackService.playCalendarHeartTap();
                          widget.controller.setSpatialRevealDays(days);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Text(
                        'Ajuste fino:',
                        style: TextStyle(
                          color: RynkColors.textMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        SpatialRevealService.formatDurationLabel(
                          widget.controller.spatialRevealDays,
                        ),
                        style: TextStyle(
                          color: scheme.secondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    min: SpatialRevealService.minDurationDays.toDouble(),
                    max: SpatialRevealService.maxDurationDays.toDouble(),
                    divisions: 364,
                    value: widget.controller.spatialRevealDays.toDouble(),
                    activeColor: scheme.primary,
                    inactiveColor: RynkColors.borderSubtle,
                    onChanged: (v) =>
                        widget.controller.setSpatialRevealDays(v.round()),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 2. Navegación y Dock (colapsado por defecto)
              _SettingsAccordionCard(
                icon: Icons.dock_rounded,
                title: 'Navegación y Dock',
                subtitle: 'Modo del Dock flotante y controles de tablet',
                children: [
                  RadioGroup<DockDisplayMode>(
                    groupValue: dockSettings.mode,
                    onChanged: (mode) {
                      if (mode == null) return;
                      widget.controller.updateDockSettings(
                        dockSettings.copyWith(mode: mode),
                      );
                    },
                    child: Column(
                      children: DockDisplayMode.values
                          .map(
                            (mode) => RadioListTile<DockDisplayMode>(
                              contentPadding: EdgeInsets.zero,
                              activeColor: scheme.primary,
                              value: mode,
                              title: Text(
                                mode.title,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                mode.subtitle,
                                style: const TextStyle(
                                  color: RynkColors.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  const Divider(color: RynkColors.borderSubtle),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: dockSettings.hideToggleButton,
                    activeThumbColor: scheme.primary,
                    title: const Text(
                      'Ocultar botón de expandir/reducir',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Oculta el botón inferior del Dock en tablet para una apariencia limpia.',
                      style: TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    onChanged: (v) {
                      widget.controller.updateDockSettings(
                        dockSettings.copyWith(hideToggleButton: v),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 3. Notificaciones (colapsado por defecto)
              _SettingsAccordionCard(
                icon: Icons.notifications_outlined,
                title: 'Notificaciones',
                subtitle: 'Recordatorios diarios y horario',
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _notificationsEnabled,
                    activeThumbColor: scheme.primary,
                    title: const Text(
                      'Recordatorios diarios activos',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Avisos rotativos si aún no registras tu día y alertas en fechas especiales.',
                      style: TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    onChanged: (v) => _updateNotifications(enabled: v),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.alarm_rounded,
                      color: scheme.secondary,
                    ),
                    title: const Text('Hora del recordatorio diario'),
                    subtitle: Text(_reminderTime.format(context)),
                    trailing: OutlinedButton(
                      onPressed:
                          _notificationsEnabled ? _pickReminderTime : null,
                      child: const Text('Cambiar'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 4. Sonido y Vibración (colapsado por defecto)
              _SettingsAccordionCard(
                icon: Icons.vibration_rounded,
                title: 'Sonido y Vibración',
                subtitle: 'Vibración háptica y sonidos espaciales sutiles',
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: widget.controller.feedbackSettings.hapticsEnabled,
                    activeThumbColor: scheme.primary,
                    title: const Text(
                      'Vibración háptica',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Micro-vibraciones al disparar la cámara, encender corazones y desbloquear logros.',
                      style: TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    onChanged: (v) {
                      widget.controller.updateFeedbackSettings(
                        widget.controller.feedbackSettings
                            .copyWith(hapticsEnabled: v),
                      );
                    },
                  ),
                  const Divider(color: RynkColors.borderSubtle),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value:
                        widget.controller.feedbackSettings.spaceSoundsEnabled,
                    activeThumbColor: scheme.primary,
                    title: const Text(
                      'Sonidos espaciales',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Efectos de sonido sutiles en momentos clave de tu bitácora.',
                      style: TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    onChanged: (v) {
                      widget.controller.updateFeedbackSettings(
                        widget.controller.feedbackSettings
                            .copyWith(spaceSoundsEnabled: v),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 5. Seguridad y Privacidad (colapsado por defecto)
              _SettingsAccordionCard(
                icon: Icons.fingerprint_rounded,
                title: 'Seguridad y Privacidad',
                subtitle: 'Candado biométrico con huella, rostro o PIN',
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: widget.controller.biometricLockEnabled,
                    activeThumbColor: scheme.primary,
                    title: const Text(
                      'Bloquear Rynk con Huella / PIN',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'Solicita huella, rostro o PIN del dispositivo al abrir la app o volver del segundo plano.',
                      style: TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                    onChanged: _toggleBiometricLock,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 6. Respaldo y Datos (colapsado por defecto)
              _SettingsAccordionCard(
                icon: Icons.cloud_sync_outlined,
                title: 'Respaldo y Datos',
                subtitle: 'Copia .zip para Google Drive y validación NTP',
                children: [
                  const Text(
                    'Empaqueta tu base de datos local y tus fotos comprimidas en un .zip para guardar o restaurar desde Google Drive.',
                    style: TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: _busyBackup ? null : _exportBackup,
                        icon: const Icon(Icons.cloud_upload_outlined),
                        label: const Text('Exportar copia de seguridad'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busyBackup ? null : _importBackup,
                        icon: const Icon(Icons.cloud_download_outlined),
                        label: const Text('Importar copia de seguridad'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(color: RynkColors.borderSubtle),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    onPressed: _busyNtp ? null : _verifyPendingNow,
                    icon: _busyNtp
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.verified_user_outlined),
                    label: Text(
                      'Validar momentos pendientes NTP (${widget.controller.streak.totalPendingMoments})',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 7. Acerca de Rynk (colapsado por defecto)
              _SettingsAccordionCard(
                icon: Icons.info_outline_rounded,
                title: 'Acerca de Rynk',
                subtitle: 'Versión ${AppUpdateService.currentVersion} · rynk.shaminket.com',
                children: [
                  Row(
                    children: [
                      MetallicPurpleHeart(
                        size: 22,
                        baseColor: scheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Rynk · Versión ${AppUpdateService.currentVersion}',
                              style: const TextStyle(
                                color: RynkColors.textPrimary,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text(
                              'Diario visual local diseñado y creado por ShaMynKet.',
                              style: TextStyle(
                                color: RynkColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.language_rounded,
                      color: scheme.secondary,
                    ),
                    title: const Text(
                      'Página oficial y descargas',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: const Text(
                      'rynk.shaminket.com',
                      style: TextStyle(
                        color: RynkColors.lavenderGlow,
                        fontSize: 12,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: RynkColors.textSecondary,
                    ),
                    onTap: _openOfficialRynkSite,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: _inviteFriend,
                        icon: const Icon(Icons.share_rounded, size: 17),
                        label: const Text('Invitar a un amigo'),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            _busyUpdateCheck ? null : _checkUpdatesManually,
                        icon: _busyUpdateCheck
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.system_update_rounded,
                                size: 17,
                              ),
                        label: const Text('Buscar actualizaciones'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _openShaMynKet,
                        icon: const Icon(Icons.rocket_launch_rounded, size: 17),
                        label: const Text('Visitar shaminket.com'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta del tono exclusivo anual con candado y progreso exacto hacia los 100 días o Regalo Navideño.
class _AnnualExclusiveCard extends StatelessWidget {
  const _AnnualExclusiveCard({required this.status});

  final AnnualPaletteUnlockStatus status;

  @override
  Widget build(BuildContext context) {
    final palette = status.palette;
    final progress =
        (status.bestStreakInYear / AnnualPaletteUnlockStatus.requiredDays)
            .clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: palette.cardGradient,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.glow.withValues(alpha: status.unlocked ? 0.72 : 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: palette.previewMetallicGradient,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.5),
                width: 1.4,
              ),
            ),
            child: Icon(
              status.unlocked
                  ? Icons.auto_awesome_rounded
                  : Icons.lock_outline_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'TONO EXCLUSIVO ANUAL · ${palette.name.toUpperCase()}',
                  style: TextStyle(
                    color: palette.glow,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  status.progressMessage,
                  style: const TextStyle(
                    color: RynkColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                if (!status.unlocked) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: Colors.black.withValues(alpha: 0.35),
                      valueColor: AlwaysStoppedAnimation<Color>(palette.glow),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Selector visual con miniaturas metálicas de las paletas desbloqueadas.
class _PaletteSwatchGrid extends StatelessWidget {
  const _PaletteSwatchGrid({
    required this.palettes,
    required this.selectedId,
    required this.onSelected,
    this.allowFollowAppTheme = false,
    this.onSelectFollowAppTheme,
  });

  final List<RynkThemePalette> palettes;
  final String? selectedId;
  final ValueChanged<String> onSelected;
  final bool allowFollowAppTheme;
  final VoidCallback? onSelectFollowAppTheme;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (allowFollowAppTheme && onSelectFollowAppTheme != null)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onSelectFollowAppTheme,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: selectedId == null
                    ? scheme.primary.withValues(alpha: 0.24)
                    : RynkColors.obsidian,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selectedId == null
                      ? scheme.secondary
                      : RynkColors.borderSubtle,
                  width: selectedId == null ? 1.8 : 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.sync_rounded,
                    size: 15,
                    color: selectedId == null
                        ? scheme.secondary
                        : RynkColors.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Usar el mismo tema general',
                    style: TextStyle(
                      color: selectedId == null
                          ? RynkColors.textPrimary
                          : RynkColors.textSecondary,
                      fontSize: 12,
                      fontWeight: selectedId == null
                          ? FontWeight.w800
                          : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ...palettes.map((palette) {
          final selected = selectedId == palette.id;
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onSelected(palette.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: selected
                    ? palette.accent.withValues(alpha: 0.24)
                    : RynkColors.obsidian,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? palette.glow : RynkColors.borderSubtle,
                  width: selected ? 1.8 : 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      gradient: palette.previewMetallicGradient,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.45),
                        width: 0.9,
                      ),
                    ),
                    child: selected
                        ? const Icon(
                            Icons.check_rounded,
                            size: 11,
                            color: Colors.white,
                          )
                        : null,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    palette.name,
                    style: TextStyle(
                      color: selected
                          ? RynkColors.textPrimary
                          : RynkColors.textSecondary,
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

/// Tarjeta desplegable estilizada (acordeón) en morado/negro, colapsada por defecto.
class _SettingsAccordionCard extends StatelessWidget {
  const _SettingsAccordionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: RynkColors.surfaceCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: RynkColors.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          tilePadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          iconColor: scheme.secondary,
          collapsedIconColor: RynkColors.textMuted,
          shape: const Border(),
          collapsedShape: const Border(),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: scheme.primary.withValues(alpha: 0.48),
              ),
            ),
            child: Icon(icon, color: scheme.secondary, size: 20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: RynkColors.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: const TextStyle(
              color: RynkColors.textMuted,
              fontSize: 12,
            ),
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: children,
        ),
      ),
    );
  }
}
