import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Servicio de Candado Biométrico (Huella / Rostro / PIN del dispositivo) mediante `local_auth`.
/// Viene desactivado por defecto (`false`).
class BiometricLockService {
  BiometricLockService._();

  static const String _enabledKey = 'rynk_biometric_lock_enabled';
  static final LocalAuthentication _auth = LocalAuthentication();

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? false;
  }

  static Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }

  static Future<bool> isDeviceSupported() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      return supported || canCheck;
    } on PlatformException {
      return false;
    }
  }

  static Future<bool> authenticate({
    String reason = 'Desbloquea tu diario espacial Rynk',
  }) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: false, // Permite huella, rostro o PIN/patrón del dispositivo
        ),
      );
    } on PlatformException {
      return false;
    }
  }
}
