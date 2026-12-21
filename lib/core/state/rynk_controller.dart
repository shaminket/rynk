import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/database/rynk_database.dart';
import '../../data/models/moment_model.dart';
import '../../data/models/time_capsule_model.dart';
import '../calendar/special_dates.dart';
import '../services/achievements_service.dart';
import '../services/app_update_service.dart';
import '../services/astronaut_prefs_service.dart';
import '../services/biometric_lock_service.dart';
import '../services/calendar_prefs_service.dart';
import '../services/dock_prefs_service.dart';
import '../services/feedback_service.dart';
import '../services/flashback_service.dart';
import '../services/home_widget_service.dart';
import '../services/notification_service.dart';
import '../services/ntp_service.dart';
import '../services/onboarding_service.dart';
import '../services/oxygen_tank_service.dart';
import '../services/spatial_reveal_service.dart';
import '../services/streak_service.dart';
import '../services/time_capsule_service.dart';
import '../services/wave_prefs_service.dart';
import '../services/weekly_mission_service.dart';
import '../theme/rynk_theme_palette.dart';

/// Estado global reactivo de Rynk.
class RynkController extends ChangeNotifier {
  static const String _showGalleryPhotoCountKey =
      'rynk_show_gallery_photo_count';

  static final math.Random _rng = math.Random();

  List<Moment> _moments = [];
  StreakSummary _streak = StreakService.calculate([], DateTime.now());
  DateTime _referenceNow = DateTime.now();
  SpecialDateEvent? _todayEvent;
  AstronautVisorConfig _visorConfig = const AstronautVisorConfig();
  DockSettings _dockSettings = const DockSettings();
  WaveIndicatorsSettings _waveSettings = const WaveIndicatorsSettings();
  FeedbackSettings _feedbackSettings = const FeedbackSettings();
  bool _biometricLockEnabled = false;
  int _spatialRevealDays = SpatialRevealService.defaultDurationDays;
  final RynkThemeProvider themeProvider = RynkThemeProvider();
  CalendarHeartColor _calendarHeartColor = CalendarHeartColor.moradoClasico;
  bool _showGalleryPhotoCount = true;
  bool _isLoading = true;
  int _lastReconciledCount = 0;
  int _momentSavedEventId = 0;

  OxygenTankState _oxygenTank = const OxygenTankState(
    tanksAvailable: 0,
    maxTanks: OxygenTankService.maxTanks,
    progressDays: 0,
    daysPerTank: OxygenTankService.daysPerTank,
    liveConsecutiveDays: 0,
    missionBoostDays: 0,
    savedDateKeys: {},
    isChristmasLockout: false,
  );

  AchievementsSnapshot _achievements = const AchievementsSnapshot(
    achievements: [],
    newlyUnlocked: [],
    thresholdInseparables: 10,
    thresholdDuoPerfecto: 100,
  );

  FlashbackMemory? _todayFlashback;

  WeeklyMissionState? _weeklyMission;

  WelcomeExperienceState _welcomeExperience = const WelcomeExperienceState(
    type: WelcomeExperienceType.none,
    currentVersion: OnboardingService.currentAppVersion,
  );

  TimeCapsuleStatus _timeCapsuleStatus = TimeCapsuleStatus(
    currentYear: DateTime.now().year,
    canWriteCurrentYear: false,
    canOpenPreviousYear: false,
  );

  /// Aviso pendiente para mostrar en el globo del astronauta (tanque salvó racha, logro o misión).
  String? _pendingAstronautBanner;

  /// Actualización remota detectada silenciosamente en `rynk.shaminket.com/version.json`.
  AppUpdateInfo? _availableUpdate;
  bool _updateDismissed = false;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  List<Moment> get moments => _moments;

  List<Moment> get sealedMoments =>
      _moments.where((m) => m.isSealed).toList(growable: false);

  List<Moment> get revealedMoments =>
      _moments.where((m) => !m.isSealed).toList(growable: false);

  Moment? findMomentById(String id) {
    for (final m in _moments) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// Elige un recuerdo 100% aleatorio ya revelado (excluye fotos selladas en Revelado Espacial).
  Moment? pickRandomRevealedMoment() {
    final pool = revealedMoments;
    if (pool.isEmpty) return null;
    return pool[_rng.nextInt(pool.length)];
  }

  int get totalPhotosCount =>
      _moments.fold<int>(0, (sum, m) => sum + m.allPhotoPaths.length);
  StreakSummary get streak => _streak;
  DateTime get referenceNow => _referenceNow;
  SpecialDateEvent? get todayEvent => _todayEvent;
  AstronautVisorConfig get visorConfig => _visorConfig;
  DockSettings get dockSettings => _dockSettings;
  WaveIndicatorsSettings get waveSettings => _waveSettings;
  FeedbackSettings get feedbackSettings => _feedbackSettings;
  bool get biometricLockEnabled => _biometricLockEnabled;
  int get spatialRevealDays => _spatialRevealDays;
  RynkBrandingSettings get branding => themeProvider.value;
  RynkThemePalette get appPalette => branding.appPalette;
  RynkThemePalette get heartFramePalette => branding.heartFramePalette;
  RynkThemePalette get cardStylePalette => branding.effectiveCardPalette;
  CalendarHeartColor get calendarHeartColor => _calendarHeartColor;
  bool get showGalleryPhotoCount => _showGalleryPhotoCount;
  bool get isLoading => _isLoading;
  int get lastReconciledCount => _lastReconciledCount;
  int get momentSavedEventId => _momentSavedEventId;
  bool get isAnniversaryMode => _todayEvent?.isAnniversaryMode == true;

  OxygenTankState get oxygenTank => _oxygenTank;
  AchievementsSnapshot get achievements => _achievements;
  FlashbackMemory? get todayFlashback => _todayFlashback;
  WeeklyMissionState? get weeklyMission => _weeklyMission;
  WelcomeExperienceState get welcomeExperience => _welcomeExperience;
  TimeCapsuleStatus get timeCapsuleStatus => _timeCapsuleStatus;
  String? get pendingAstronautBanner => _pendingAstronautBanner;
  AppUpdateInfo? get availableUpdate => _updateDismissed ? null : _availableUpdate;

  void dismissAvailableUpdate() {
    _updateDismissed = true;
    notifyListeners();
  }

  void registerAvailableUpdate(AppUpdateInfo info) {
    _availableUpdate = info;
    _updateDismissed = false;
    notifyListeners();
  }

  Future<void> completeWelcomeExperience() async {
    await OnboardingService.markCurrentVersionSeen();
    _welcomeExperience = const WelcomeExperienceState(
      type: WelcomeExperienceType.none,
      currentVersion: OnboardingService.currentAppVersion,
    );
    notifyListeners();
  }

  Future<TimeCapsule> sealTimeCapsule({
    required int year,
    required String initialLetter,
  }) async {
    final ntpCheck = await NtpService.validateCurrentTime();
    final sealed = await TimeCapsuleService.sealCapsule(
      year: year,
      initialLetter: initialLetter,
      sealedAt: ntpCheck.effectiveTime,
    );
    _timeCapsuleStatus = await TimeCapsuleService.evaluate(_referenceNow);
    notifyListeners();
    return sealed;
  }

  Future<TimeCapsule> openTimeCapsule({
    required TimeCapsule previousCapsule,
    required String yearEndSummary,
  }) async {
    final ntpCheck = await NtpService.validateCurrentTime();
    final opened = await TimeCapsuleService.openCapsuleWithSummary(
      previousCapsule: previousCapsule,
      yearEndSummary: yearEndSummary,
      openedAt: ntpCheck.effectiveTime,
    );
    _timeCapsuleStatus = await TimeCapsuleService.evaluate(_referenceNow);
    notifyListeners();
    return opened;
  }

  String? consumePendingAstronautBanner() {
    final msg = _pendingAstronautBanner;
    _pendingAstronautBanner = null;
    return msg;
  }

  void setPendingAstronautBanner(String message) {
    _pendingAstronautBanner = message;
    notifyListeners();
  }

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    await NotificationService.initialize();
    _visorConfig = await AstronautPrefsService.load();
    _dockSettings = await DockPrefsService.load();
    _waveSettings = await WavePrefsService.load();
    _feedbackSettings = await FeedbackService.load();
    _biometricLockEnabled = await BiometricLockService.isEnabled();
    _spatialRevealDays = await SpatialRevealService.getDurationDays();
    await themeProvider.load();
    await AchievementsService.ensureThresholds();
    _calendarHeartColor = await CalendarPrefsService.loadColor();
    final prefs = await SharedPreferences.getInstance();
    _showGalleryPhotoCount = prefs.getBool(_showGalleryPhotoCountKey) ?? true;
    await refresh(runNtpReconcile: true);
    _welcomeExperience = await OnboardingService.evaluate(
      hasExistingMoments: _moments.isNotEmpty,
    );
    notifyListeners();

    unawaited(_checkUpdatesSilently());

    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      final hasNet = results.any((r) => r != ConnectivityResult.none);
      if (hasNet) {
        reconcilePendingInBackground();
      }
    });
  }

  Future<void> _syncHomeWidgets() => HomeWidgetService.updateWidget(
        _streak,
        _referenceNow,
        isAnniversaryMode: isAnniversaryMode,
        visorConfig: _visorConfig,
        moments: _moments,
        oxygenTank: _oxygenTank,
        weeklyMission: _weeklyMission,
        calendarHeartColor: _calendarHeartColor,
      );

  void updateVisorConfig(AstronautVisorConfig config) {
    _visorConfig = config;
    notifyListeners();
    unawaited(_syncHomeWidgets());
  }

  Future<void> updateDockSettings(DockSettings settings) async {
    _dockSettings = settings;
    notifyListeners();
    await DockPrefsService.save(settings);
  }

  Future<void> updateWaveSettings(WaveIndicatorsSettings settings) async {
    _waveSettings = settings;
    notifyListeners();
    await WavePrefsService.save(settings);
  }

  Future<void> updateFeedbackSettings(FeedbackSettings settings) async {
    _feedbackSettings = settings;
    notifyListeners();
    await FeedbackService.save(settings);
  }

  Future<void> setBiometricLockEnabled(bool enabled) async {
    _biometricLockEnabled = enabled;
    notifyListeners();
    await BiometricLockService.setEnabled(enabled);
  }

  Future<void> setSpatialRevealDays(int days) async {
    final clamped = days.clamp(
      SpatialRevealService.minDurationDays,
      SpatialRevealService.maxDurationDays,
    );
    _spatialRevealDays = clamped;
    notifyListeners();
    await SpatialRevealService.setDurationDays(clamped);
  }

  Future<void> setAppTheme(String paletteId) async {
    await themeProvider.setAppTheme(paletteId);
    notifyListeners();
  }

  Future<void> setHeartFrameTheme(String paletteId) async {
    await themeProvider.setHeartFrameTheme(paletteId);
    notifyListeners();
  }

  Future<void> setCardStyleTheme(String? paletteId) async {
    await themeProvider.setCardStyleTheme(paletteId);
    notifyListeners();
  }

  AnnualPaletteUnlockStatus currentYearAnnualStatus() {
    return themeProvider.statusForYear(
      year: _referenceNow.year,
      moments: _moments,
      streak: _streak,
      now: _referenceNow,
    );
  }

  Future<void> updateCalendarHeartColor(CalendarHeartColor color) async {
    _calendarHeartColor = color;
    notifyListeners();
    await CalendarPrefsService.saveColor(color);
    await _syncHomeWidgets();
  }

  Future<void> setShowGalleryPhotoCount(bool show) async {
    _showGalleryPhotoCount = show;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showGalleryPhotoCountKey, show);
  }

  Future<void> refresh({bool runNtpReconcile = false}) async {
    if (runNtpReconcile) {
      final ntpCheck = await NtpService.validateCurrentTime();
      _referenceNow = ntpCheck.effectiveTime;
      _lastReconciledCount = await NtpService.reconcilePendingMoments();
    } else {
      _referenceNow = DateTime.now();
    }

    _moments = await RynkDatabase.instance.getAllMoments();
    _todayEvent = SpecialDatesCalendar.forDate(_referenceNow);

    // 1. Misión Semanal (si se completó justo ahora, suma +3 días al Tanque de Oxígeno)
    _weeklyMission = await WeeklyMissionService.evaluate(
      moments: _moments,
      now: _referenceNow,
    );

    // 2. Tanque de Oxígeno (sincroniza tanques ganados y consumo automático fuera de 25-31 dic)
    _oxygenTank = await OxygenTankService.sync(
      moments: _moments,
      now: _referenceNow,
    );

    // 3. Racha con soporte de días salvados por Tanque de Oxígeno
    _streak = StreakService.calculate(
      _moments,
      _referenceNow,
      shieldSavedDateKeys: _oxygenTank.savedDateKeys,
    );

    // 4. Paletas exclusivas anuales
    await themeProvider.syncAnnualUnlocks(
      moments: _moments,
      streak: _streak,
      now: _referenceNow,
    );

    // 5. Logros secretos (con umbrales aleatorios persistidos)
    _achievements = await AchievementsService.evaluate(
      moments: _moments,
      now: _referenceNow,
    );

    // 6. Flashback "Un día como hoy"
    _todayFlashback = FlashbackService.findTodayFlashback(
      moments: _moments,
      now: _referenceNow,
    );

    // 6B. Cápsula del Tiempo Anual (validada por hora NTP)
    _timeCapsuleStatus = await TimeCapsuleService.evaluate(_referenceNow);

    // 7. Aviso prioritario para el globo del astronauta + háptica/sonido si hubo logro o misión
    if (_achievements.newlyUnlocked.isNotEmpty) {
      _pendingAstronautBanner = _achievements.newlyUnlocked.first.astronautQuote;
      FeedbackService.playAchievementUnlocked();
    } else if (_weeklyMission?.justCompleted == true) {
      _pendingAstronautBanner =
          '¡Misión semanal cumplida! +3 días a tu Tanque de Oxígeno y estela cósmica activa ✦';
      FeedbackService.playAchievementUnlocked();
    } else if (_oxygenTank.justSavedDateKey != null) {
      _pendingAstronautBanner =
          '¡Uf, por poco! Tu Tanque de Oxígeno se activó solo y salvó tu racha de ayer ✦';
    }

    _isLoading = false;
    notifyListeners();

    await _syncHomeWidgets();
    await NotificationService.syncScheduledNotifications(
      todayLogged: _streak.todayLogged,
      sealedMoments: sealedMoments,
    );
  }

  Future<void> _checkUpdatesSilently() async {
    final result = await AppUpdateService.checkForUpdates();
    if (result.status == UpdateCheckStatus.updateAvailable && result.info != null) {
      _availableUpdate = result.info;
      _updateDismissed = false;
      FeedbackService.playAchievementUnlocked();
      notifyListeners();
    }
  }

  Future<int> reconcilePendingInBackground() async {
    final reconciled = await NtpService.reconcilePendingMoments();
    if (reconciled > 0) {
      await refresh(runNtpReconcile: false);
    }
    return reconciled;
  }

  Future<void> saveMoment(Moment moment) async {
    await RynkDatabase.instance.insertMoment(moment);
    _momentSavedEventId++;
    await refresh(runNtpReconcile: false);
  }

  /// Rompe el sello de Revelado Espacial de un momento de forma permanente.
  Future<void> unsealMoment(String id) async {
    await RynkDatabase.instance.unsealMoment(id);
    await refresh(runNtpReconcile: false);
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    themeProvider.dispose();
    super.dispose();
  }
}
