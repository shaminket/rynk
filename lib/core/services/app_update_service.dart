import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'onboarding_service.dart';

class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.downloadUrl,
    required this.notes,
  });

  final String latestVersion;
  final String downloadUrl;
  final String notes;
}

enum UpdateCheckStatus {
  updateAvailable,
  upToDate,
  unreachable,
}

class UpdateCheckResult {
  const UpdateCheckResult({
    required this.status,
    this.info,
  });

  final UpdateCheckStatus status;
  final AppUpdateInfo? info;
}

/// Servicio ligero del ecosistema oficial de Rynk (`https://rynk.shaminket.com`):
/// - Verifica `https://rynk.shaminket.com/version.json` con timeout de 4 segundos.
/// - En modo silencioso nunca arroja errores ni bloquea el arranque si el dominio no responde.
/// - Abre enlaces externos de forma segura con `url_launcher`.
class AppUpdateService {
  AppUpdateService._();

  static const String officialWebsiteUrl = 'https://rynk.shaminket.com';
  static const String versionEndpointUrl =
      'https://rynk.shaminket.com/version.json';
  static const String currentVersion = OnboardingService.currentAppVersion;
  static const Duration requestTimeout = Duration(seconds: 4);

  /// Consulta `version.json` en segundo plano.
  static Future<UpdateCheckResult> checkForUpdates({
    bool requireConnectivityCheck = true,
  }) async {
    try {
      if (requireConnectivityCheck) {
        final conn = await Connectivity().checkConnectivity();
        final hasNet = conn.any((c) => c != ConnectivityResult.none);
        if (!hasNet) {
          return const UpdateCheckResult(status: UpdateCheckStatus.unreachable);
        }
      }

      final response = await http
          .get(
            Uri.parse(versionEndpointUrl),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(requestTimeout);

      if (response.statusCode != 200 || response.body.trim().isEmpty) {
        return const UpdateCheckResult(status: UpdateCheckStatus.unreachable);
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        return const UpdateCheckResult(status: UpdateCheckStatus.unreachable);
      }

      final latestVersion =
          (decoded['latest_version'] as String?)?.trim() ?? '';
      if (latestVersion.isEmpty) {
        return const UpdateCheckResult(status: UpdateCheckStatus.unreachable);
      }

      final rawDownloadUrl =
          (decoded['download_url'] as String?)?.trim() ?? '';
      final downloadUrl = rawDownloadUrl.startsWith('http')
          ? rawDownloadUrl
          : officialWebsiteUrl;

      final rawNotes = (decoded['notes'] as String?)?.trim() ?? '';
      final notes = rawNotes.isNotEmpty
          ? rawNotes
          : 'Nueva actualización espacial lista para descargar con mejoras para tu bitácora.';

      final info = AppUpdateInfo(
        latestVersion: latestVersion,
        downloadUrl: downloadUrl,
        notes: notes,
      );

      if (isVersionNewer(latestVersion, currentVersion)) {
        return UpdateCheckResult(
          status: UpdateCheckStatus.updateAvailable,
          info: info,
        );
      }

      return UpdateCheckResult(
        status: UpdateCheckStatus.upToDate,
        info: info,
      );
    } catch (_) {
      return const UpdateCheckResult(status: UpdateCheckStatus.unreachable);
    }
  }

  /// Devuelve `true` si [candidate] es estrictamente mayor que [installed] (semver X.Y.Z).
  static bool isVersionNewer(String candidate, String installed) {
    final a = _parseSemver(candidate);
    final b = _parseSemver(installed);
    for (int i = 0; i < 3; i++) {
      if (a[i] > b[i]) return true;
      if (a[i] < b[i]) return false;
    }
    return false;
  }

  static List<int> _parseSemver(String raw) {
    final cleaned = raw.split('+').first.split('-').first.trim();
    final parts = cleaned.split('.');
    return List<int>.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
    );
  }

  /// Abre una URL externa de forma segura en el navegador del sistema.
  static Future<bool> openExternalUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
