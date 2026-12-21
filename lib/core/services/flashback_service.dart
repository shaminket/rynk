import '../../data/models/moment_model.dart';

class FlashbackMemory {
  const FlashbackMemory({
    required this.moment,
    required this.periodLabel,
    required this.headline,
  });

  final Moment moment;
  final String periodLabel;
  final String headline;
}

/// Motor de Flashbacks ("Un día como hoy"):
/// A partir de que exista al menos 1 mes de registros en `sqflite`, busca recuerdos
/// exactos de hace 1 mes, 6 meses o 1 año.
class FlashbackService {
  FlashbackService._();

  static DateTime _subtractMonths(DateTime date, int months) {
    final totalMonths = date.year * 12 + (date.month - 1) - months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final targetDay =
        date.day > lastDayOfTargetMonth ? lastDayOfTargetMonth : date.day;
    return DateTime(targetYear, targetMonth, targetDay);
  }

  static FlashbackMemory? findTodayFlashback({
    required List<Moment> moments,
    required DateTime now,
  }) {
    if (moments.isEmpty) return null;

    final today = DateTime(now.year, now.month, now.day);

    // Requiere al menos ~1 mes (28 días) desde el primer registro guardado
    DateTime oldest = moments.first.createdAt;
    for (final m in moments) {
      if (m.createdAt.isBefore(oldest)) {
        oldest = m.createdAt;
      }
    }
    if (today.difference(DateTime(oldest.year, oldest.month, oldest.day)).inDays <
        28) {
      return null;
    }

    final targets = <(DateTime, String)>[
      (_subtractMonths(today, 12), '1 año'),
      (_subtractMonths(today, 6), '6 meses'),
      (_subtractMonths(today, 1), '1 mes'),
    ];

    for (final (targetDate, label) in targets) {
      final matches = moments.where((m) {
        final d = m.createdAt;
        return d.year == targetDate.year &&
            d.month == targetDate.month &&
            d.day == targetDate.day;
      }).toList();

      if (matches.isNotEmpty) {
        // Priorizar Momento en vivo si hubo varios ese día
        matches.sort((a, b) {
          if (a.isLiveMoment != b.isLiveMoment) {
            return a.isLiveMoment ? -1 : 1;
          }
          return b.createdAt.compareTo(a.createdAt);
        });
        final chosen = matches.first;
        final place = chosen.locationName.trim();
        final people = chosen.companions.map((c) => c.name.trim()).where((s) => s.isNotEmpty).toList();

        final buffer = StringBuffer('Un día como hoy hace $label');
        if (place.isNotEmpty) {
          buffer.write(' estabas en $place');
        } else {
          buffer.write(' guardaste este recuerdo');
        }
        if (people.isNotEmpty) {
          final companionText =
              people.length == 1 ? people.first : '${people.first} y ${people.length - 1} más';
          buffer.write(' con $companionText');
        }

        return FlashbackMemory(
          moment: chosen,
          periodLabel: 'Hace $label',
          headline: buffer.toString(),
        );
      }
    }

    return null;
  }
}
