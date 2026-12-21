import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

/// Servicio de **Revelado Espacial Sorpresa** (100% automático e impredecible).
/// - Mantiene un contador secreto en `SharedPreferences` sorteado entre 4 y 9 fotos
///   para que el usuario nunca sepa cuándo una captura entrará en Revelado Espacial.
/// - Permite configurar la duración de revelado en Ajustes desde 1 día (24h) hasta 365 días (1 año),
///   con valor predeterminado de 7 días.
class SpatialRevealService {
  SpatialRevealService._();

  static const String _kRevealDurationDays = 'rynk_spatial_reveal_days';
  static const String _kSecretCountdown = 'rynk_spatial_reveal_countdown';
  static const int defaultDurationDays = 7;
  static const int minDurationDays = 1;
  static const int maxDurationDays = 365;

  static final math.Random _rng = math.Random();

  static Future<int> getDurationDays() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getInt(_kRevealDurationDays) ?? defaultDurationDays;
    return raw.clamp(minDurationDays, maxDurationDays);
  }

  static Future<void> setDurationDays(int days) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _kRevealDurationDays,
      days.clamp(minDurationDays, maxDurationDays),
    );
  }

  /// Consume un paso del contador secreto al guardar un momento.
  /// Devuelve `true` cuando toca sellar la foto automáticamente en Revelado Espacial
  /// y sortea un nuevo intervalo aleatorio (4 a 9 fotos) para la próxima sorpresa.
  static Future<bool> consumeSurpriseRoll() async {
    final prefs = await SharedPreferences.getInstance();
    int remaining = prefs.getInt(_kSecretCountdown) ?? (4 + _rng.nextInt(6));
    remaining -= 1;

    if (remaining <= 0) {
      final nextInterval = 4 + _rng.nextInt(6); // 4..9 fotos
      await prefs.setInt(_kSecretCountdown, nextInterval);
      return true;
    }

    await prefs.setInt(_kSecretCountdown, remaining);
    return false;
  }

  /// Calcula la fecha exacta de desbloqueo según la configuración actual.
  static Future<DateTime> computeUnlockDate(DateTime from) async {
    final days = await getDurationDays();
    return from.add(Duration(days: days));
  }

  /// Formatea el tiempo restante exacto (ej. "Disponible en 14 días y 5 horas").
  static String formatRemaining(DateTime unlockAt, DateTime now) {
    final diff = unlockAt.difference(now);
    if (diff.isNegative || diff.inSeconds <= 0) {
      return '¡Listo para revelar!';
    }
    final days = diff.inDays;
    final hours = diff.inHours.remainder(24);
    final minutes = diff.inMinutes.remainder(60);

    if (days >= 1) {
      final dLabel = days == 1 ? '1 día' : '$days días';
      if (hours > 0) {
        final hLabel = hours == 1 ? '1 hora' : '$hours horas';
        return 'Disponible en $dLabel y $hLabel';
      }
      return 'Disponible en $dLabel';
    }
    if (hours >= 1) {
      final hLabel = hours == 1 ? '1 hora' : '$hours horas';
      if (minutes > 0) {
        return 'Disponible en $hLabel y $minutes min';
      }
      return 'Disponible en $hLabel';
    }
    final mSafe = minutes.clamp(1, 59);
    return 'Disponible en $mSafe min';
  }

  /// Etiqueta legible para la duración configurada en Ajustes.
  static String formatDurationLabel(int days) {
    if (days <= 1) return '24 horas (1 día)';
    if (days == 7) return '7 días (1 semana)';
    if (days == 14) return '14 días (2 semanas)';
    if (days == 30) return '30 días (1 mes)';
    if (days == 90) return '90 días (3 meses)';
    if (days == 180) return '180 días (6 meses)';
    if (days >= 365) return '1 año completo (365 días)';
    return '$days días';
  }
}
