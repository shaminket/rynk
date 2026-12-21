import 'package:shared_preferences/shared_preferences.dart';

/// 5 modos configurables para el Dock flotante estilo macOS / iOS.
enum DockDisplayMode {
  hidden(
    'hidden',
    'Ocultar Dock (Solo botones flotantes)',
    'Predeterminado · deja protagonismo total al astronauta y los botones flotantes.',
  ),
  alwaysExpanded(
    'always_expanded',
    'Siempre extendido',
    'Muestra el Dock flotante con íconos y etiquetas en cualquier orientación.',
  ),
  alwaysCompact(
    'always_compact',
    'Nunca extendido (siempre compacto)',
    'Muestra el Dock flotante solo con íconos discretos.',
  ),
  expandedLandscapeOnly(
    'expanded_landscape_only',
    'Extendido solo en versión horizontal',
    'Muestra etiquetas en horizontal y compacto en vertical.',
  ),
  expandedPortraitOnly(
    'expanded_portrait_only',
    'Extendido solo en versión vertical',
    'Muestra etiquetas en vertical y compacto en horizontal.',
  );

  const DockDisplayMode(this.id, this.title, this.subtitle);

  final String id;
  final String title;
  final String subtitle;

  static DockDisplayMode fromId(String? id) {
    return DockDisplayMode.values.firstWhere(
      (m) => m.id == id,
      orElse: () => DockDisplayMode.hidden,
    );
  }
}

class DockSettings {
  const DockSettings({
    this.mode = DockDisplayMode.hidden,
    this.hideToggleButton = false,
  });

  final DockDisplayMode mode;
  final bool hideToggleButton;

  DockSettings copyWith({
    DockDisplayMode? mode,
    bool? hideToggleButton,
  }) {
    return DockSettings(
      mode: mode ?? this.mode,
      hideToggleButton: hideToggleButton ?? this.hideToggleButton,
    );
  }
}

class DockPrefsService {
  DockPrefsService._();

  static const _kMode = 'rynk_dock_mode';
  static const _kHideToggle = 'rynk_dock_hide_toggle';

  static Future<DockSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return DockSettings(
      mode: DockDisplayMode.fromId(prefs.getString(_kMode)),
      hideToggleButton: prefs.getBool(_kHideToggle) ?? false,
    );
  }

  static Future<void> save(DockSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kMode, settings.mode.id);
    await prefs.setBool(_kHideToggle, settings.hideToggleButton);
  }
}
