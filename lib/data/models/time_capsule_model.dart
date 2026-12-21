/// Modelo de la Cápsula del Tiempo Anual guardada localmente en sqflite (`time_capsules`).
class TimeCapsule {
  const TimeCapsule({
    required this.year,
    required this.initialLetter,
    required this.sealedAt,
    this.yearEndSummary,
    this.openedAt,
  });

  final int year;
  final String initialLetter;
  final String? yearEndSummary;
  final DateTime sealedAt;
  final DateTime? openedAt;

  bool get isOpened => openedAt != null;

  TimeCapsule copyWith({
    String? yearEndSummary,
    DateTime? openedAt,
  }) {
    return TimeCapsule(
      year: year,
      initialLetter: initialLetter,
      sealedAt: sealedAt,
      yearEndSummary: yearEndSummary ?? this.yearEndSummary,
      openedAt: openedAt ?? this.openedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'year': year,
      'initial_letter': initialLetter,
      'year_end_summary': yearEndSummary,
      'sealed_at': sealedAt.toIso8601String(),
      'opened_at': openedAt?.toIso8601String(),
    };
  }

  factory TimeCapsule.fromMap(Map<String, dynamic> map) {
    return TimeCapsule(
      year: map['year'] as int,
      initialLetter: (map['initial_letter'] ?? '') as String,
      yearEndSummary: map['year_end_summary'] as String?,
      sealedAt: DateTime.parse(map['sealed_at'] as String),
      openedAt: map['opened_at'] != null
          ? DateTime.tryParse(map['opened_at'] as String)
          : null,
    );
  }
}
