import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FeedbackSettings {
  const FeedbackSettings({
    this.hapticsEnabled = true,
    this.spaceSoundsEnabled = true,
  });

  final bool hapticsEnabled;
  final bool spaceSoundsEnabled;

  FeedbackSettings copyWith({
    bool? hapticsEnabled,
    bool? spaceSoundsEnabled,
  }) {
    return FeedbackSettings(
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      spaceSoundsEnabled: spaceSoundsEnabled ?? this.spaceSoundsEnabled,
    );
  }
}

/// Motor ligero de micro-vibraciones hápticas y sonidos espaciales sutiles.
/// Ambos vienen activados por defecto (`true`) y pueden desactivarse de forma
/// independiente desde Configuración.
class FeedbackService {
  FeedbackService._();

  static const String _hapticsKey = 'rynk_feedback_haptics_enabled';
  static const String _soundsKey = 'rynk_feedback_space_sounds_enabled';

  static FeedbackSettings _cached = const FeedbackSettings();
  static FeedbackSettings get current => _cached;

  static Future<FeedbackSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    _cached = FeedbackSettings(
      hapticsEnabled: prefs.getBool(_hapticsKey) ?? true,
      spaceSoundsEnabled: prefs.getBool(_soundsKey) ?? true,
    );
    return _cached;
  }

  static Future<void> save(FeedbackSettings settings) async {
    _cached = settings;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hapticsKey, settings.hapticsEnabled);
    await prefs.setBool(_soundsKey, settings.spaceSoundsEnabled);
  }

  /// Al disparar la cámara interna.
  static Future<void> playCameraShutter() async {
    if (_cached.hapticsEnabled) {
      await HapticFeedback.mediumImpact();
    }
    if (_cached.spaceSoundsEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
  }

  /// Al cambiar de filtro o tocar un corazón del calendario.
  static Future<void> playCalendarHeartTap() async {
    if (_cached.hapticsEnabled) {
      await HapticFeedback.selectionClick();
    }
    if (_cached.spaceSoundsEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
  }

  /// Al aparecer un nuevo planeta-corazón en la Pantalla Principal.
  static Future<void> playNewHeartPlanet() async {
    if (_cached.hapticsEnabled) {
      await HapticFeedback.lightImpact();
      await Future<void>.delayed(const Duration(milliseconds: 90));
      await HapticFeedback.mediumImpact();
    }
    if (_cached.spaceSoundsEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
  }

  /// Al desbloquear un logro secreto o completar la misión semanal.
  static Future<void> playAchievementUnlocked() async {
    if (_cached.hapticsEnabled) {
      await HapticFeedback.mediumImpact();
      await Future<void>.delayed(const Duration(milliseconds: 110));
      await HapticFeedback.heavyImpact();
    }
    if (_cached.spaceSoundsEnabled) {
      await SystemSound.play(SystemSoundType.alert);
    }
  }
}
