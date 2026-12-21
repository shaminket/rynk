import 'dart:convert';

class TaggedPerson {
  const TaggedPerson({
    required this.name,
    this.phone,
  });

  final String name;
  final String? phone;

  Map<String, dynamic> toJson() => {
        'name': name,
        'phone': phone,
      };

  factory TaggedPerson.fromJson(Map<String, dynamic> json) => TaggedPerson(
        name: (json['name'] ?? '') as String,
        phone: json['phone'] as String?,
      );
}

enum VerificationStatus {
  verified,
  pendingVerification,
}

/// Modelo inmutable de un momento guardado en Rynk.
class Moment {
  const Moment({
    required this.id,
    required this.photoPath,
    required this.cropOffsetX,
    required this.cropOffsetY,
    required this.cropScale,
    required this.isLiveMoment,
    required this.filterId,
    required this.companions,
    required this.locationName,
    required this.story,
    required this.createdAt,
    required this.dateKey,
    required this.verificationStatus,
    this.extraPhotoPaths = const [],
    this.isSolo = false,
    this.latitude,
    this.longitude,
    this.specialDateId,
    this.ntpVerifiedAt,
    this.audioPath,
    this.isSealed = false,
    this.unlockAt,
    this.moodWeather,
  });

  final String id;

  /// Ruta absoluta de la fotografía principal completa original (comprimida eficientemente).
  final String photoPath;

  /// Rutas de fotografías adicionales agregadas a la misma aventura (galería o cámara Rynk).
  final List<String> extraPhotoPaths;

  /// True si el usuario eligió explícitamente "Estoy solo".
  final bool isSolo;

  /// Coordenadas normalizadas (-1.0 a 1.0) del encuadre dentro del corazón.
  final double cropOffsetX;
  final double cropOffsetY;
  final double cropScale;

  /// True si el momento nació desde la cámara interna de Rynk (se conserva aunque agregue más fotos).
  final bool isLiveMoment;
  final String filterId;
  final List<TaggedPerson> companions;
  final String locationName;
  final double? latitude;
  final double? longitude;
  final String story;
  final DateTime createdAt;

  /// Clave de día en formato YYYY-MM-DD basada en la fecha validada.
  final String dateKey;
  final VerificationStatus verificationStatus;
  final String? specialDateId;
  final DateTime? ntpVerifiedAt;

  /// Ruta local del micro-audio ambiental opcional (.m4a, máx. 10 segundos).
  final String? audioPath;

  /// True mientras el momento permanezca sellado en **Revelado Espacial Sorpresa**.
  final bool isSealed;

  /// Fecha/hora validada en la que el sello puede romperse para revelar la foto.
  final DateTime? unlockAt;

  /// Clima Espacial del Día opcional (`epico`, `tranquilo`, `cansado`, `nostalgico`, `caotico`).
  final String? moodWeather;

  bool get hasAudio => audioPath != null && audioPath!.trim().isNotEmpty;

  bool get isPending =>
      verificationStatus == VerificationStatus.pendingVerification;

  /// True si está sellado y ya cumplió su fecha de revelado.
  bool isReadyToUnseal(DateTime now) {
    if (!isSealed) return false;
    if (unlockAt == null) return true;
    return !now.isBefore(unlockAt!);
  }

  List<String> get allPhotoPaths => [photoPath, ...extraPhotoPaths];

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'photo_path': photoPath,
      'extra_photos_json': jsonEncode(extraPhotoPaths),
      'is_solo': isSolo ? 1 : 0,
      'crop_offset_x': cropOffsetX,
      'crop_offset_y': cropOffsetY,
      'crop_scale': cropScale,
      'is_live_moment': isLiveMoment ? 1 : 0,
      'filter_id': filterId,
      'companions_json': jsonEncode(companions.map((c) => c.toJson()).toList()),
      'location_name': locationName,
      'latitude': latitude,
      'longitude': longitude,
      'story': story,
      'created_at': createdAt.toIso8601String(),
      'date_key': dateKey,
      'verification_status': verificationStatus == VerificationStatus.verified
          ? 'verified'
          : 'pending_verification',
      'special_date_id': specialDateId,
      'ntp_verified_at': ntpVerifiedAt?.toIso8601String(),
      'audio_path': audioPath,
      'is_sealed': isSealed ? 1 : 0,
      'unlock_at': unlockAt?.toIso8601String(),
      'mood_weather': moodWeather,
    };
  }

  factory Moment.fromMap(Map<String, dynamic> map) {
    final rawCompanions = map['companions_json'] as String? ?? '[]';
    final decoded = jsonDecode(rawCompanions) as List<dynamic>;
    final companions = decoded
        .map((e) => TaggedPerson.fromJson(e as Map<String, dynamic>))
        .toList();

    final rawExtras = map['extra_photos_json'] as String? ?? '[]';
    final decodedExtras = (jsonDecode(rawExtras) as List<dynamic>)
        .map((e) => e.toString())
        .toList();

    return Moment(
      id: map['id'] as String,
      photoPath: map['photo_path'] as String,
      extraPhotoPaths: decodedExtras,
      isSolo: (map['is_solo'] as int? ?? 0) == 1,
      cropOffsetX: (map['crop_offset_x'] as num?)?.toDouble() ?? 0.0,
      cropOffsetY: (map['crop_offset_y'] as num?)?.toDouble() ?? 0.0,
      cropScale: (map['crop_scale'] as num?)?.toDouble() ?? 1.0,
      isLiveMoment: (map['is_live_moment'] as int? ?? 0) == 1,
      filterId: map['filter_id'] as String? ?? 'natural',
      companions: companions,
      locationName: map['location_name'] as String? ?? 'Lugar desconocido',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      story: map['story'] as String? ?? '',
      createdAt: DateTime.parse(map['created_at'] as String),
      dateKey: map['date_key'] as String,
      verificationStatus:
          (map['verification_status'] as String?) == 'pending_verification'
              ? VerificationStatus.pendingVerification
              : VerificationStatus.verified,
      specialDateId: map['special_date_id'] as String?,
      ntpVerifiedAt: map['ntp_verified_at'] != null
          ? DateTime.tryParse(map['ntp_verified_at'] as String)
          : null,
      audioPath: map['audio_path'] as String?,
      isSealed: (map['is_sealed'] as int? ?? 0) == 1,
      unlockAt: map['unlock_at'] != null
          ? DateTime.tryParse(map['unlock_at'] as String)
          : null,
      moodWeather: map['mood_weather'] as String?,
    );
  }
}
