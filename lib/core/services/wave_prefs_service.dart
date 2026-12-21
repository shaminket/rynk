import 'package:shared_preferences/shared_preferences.dart';

/// Configuración persistida de las ondas flotantes de dirección en Inicio.
class WaveIndicatorsSettings {
  const WaveIndicatorsSettings({
    this.showAll = true,
    this.showCamera = true,
    this.showGallery = true,
    this.showCalendar = true,
    this.showSummaries = true,
  });

  final bool showAll;
  final bool showCamera;
  final bool showGallery;
  final bool showCalendar;
  final bool showSummaries;

  bool get cameraVisible => showAll && showCamera;
  bool get galleryVisible => showAll && showGallery;
  bool get calendarVisible => showAll && showCalendar;
  bool get summariesVisible => showAll && showSummaries;

  WaveIndicatorsSettings copyWith({
    bool? showAll,
    bool? showCamera,
    bool? showGallery,
    bool? showCalendar,
    bool? showSummaries,
  }) {
    return WaveIndicatorsSettings(
      showAll: showAll ?? this.showAll,
      showCamera: showCamera ?? this.showCamera,
      showGallery: showGallery ?? this.showGallery,
      showCalendar: showCalendar ?? this.showCalendar,
      showSummaries: showSummaries ?? this.showSummaries,
    );
  }
}

class WavePrefsService {
  WavePrefsService._();

  static const _kAll = 'rynk_waves_all';
  static const _kCamera = 'rynk_waves_camera';
  static const _kGallery = 'rynk_waves_gallery';
  static const _kCalendar = 'rynk_waves_calendar';
  static const _kSummaries = 'rynk_waves_summaries';

  static Future<WaveIndicatorsSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return WaveIndicatorsSettings(
      showAll: prefs.getBool(_kAll) ?? true,
      showCamera: prefs.getBool(_kCamera) ?? true,
      showGallery: prefs.getBool(_kGallery) ?? true,
      showCalendar: prefs.getBool(_kCalendar) ?? true,
      showSummaries: prefs.getBool(_kSummaries) ?? true,
    );
  }

  static Future<void> save(WaveIndicatorsSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAll, settings.showAll);
    await prefs.setBool(_kCamera, settings.showCamera);
    await prefs.setBool(_kGallery, settings.showGallery);
    await prefs.setBool(_kCalendar, settings.showCalendar);
    await prefs.setBool(_kSummaries, settings.showSummaries);
  }
}
