import 'dart:convert';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocationResult {
  const LocationResult({
    required this.displayName,
    this.latitude,
    this.longitude,
  });

  final String displayName;
  final double? latitude;
  final double? longitude;
}

/// Ubicación en tiempo real (GPS + geocoding) y búsqueda manual con Nominatim (OpenStreetMap).
class LocationService {
  LocationService._();

  static Future<LocationResult> getCurrentLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('El GPS está desactivado en tu dispositivo.');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Permiso de ubicación denegado.');
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );

    String address =
        '${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}';
    try {
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final parts = <String>[
          if ((p.subLocality ?? '').isNotEmpty) p.subLocality!,
          if ((p.locality ?? '').isNotEmpty) p.locality!,
          if ((p.administrativeArea ?? '').isNotEmpty) p.administrativeArea!,
        ];
        if (parts.isNotEmpty) {
          address = parts.join(', ');
        } else if ((p.street ?? '').isNotEmpty) {
          address = p.street!;
        }
      }
    } catch (_) {
      // Mantiene coordenadas legibles si el geocoder nativo falla sin conexión
    }

    return LocationResult(
      displayName: address,
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }

  /// Búsqueda gratuita de direcciones mediante Nominatim (OpenStreetMap, sin API key).
  static Future<List<LocationResult>> searchAddressNominatim(
    String query,
  ) async {
    final trimmed = query.trim();
    if (trimmed.length < 3) return [];

    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'format': 'json',
      'limit': '6',
      'addressdetails': '1',
      'q': trimmed,
    });

    final response = await http.get(
      uri,
      headers: const {
        'User-Agent': 'RynkByShaMynKet/1.0 (https://shaminket.com)',
        'Accept-Language': 'es',
      },
    ).timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) return [];

    final List<dynamic> items = jsonDecode(response.body) as List<dynamic>;
    return items.map((item) {
      final map = item as Map<String, dynamic>;
      return LocationResult(
        displayName: (map['display_name'] ?? trimmed) as String,
        latitude: double.tryParse((map['lat'] ?? '').toString()),
        longitude: double.tryParse((map['lon'] ?? '').toString()),
      );
    }).toList();
  }
}
