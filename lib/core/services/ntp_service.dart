import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:ntp/ntp.dart';

import '../../data/database/rynk_database.dart';

enum NtpStatus {
  verified,
  clockTampered,
  offline,
}

class NtpValidationResult {
  const NtpValidationResult({
    required this.status,
    required this.effectiveTime,
    this.driftMinutes = 0,
  });

  final NtpStatus status;
  final DateTime effectiveTime;
  final int driftMinutes;

  bool get isVerified => status == NtpStatus.verified;
  bool get isTampered => status == NtpStatus.clockTampered;
  bool get isOffline => status == NtpStatus.offline;
}

/// Validación antitrampas contra time.google.com con tolerancia máxima de 5 minutos.
class NtpService {
  NtpService._();

  static const String ntpHost = 'time.google.com';
  static const Duration maxAllowedDrift = Duration(minutes: 5);

  static Future<NtpValidationResult> validateCurrentTime() async {
    final deviceNow = DateTime.now();
    try {
      final connectivity = await Connectivity().checkConnectivity();
      final hasNetwork = connectivity.any((c) => c != ConnectivityResult.none);
      if (!hasNetwork) {
        return NtpValidationResult(
          status: NtpStatus.offline,
          effectiveTime: deviceNow,
        );
      }

      final ntpNow = await NTP.now(
        lookUpAddress: ntpHost,
        timeout: const Duration(seconds: 5),
      );

      final diff = deviceNow.difference(ntpNow).abs();
      if (diff > maxAllowedDrift) {
        return NtpValidationResult(
          status: NtpStatus.clockTampered,
          effectiveTime: ntpNow,
          driftMinutes: diff.inMinutes.clamp(1, 999999),
        );
      }

      return NtpValidationResult(
        status: NtpStatus.verified,
        effectiveTime: ntpNow,
        driftMinutes: diff.inMinutes,
      );
    } catch (_) {
      return NtpValidationResult(
        status: NtpStatus.offline,
        effectiveTime: deviceNow,
      );
    }
  }

  /// Valida automáticamente los momentos guardados sin conexión al recuperar internet.
  /// Devuelve la cantidad de momentos verificados en esta pasada.
  static Future<int> reconcilePendingMoments() async {
    final pending = await RynkDatabase.instance.getPendingMoments();
    if (pending.isEmpty) return 0;

    final check = await validateCurrentTime();
    if (!check.isVerified) return 0;

    int verifiedCount = 0;
    for (final moment in pending) {
      // Verifica que el momento no tenga fecha futura respecto a NTP
      if (!moment.createdAt.isAfter(
        check.effectiveTime.add(maxAllowedDrift),
      )) {
        await RynkDatabase.instance.markMomentVerified(
          moment.id,
          check.effectiveTime,
        );
        verifiedCount++;
      }
    }
    return verifiedCount;
  }
}
