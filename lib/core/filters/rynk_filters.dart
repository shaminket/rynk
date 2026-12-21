import 'package:flutter/material.dart';

enum RynkFilterCollection {
  original,
  timePalette,
  atmospheric,
}

class RynkPhotoFilter {
  const RynkPhotoFilter({
    required this.id,
    required this.name,
    required this.matrix,
    this.collection = RynkFilterCollection.original,
    this.showTimeStamp = false,
    this.tintColor,
    this.tintOpacity = 0.0,
    this.hasVignette = false,
    this.specialDateId,
  });

  final String id;
  final String name;
  final List<double> matrix;
  final RynkFilterCollection collection;
  final bool showTimeStamp;
  final Color? tintColor;
  final double tintOpacity;
  final bool hasVignette;
  final String? specialDateId;

  ColorFilter get colorFilter => ColorFilter.matrix(matrix);

  bool get isIdentity =>
      id == 'natural' && !showTimeStamp && tintColor == null && !hasVignette;
}

/// Filtros exclusivos de Rynk (cero rojo, naranja, verde ni rosa).
/// - Estado inicial: `Original`.
/// - Deslizar hacia arriba: 6 filtros de la Colección Hora & Paleta Rynk.
/// - Deslizar hacia abajo: 6 filtros de la Colección Atmosférica.
class RynkFilters {
  RynkFilters._();

  static const List<double> _identityMatrix = <double>[
    1, 0, 0, 0, 0,
    0, 1, 0, 0, 0,
    0, 0, 1, 0, 0,
    0, 0, 0, 1, 0,
  ];

  static const RynkPhotoFilter original = RynkPhotoFilter(
    id: 'natural',
    name: 'Original',
    collection: RynkFilterCollection.original,
    matrix: _identityMatrix,
  );

  /// Colección Hora & Paleta Rynk (deslizar de abajo hacia arriba).
  static const List<RynkPhotoFilter> timePaletteFilters = [
    RynkPhotoFilter(
      id: 'time_normal',
      name: 'Normal + Hora',
      collection: RynkFilterCollection.timePalette,
      showTimeStamp: true,
      matrix: _identityMatrix,
    ),
    RynkPhotoFilter(
      id: 'time_morado_rynk',
      name: 'Morado Rynk + Hora',
      collection: RynkFilterCollection.timePalette,
      showTimeStamp: true,
      tintColor: Color(0xFF7C3AED),
      tintOpacity: 0.16,
      matrix: <double>[
        1.02, 0.01, 0.06, 0, 2,
        0.00, 0.94, 0.04, 0, -4,
        0.06, 0.03, 1.14, 0, 10,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'time_azul_cosmico',
      name: 'Azul Cósmico + Hora',
      collection: RynkFilterCollection.timePalette,
      showTimeStamp: true,
      tintColor: Color(0xFF2563EB),
      tintOpacity: 0.16,
      matrix: <double>[
        0.92, 0.00, 0.04, 0, -6,
        0.01, 0.97, 0.06, 0, -2,
        0.06, 0.06, 1.18, 0, 12,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'time_indigo_estelar',
      name: 'Índigo Estelar + Hora',
      collection: RynkFilterCollection.timePalette,
      showTimeStamp: true,
      tintColor: Color(0xFF4F46E5),
      tintOpacity: 0.16,
      matrix: <double>[
        0.96, 0.01, 0.06, 0, -3,
        0.00, 0.94, 0.06, 0, -4,
        0.07, 0.05, 1.18, 0, 11,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'time_obsidiana_lunar',
      name: 'Obsidiana Lunar + Hora',
      collection: RynkFilterCollection.timePalette,
      showTimeStamp: true,
      tintColor: Color(0xFF64748B),
      tintOpacity: 0.14,
      matrix: <double>[
        0.74, 0.20, 0.12, 0, -4,
        0.16, 0.76, 0.14, 0, -4,
        0.18, 0.22, 0.78, 0, 4,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'time_cian_nebulosa',
      name: 'Cian Nebulosa + Hora',
      collection: RynkFilterCollection.timePalette,
      showTimeStamp: true,
      tintColor: Color(0xFF0891B2),
      tintOpacity: 0.16,
      matrix: <double>[
        0.88, 0.02, 0.04, 0, -8,
        0.02, 1.03, 0.08, 0, 2,
        0.04, 0.10, 1.14, 0, 10,
        0, 0, 0, 1, 0,
      ],
    ),
  ];

  /// Colección Atmosférica (deslizar de arriba hacia abajo; cero rojo/naranja/verde/rosa).
  static const List<RynkPhotoFilter> atmosphericFilters = [
    RynkPhotoFilter(
      id: 'atmo_noir_espacial',
      name: 'Noir Espacial',
      collection: RynkFilterCollection.atmospheric,
      matrix: <double>[
        0.36, 0.70, 0.14, 0, -24,
        0.36, 0.70, 0.14, 0, -24,
        0.36, 0.70, 0.14, 0, -22,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'atmo_plata_fria',
      name: 'Plata Fría',
      collection: RynkFilterCollection.atmospheric,
      tintColor: Color(0xFF93C5FD),
      tintOpacity: 0.10,
      matrix: <double>[
        0.48, 0.42, 0.16, 0, 2,
        0.34, 0.56, 0.18, 0, 4,
        0.32, 0.44, 0.42, 0, 14,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'atmo_medianoche',
      name: 'Medianoche',
      collection: RynkFilterCollection.atmospheric,
      tintColor: Color(0xFF1E3A8A),
      tintOpacity: 0.18,
      matrix: <double>[
        0.84, 0.00, 0.04, 0, -18,
        0.00, 0.88, 0.08, 0, -14,
        0.06, 0.08, 1.18, 0, 4,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'atmo_bruma_lavanda',
      name: 'Bruma Lavanda',
      collection: RynkFilterCollection.atmospheric,
      tintColor: Color(0xFFC4B5FD),
      tintOpacity: 0.16,
      matrix: <double>[
        0.96, 0.04, 0.06, 0, 10,
        0.02, 0.92, 0.06, 0, 6,
        0.08, 0.06, 1.10, 0, 18,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'atmo_eclipse',
      name: 'Eclipse',
      collection: RynkFilterCollection.atmospheric,
      hasVignette: true,
      matrix: <double>[
        1.04, 0.00, 0.04, 0, -8,
        0.00, 1.00, 0.04, 0, -10,
        0.04, 0.04, 1.12, 0, -2,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'atmo_estelar_vintage',
      name: 'Estelar Vintage',
      collection: RynkFilterCollection.atmospheric,
      tintColor: Color(0xFF312E81),
      tintOpacity: 0.12,
      matrix: <double>[
        0.86, 0.08, 0.06, 0, 12,
        0.04, 0.86, 0.08, 0, 12,
        0.06, 0.10, 0.98, 0, 20,
        0, 0, 0, 1, 0,
      ],
    ),
  ];

  static const List<RynkPhotoFilter> all = [
    original,
    ...timePaletteFilters,
    ...atmosphericFilters,
  ];

  /// Filtros heredados de versiones anteriores para preservar fotos ya guardadas.
  static const List<RynkPhotoFilter> _legacyFilters = [
    RynkPhotoFilter(
      id: 'obsidian_lavender',
      name: 'Obsidiana',
      matrix: <double>[
        1.04, 0.02, 0.08, 0, -6,
        0.00, 0.94, 0.05, 0, -8,
        0.08, 0.04, 1.16, 0, 6,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'midnight_blue',
      name: 'Azul Noche',
      matrix: <double>[
        0.92, 0.00, 0.05, 0, -8,
        0.02, 0.96, 0.08, 0, -6,
        0.08, 0.08, 1.20, 0, 8,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'nebula_velvet',
      name: 'Nebulosa',
      matrix: <double>[
        1.10, 0.03, 0.12, 0, -4,
        0.00, 0.88, 0.08, 0, -10,
        0.14, 0.04, 1.24, 0, 10,
        0, 0, 0, 1, 0,
      ],
    ),
    RynkPhotoFilter(
      id: 'violet_noir',
      name: 'Noir Morado',
      matrix: <double>[
        0.48, 0.42, 0.22, 0, -4,
        0.34, 0.44, 0.16, 0, -8,
        0.42, 0.36, 0.48, 0, 14,
        0, 0, 0, 1, 0,
      ],
    ),
  ];

  static List<RynkPhotoFilter> availableForDate(DateTime date) => all;

  /// Devuelve el filtro correspondiente a un índice con signo:
  /// `0` = Original, `+1..+6` = Colección Hora & Paleta, `-1..-6` = Colección Atmosférica.
  static RynkPhotoFilter bySwipeIndex(int signedIndex) {
    if (signedIndex == 0) return original;
    if (signedIndex > 0) {
      final idx = (signedIndex - 1).clamp(0, timePaletteFilters.length - 1);
      return timePaletteFilters[idx];
    }
    final idx = (-signedIndex - 1).clamp(0, atmosphericFilters.length - 1);
    return atmosphericFilters[idx];
  }

  static RynkPhotoFilter byId(String id) {
    for (final f in all) {
      if (f.id == id) return f;
    }
    for (final f in _legacyFilters) {
      if (f.id == id) return f;
    }
    return original;
  }
}
