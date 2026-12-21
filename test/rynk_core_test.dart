import 'package:flutter_test/flutter_test.dart';
import 'package:rynk/core/calendar/special_dates.dart';
import 'package:rynk/core/copy/sarcastic_copy.dart';
import 'package:rynk/core/copy/solo_roasts.dart';
import 'package:rynk/core/filters/rynk_filters.dart';
import 'package:rynk/core/services/christmas_gift_service.dart';
import 'package:rynk/core/services/streak_service.dart';
import 'package:rynk/data/models/moment_model.dart';

Moment _fakeMoment(DateTime dt) => Moment(
      id: dt.toIso8601String(),
      photoPath: '/tmp/test.jpg',
      cropOffsetX: 0,
      cropOffsetY: 0,
      cropScale: 1,
      isLiveMoment: true,
      filterId: 'natural',
      companions: const [],
      locationName: 'CDMX',
      story: 'Historia de prueba',
      createdAt: dt,
      dateKey: StreakService.formatDateKey(dt),
      verificationStatus: VerificationStatus.verified,
    );

List<Moment> _rangeMoments(DateTime start, DateTime end) {
  final list = <Moment>[];
  var cursor = start;
  while (!cursor.isAfter(end)) {
    list.add(_fakeMoment(cursor));
    cursor = cursor.add(const Duration(days: 1));
  }
  return list;
}

void main() {
  test('Calcula dinámicamente el 3er domingo de junio para Día del Padre', () {
    expect(SpecialDatesCalendar.fathersDayForYear(2027), DateTime(2027, 6, 20));
    expect(SpecialDatesCalendar.fathersDayForYear(2028), DateTime(2028, 6, 18));
    expect(SpecialDatesCalendar.allForYear(2027).length, 12);
  });

  test('20 de mayo activa Modo Aniversario y desbloquea todos los filtros', () {
    final may20 = DateTime(2027, 5, 20);
    final event = SpecialDatesCalendar.forDate(may20);
    expect(event, isNotNull);
    expect(event!.isAnniversaryMode, isTrue);
    expect(event.actionUrl, 'https://shaminket.com');
    expect(RynkFilters.availableForDate(may20).length, RynkFilters.all.length);
  });

  test('Escala proporcional de los 5 niveles del Regalo Navideño', () {
    expect(ChristmasGiftService.tierForStreakDays(0), ChristmasGiftTier.none);
    expect(ChristmasGiftService.tierForStreakDays(1), ChristmasGiftTier.chispa);
    expect(ChristmasGiftService.tierForStreakDays(29), ChristmasGiftTier.chispa);
    expect(ChristmasGiftService.tierForStreakDays(30), ChristmasGiftTier.orbita);
    expect(ChristmasGiftService.tierForStreakDays(89), ChristmasGiftTier.orbita);
    expect(ChristmasGiftService.tierForStreakDays(90), ChristmasGiftTier.nebulosa);
    expect(ChristmasGiftService.tierForStreakDays(179), ChristmasGiftTier.nebulosa);
    expect(ChristmasGiftService.tierForStreakDays(180), ChristmasGiftTier.galaxia);
    expect(ChristmasGiftService.tierForStreakDays(358), ChristmasGiftTier.galaxia);
    expect(ChristmasGiftService.tierForStreakDays(359), ChristmasGiftTier.supernova);
  });

  test('Usuario que empieza en noviembre recibe regalo proporcional en custodia el 25 dic y pasa a Permanente el 1 ene si sobrevive', () {
    // Empieza el 15 de noviembre de 2027 (41 días al 25 dic -> Nivel 2 Órbita)
    final momentsUntilDec25 =
        _rangeMoments(DateTime(2027, 11, 15), DateTime(2027, 12, 25));

    final onDec25 =
        StreakService.calculate(momentsUntilDec25, DateTime(2027, 12, 25));
    expect(onDec25.christmasGift.status, ChristmasGiftStatus.inCustody);
    expect(onDec25.christmasGift.currentTier, ChristmasGiftTier.orbita);
    expect(onDec25.currentStreak, 41);

    // Si falla el 26 de diciembre y llega el 27 -> revocado y racha = 0
    final failedDec26 =
        StreakService.calculate(momentsUntilDec25, DateTime(2027, 12, 27));
    expect(failedDec26.christmasGift.status, ChristmasGiftStatus.revoked);
    expect(failedDec26.christmasGift.showVisualEffectOnConstellation, isFalse);
    expect(failedDec26.currentStreak, 0);

    // Si sobrevive del 25 al 31 de diciembre completos -> el 1 de enero de 2028 queda Permanente
    final survivedYear =
        _rangeMoments(DateTime(2027, 11, 15), DateTime(2027, 12, 31));
    final onJan1Next =
        StreakService.calculate(survivedYear, DateTime(2028, 1, 1));
    expect(onJan1Next.christmasGift.permanentHistory.length, 1);
    expect(onJan1Next.christmasGift.permanentHistory.first.year, 2027);
    expect(
      onJan1Next.christmasGift.permanentHistory.first.tier,
      ChristmasGiftTier.orbita,
    );
  });

  test('Ediciones únicas por año nunca repiten sello dos años seguidos y modo supervivencia activo 26-31 dic', () {
    for (int year = 2026; year <= 2040; year++) {
      final a = ChristmasGiftService.editionForYear(year);
      final b = ChristmasGiftService.editionForYear(year + 1);
      expect(a.shape, isNot(b.shape));
      expect(a.editionName, isNot(b.editionName));
    }
    expect(
      SarcasticCopy.pickDailyReminder(DateTime(2027, 12, 29)),
      contains('29 de diciembre'),
    );
  });

  test('SoloRoastGenerator genera más de 1000 frases únicas para plan en solitario', () {
    expect(SoloRoastGenerator.totalVariants, greaterThanOrEqualTo(1000));
    final all = <String>{};
    for (int i = 0; i < SoloRoastGenerator.totalVariants; i++) {
      final line = SoloRoastGenerator.byIndex(i);
      expect(line.trim(), isNotEmpty);
      all.add(line);
    }
    expect(all.length, SoloRoastGenerator.totalVariants);
    expect(all.any((s) => s.contains('Solito')), isTrue);
    expect(all.any((s) => s.contains('con amigos mucho mejor')), isTrue);
  });
}
