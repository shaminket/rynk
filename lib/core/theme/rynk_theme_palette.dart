import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/moment_model.dart';
import '../services/streak_service.dart';

/// Paleta oficial curada de Rynk (by ShaMynKet).
/// Regla absoluta: CERO rojo, naranja, verde o rosa — solo gama espacial fría,
/// negra, morada, índigo, azul, cian y plata metálica que armoniza con el astronauta.
class RynkThemePalette {
  const RynkThemePalette({
    required this.id,
    required this.name,
    required this.background,
    required this.accent,
    required this.glow,
    required this.gradientColors,
    this.exclusiveYear,
  });

  final String id;
  final String name;
  final Color background;
  final Color accent;
  final Color glow;
  final List<Color> gradientColors;
  final int? exclusiveYear;

  bool get isAnnualExclusive => exclusiveYear != null;

  Color get surfaceCard =>
      Color.lerp(background, accent, 0.11) ?? const Color(0xFF141126);

  Color get surfaceElevated =>
      Color.lerp(background, accent, 0.18) ?? const Color(0xFF1C1736);

  Color get borderSubtle =>
      Color.lerp(background, glow, 0.24) ?? const Color(0xFF2B224B);

  LinearGradient get backgroundGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(background, Colors.black, 0.35)!,
          background,
          Color.lerp(background, accent, 0.14)!,
          Color.lerp(background, gradientColors.first, 0.18)!,
        ],
      );

  LinearGradient get cardGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(background, gradientColors.first, 0.34)!,
          Color.lerp(background, gradientColors[1 % gradientColors.length], 0.24)!,
          Color.lerp(background, Colors.black, 0.32)!,
        ],
      );

  LinearGradient get previewMetallicGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gradientColors,
      );

  /// 5 Paletas Base (desbloqueadas por defecto).
  static const RynkThemePalette moradoRynk = RynkThemePalette(
    id: 'morado_rynk',
    name: 'Morado Rynk',
    background: Color(0xFF0B0914),
    accent: Color(0xFF7C3AED),
    glow: Color(0xFFC4B5FD),
    gradientColors: [Color(0xFF4C1D95), Color(0xFF7C3AED), Color(0xFFC4B5FD)],
  );

  static const RynkThemePalette azulCosmico = RynkThemePalette(
    id: 'azul_cosmico',
    name: 'Azul Cósmico',
    background: Color(0xFF070B19),
    accent: Color(0xFF2563EB),
    glow: Color(0xFF93C5FD),
    gradientColors: [Color(0xFF1E3A8A), Color(0xFF2563EB), Color(0xFF93C5FD)],
  );

  static const RynkThemePalette indigoEstelar = RynkThemePalette(
    id: 'indigo_estelar',
    name: 'Índigo Estelar',
    background: Color(0xFF09091A),
    accent: Color(0xFF4F46E5),
    glow: Color(0xFFA5B4FC),
    gradientColors: [Color(0xFF312E81), Color(0xFF4F46E5), Color(0xFFA5B4FC)],
  );

  static const RynkThemePalette obsidianaLunar = RynkThemePalette(
    id: 'obsidiana_lunar',
    name: 'Obsidiana Lunar',
    background: Color(0xFF050508),
    accent: Color(0xFF64748B),
    glow: Color(0xFFE2E8F0),
    gradientColors: [Color(0xFF1E293B), Color(0xFF64748B), Color(0xFFE2E8F0)],
  );

  static const RynkThemePalette cianNebulosa = RynkThemePalette(
    id: 'cian_nebulosa',
    name: 'Cian Nebulosa',
    background: Color(0xFF061018),
    accent: Color(0xFF0891B2),
    glow: Color(0xFF67E8F9),
    gradientColors: [Color(0xFF164E63), Color(0xFF0891B2), Color(0xFF67E8F9)],
  );

  static const List<RynkThemePalette> basePalettes = [
    moradoRynk,
    azulCosmico,
    indigoEstelar,
    obsidianaLunar,
    cianNebulosa,
  ];

  /// Paleta exclusiva anual irrepetible (2027, 2028, 2029 y respaldo procedural frío/metálico).
  static RynkThemePalette annualForYear(int year) {
    switch (year) {
      case 2027:
        return const RynkThemePalette(
          id: 'annual_2027',
          name: 'Amatista Génesis 2027',
          background: Color(0xFF0A0817),
          accent: Color(0xFF7C3AED),
          glow: Color(0xFF38BDF8),
          gradientColors: [
            Color(0xFF7C3AED),
            Color(0xFF38BDF8),
            Color(0xFFE2E8F0),
          ],
          exclusiveYear: 2027,
        );
      case 2028:
        return const RynkThemePalette(
          id: 'annual_2028',
          name: 'Eclipse Zafiro 2028',
          background: Color(0xFF060B1B),
          accent: Color(0xFF1D4ED8),
          glow: Color(0xFF93C5FD),
          gradientColors: [
            Color(0xFF1D4ED8),
            Color(0xFF6D28D9),
            Color(0xFF93C5FD),
          ],
          exclusiveYear: 2028,
        );
      case 2029:
        return const RynkThemePalette(
          id: 'annual_2029',
          name: 'Perla Polar 2029',
          background: Color(0xFF080912),
          accent: Color(0xFFA78BFA),
          glow: Color(0xFFF8FAFC),
          gradientColors: [
            Color(0xFFCBD5E1),
            Color(0xFFA78BFA),
            Color(0xFFF8FAFC),
          ],
          exclusiveYear: 2029,
        );
      default:
        // Respaldo procedural estrictamente frío/espacial/metálico (hue 200°..274°, cero rojo/verde/naranja/rosa)
        const titles = [
          'Nebulosa Orión',
          'Cuarzo Estelar',
          'Zafiro Boreal',
          'Cobalto Lunar',
          'Vórtice Índigo',
          'Amatista Polar',
        ];
        final idx = (year.abs() * 7) % titles.length;
        final hue1 = 205.0 + ((year * 23) % 68);
        final hue2 = 215.0 + ((year * 37) % 62);
        final c1 = HSLColor.fromAHSL(1.0, hue1, 0.72, 0.52).toColor();
        final c2 = HSLColor.fromAHSL(1.0, hue2, 0.68, 0.64).toColor();
        final c3 = HSLColor.fromAHSL(1.0, (hue1 + hue2) / 2, 0.35, 0.88).toColor();
        final bg = HSLColor.fromAHSL(1.0, hue1, 0.42, 0.06).toColor();
        return RynkThemePalette(
          id: 'annual_$year',
          name: '${titles[idx]} $year',
          background: bg,
          accent: c1,
          glow: c3,
          gradientColors: [c1, c2, c3],
          exclusiveYear: year,
        );
    }
  }

  static RynkThemePalette byId(String? id, {int? fallbackYear}) {
    if (id == null || id.isEmpty) return moradoRynk;
    for (final p in basePalettes) {
      if (p.id == id) return p;
    }
    if (id.startsWith('annual_')) {
      final parsedYear = int.tryParse(id.replaceFirst('annual_', ''));
      if (parsedYear != null) {
        return annualForYear(parsedYear);
      }
    }
    if (fallbackYear != null && id == 'annual_$fallbackYear') {
      return annualForYear(fallbackYear);
    }
    return moradoRynk;
  }
}

/// Estado de desbloqueo de una paleta exclusiva anual.
class AnnualPaletteUnlockStatus {
  const AnnualPaletteUnlockStatus({
    required this.palette,
    required this.unlocked,
    required this.bestStreakInYear,
    required this.hasChristmasGift,
  });

  final RynkThemePalette palette;
  final bool unlocked;
  final int bestStreakInYear;
  final bool hasChristmasGift;

  static const int requiredDays = 100;

  int get daysRemaining => (requiredDays - bestStreakInYear).clamp(0, requiredDays);

  String get progressMessage {
    if (unlocked) {
      return hasChristmasGift
          ? 'Desbloqueada permanentemente con tu Regalo Navideño ✦'
          : 'Desbloqueada permanentemente (${bestStreakInYear}d de racha) ✦';
    }
    return 'Te faltan $daysRemaining día${daysRemaining == 1 ? '' : 's'} para desbloquear ${palette.name} (o conserva tu Regalo Navideño).';
  }
}

/// Configuración independiente de branding y personalización de Rynk.
class RynkBrandingSettings {
  const RynkBrandingSettings({
    this.appThemeId = 'morado_rynk',
    this.heartFrameId = 'morado_rynk',
    this.cardStyleId,
    this.unlockedAnnualYears = const {},
  });

  final String appThemeId;
  final String heartFrameId;

  /// `null` significa "Usar el mismo tema general".
  final String? cardStyleId;
  final Set<int> unlockedAnnualYears;

  RynkThemePalette get appPalette => RynkThemePalette.byId(appThemeId);
  RynkThemePalette get heartFramePalette => RynkThemePalette.byId(heartFrameId);
  RynkThemePalette get effectiveCardPalette =>
      RynkThemePalette.byId(cardStyleId ?? appThemeId);

  bool get cardUsesAppTheme => cardStyleId == null;

  RynkBrandingSettings copyWith({
    String? appThemeId,
    String? heartFrameId,
    String? cardStyleId,
    bool clearCardStyleId = false,
    Set<int>? unlockedAnnualYears,
  }) {
    return RynkBrandingSettings(
      appThemeId: appThemeId ?? this.appThemeId,
      heartFrameId: heartFrameId ?? this.heartFrameId,
      cardStyleId: clearCardStyleId ? null : (cardStyleId ?? this.cardStyleId),
      unlockedAnnualYears: unlockedAnnualYears ?? this.unlockedAnnualYears,
    );
  }
}

/// Proveedor centralizado de temas (`ValueNotifier`) persistido en `SharedPreferences`.
class RynkThemeProvider extends ValueNotifier<RynkBrandingSettings> {
  RynkThemeProvider() : super(const RynkBrandingSettings());

  static const _kAppTheme = 'rynk_branding_app_theme';
  static const _kHeartFrame = 'rynk_branding_heart_frame';
  static const _kCardStyle = 'rynk_branding_card_style';
  static const _kUnlockedYears = 'rynk_branding_unlocked_years';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final appId = prefs.getString(_kAppTheme) ?? 'morado_rynk';
    final heartId = prefs.getString(_kHeartFrame) ?? 'morado_rynk';
    final cardId = prefs.getString(_kCardStyle);
    final yearsList = prefs.getStringList(_kUnlockedYears) ?? const [];
    final years = yearsList.map(int.tryParse).whereType<int>().toSet();

    value = RynkBrandingSettings(
      appThemeId: appId,
      heartFrameId: heartId,
      cardStyleId: (cardId == null || cardId.isEmpty) ? null : cardId,
      unlockedAnnualYears: years,
    );
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kAppTheme, value.appThemeId);
    await prefs.setString(_kHeartFrame, value.heartFrameId);
    if (value.cardStyleId == null) {
      await prefs.remove(_kCardStyle);
    } else {
      await prefs.setString(_kCardStyle, value.cardStyleId!);
    }
    await prefs.setStringList(
      _kUnlockedYears,
      value.unlockedAnnualYears.map((y) => y.toString()).toList(),
    );
  }

  Future<void> setAppTheme(String paletteId) async {
    value = value.copyWith(appThemeId: paletteId);
    await _save();
  }

  Future<void> setHeartFrameTheme(String paletteId) async {
    value = value.copyWith(heartFrameId: paletteId);
    await _save();
  }

  Future<void> setCardStyleTheme(String? paletteId) async {
    value = paletteId == null
        ? value.copyWith(clearCardStyleId: true)
        : value.copyWith(cardStyleId: paletteId);
    await _save();
  }

  /// Evalúa y persiste desbloqueos anuales (100+ días de racha en ese año O Regalo Navideño).
  Future<void> syncAnnualUnlocks({
    required List<Moment> moments,
    required StreakSummary streak,
    required DateTime now,
  }) async {
    final updatedYears = Set<int>.from(value.unlockedAnnualYears);

    // 1. Años con sello permanente del Regalo Navideño
    for (final award in streak.christmasGift.permanentHistory) {
      updatedYears.add(award.year);
    }

    // 2. Custodia activa del Regalo Navideño (25 al 31 de diciembre) sin revocar
    if (streak.christmasGift.isInCustody && !streak.christmasGift.isRevoked) {
      updatedYears.add(now.year);
    }

    // 3. Revisar racha >= 100 días en cada año con registros (y el año actual)
    final yearsToCheck = <int>{now.year};
    for (final m in moments) {
      yearsToCheck.add(m.createdAt.year);
    }
    for (final y in yearsToCheck) {
      final yearMoments = moments.where((m) => m.createdAt.year == y).toList();
      if (yearMoments.isEmpty) continue;
      final yearSummary = StreakService.calculate(
        yearMoments,
        DateTime(y, 12, 31),
      );
      if (yearSummary.longestStreak >= AnnualPaletteUnlockStatus.requiredDays) {
        updatedYears.add(y);
      }
    }

    if (updatedYears.length != value.unlockedAnnualYears.length ||
        !updatedYears.containsAll(value.unlockedAnnualYears)) {
      value = value.copyWith(unlockedAnnualYears: updatedYears);
      await _save();
    }
  }

  /// Calcula el estado de desbloqueo del tono exclusivo del año indicado.
  AnnualPaletteUnlockStatus statusForYear({
    required int year,
    required List<Moment> moments,
    required StreakSummary streak,
    required DateTime now,
  }) {
    final palette = RynkThemePalette.annualForYear(year);
    final yearMoments = moments.where((m) => m.createdAt.year == year).toList();
    final bestStreak = yearMoments.isEmpty
        ? 0
        : StreakService.calculate(yearMoments, DateTime(year, 12, 31))
            .longestStreak;

    final hasPermanentGift =
        streak.christmasGift.permanentHistory.any((a) => a.year == year);
    final hasActiveCustody = year == now.year &&
        streak.christmasGift.isInCustody &&
        !streak.christmasGift.isRevoked;
    final hasGift = hasPermanentGift || hasActiveCustody;

    final unlocked = value.unlockedAnnualYears.contains(year) ||
        bestStreak >= AnnualPaletteUnlockStatus.requiredDays ||
        hasGift;

    return AnnualPaletteUnlockStatus(
      palette: palette,
      unlocked: unlocked,
      bestStreakInYear: bestStreak,
      hasChristmasGift: hasGift,
    );
  }

  /// Lista de paletas actualmente desbloqueadas para el usuario (5 base + anuales desbloqueadas).
  List<RynkThemePalette> unlockedPalettes() {
    final annuals = value.unlockedAnnualYears.toList()..sort();
    return [
      ...RynkThemePalette.basePalettes,
      for (final y in annuals) RynkThemePalette.annualForYear(y),
    ];
  }
}
