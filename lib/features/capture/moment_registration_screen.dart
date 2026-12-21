import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import 'dart:math' as math;

import '../../core/calendar/special_dates.dart';
import '../../core/copy/sarcastic_copy.dart';
import '../../core/copy/solo_roasts.dart';
import '../../core/filters/rynk_filters.dart';
import '../../core/models/space_weather.dart';
import '../../core/services/astronaut_prefs_service.dart';
import '../../core/services/audio_storage_service.dart';
import '../../core/services/contacts_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/services/image_storage_service.dart';
import '../../core/services/location_service.dart';
import '../../core/services/ntp_service.dart';
import '../../core/services/spatial_reveal_service.dart';
import '../../core/services/streak_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../data/models/moment_model.dart';
import '../../shared/widgets/ambient_audio_widgets.dart';
import '../../shared/widgets/constellation_backdrop.dart';
import '../../shared/widgets/rynk_heart.dart';
import '../astronaut/astronaut_avatar_widget.dart';
import 'rynk_camera_screen.dart';

enum _IntroPhase {
  fullScreenPhoto,
  galleryHeartPreview,
  wizard,
}

/// Flujo guiado, ergonómico y con escalado completo (vertical y horizontal) tras tomar o elegir una foto:
/// - Todos los elementos (astronauta, globo de diálogo, títulos, campos, chips y botones) escalan
///   proporcionalmente al tamaño de pantalla sin dejar espacio muerto.
/// - Vertical: Astronauta grande arriba con su globo de diálogo, controles amplios abajo.
/// - Horizontal: Astronauta alterna lados paso a paso y botones quedan al alcance de los pulgares.
class MomentRegistrationScreen extends StatefulWidget {
  const MomentRegistrationScreen({
    super.key,
    required this.controller,
    required this.sourcePhotoPath,
    required this.isLiveMoment,
    required this.filterId,
    required this.cropOffsetX,
    required this.cropOffsetY,
    required this.cropScale,
  });

  final RynkController controller;
  final String sourcePhotoPath;
  final bool isLiveMoment;
  final String filterId;
  final double cropOffsetX;
  final double cropOffsetY;
  final double cropScale;

  @override
  State<MomentRegistrationScreen> createState() =>
      _MomentRegistrationScreenState();
}

class _MomentRegistrationScreenState extends State<MomentRegistrationScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _astronautSparkPrompts = [
    '¿Qué fue lo más random que pasó hoy?',
    '¿Qué detalle de este momento no quieres olvidar?',
    '¿Qué canción describiría exactamente este instante?',
    '¿Qué sonido o aroma está acompañando esta escena?',
    'Si le contaras esto a tu yo de dentro de 5 años, ¿qué le dirías?',
    '¿Quién o qué te sacó la mejor sonrisa hoy?',
    '¿Qué pensabas justo un segundo antes de tomar esta foto?',
    '¿Qué pequeña victoria escondida tuvo este día?',
    'Si este momento fuera un capítulo, ¿cómo se llamaría?',
    '¿Qué te sorprendió hoy aunque no lo esperabas?',
  ];

  static final math.Random _rng = math.Random();

  final _locationController = TextEditingController();
  final _storyController = TextEditingController();
  final _storyFocusNode = FocusNode();

  _IntroPhase _phase = _IntroPhase.fullScreenPhoto;
  int _step = 0; // 0: Con quién, 1: Dónde, 2: Historia, 3: ¿Más fotos?
  Timer? _phaseTimer1;
  Timer? _phaseTimer2;

  bool _isSolo = false;
  String? _soloRoast;
  final List<TaggedPerson> _companions = [];

  bool _locationInputRevealed = false;
  bool _gpsUsed = false;
  List<LocationResult> _nominatimResults = [];
  double? _latitude;
  double? _longitude;
  bool _loadingGps = false;
  bool _searchingNominatim = false;

  String? _activeSparkPrompt;
  SpaceWeather? _selectedMood;

  final List<String> _extraSourcePhotos = [];
  String? _recordedAudioTempPath;
  bool _audioSavedPermanently = false;
  bool _isSaving = false;
  String? _noMorePhotosReaction;

  late final String _step0Prompt;
  late final String _step1Prompt;
  late final String _step1GpsPrompt;
  late final String _step2Prompt;
  late final String _step3Prompt;

  late final AnimationController _radarCtrl;

  @override
  void initState() {
    super.initState();
    _step0Prompt = SarcasticCopy.pickRandom(SarcasticCopy.wizardCompanionPrompts);
    _step1Prompt = SarcasticCopy.pickRandom(SarcasticCopy.wizardLocationPrompts);
    _step1GpsPrompt =
        SarcasticCopy.pickRandom(SarcasticCopy.wizardGpsFoundPrompts);
    _step2Prompt = SarcasticCopy.pickRandom(SarcasticCopy.wizardStoryPrompts);
    _step3Prompt =
        SarcasticCopy.pickRandom(SarcasticCopy.wizardMorePhotosPrompts);

    _radarCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();

    _phaseTimer1 = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted || _phase != _IntroPhase.fullScreenPhoto) return;
      setState(() => _phase = _IntroPhase.galleryHeartPreview);
      _phaseTimer2 = Timer(const Duration(milliseconds: 1200), () {
        if (!mounted || _phase != _IntroPhase.galleryHeartPreview) return;
        setState(() => _phase = _IntroPhase.wizard);
      });
    });
  }

  void _skipIntroToWizard() {
    _phaseTimer1?.cancel();
    _phaseTimer2?.cancel();
    setState(() => _phase = _IntroPhase.wizard);
  }

  @override
  void dispose() {
    _phaseTimer1?.cancel();
    _phaseTimer2?.cancel();
    _radarCtrl.dispose();
    _locationController.dispose();
    _storyController.dispose();
    _storyFocusNode.dispose();
    if (!_audioSavedPermanently && _recordedAudioTempPath != null) {
      AudioStorageService.deleteFileIfExists(_recordedAudioTempPath);
    }
    super.dispose();
  }

  void _handleBackNavigation() {
    if (_isSaving) return;
    if (_phase != _IntroPhase.wizard) {
      Navigator.of(context).pop();
      return;
    }
    if (_step > 0) {
      setState(() {
        _step--;
        _noMorePhotosReaction = null;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  void _selectSolo() {
    setState(() {
      _isSolo = true;
      _companions.clear();
      _soloRoast ??= SoloRoastGenerator.randomRoast();
    });
  }

  Future<void> _pickExistingContacts() async {
    try {
      final contacts = await ContactsService.loadDeviceContacts();
      if (!mounted) return;

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: RynkColors.obsidian,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (ctx) => _ContactsPickerSheet(
          contacts: contacts,
          alreadySelected: _companions,
          onSelect: (person) {
            if (!_companions.any((c) => c.name == person.name)) {
              setState(() {
                _isSolo = false;
                _soloRoast = null;
                _companions.add(person);
              });
            }
          },
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  Future<void> _addNewFriendDialog() async {
    final firstNameCtrl = TextEditingController();
    final lastNameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();

    final created = await showDialog<TaggedPerson>(
      context: context,
      builder: (ctx) {
        bool saving = false;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: RynkColors.surfaceCard,
            title: const Text('Agregar nueva amistad'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Se guardará directo en tu libreta de contactos (sincronizada con tu cuenta de Google).',
                    style: TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: firstNameCtrl,
                    decoration: const InputDecoration(labelText: 'Nombre *'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: lastNameCtrl,
                    decoration: const InputDecoration(labelText: 'Apellido'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Teléfono'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Correo'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (firstNameCtrl.text.trim().isEmpty) return;
                        setDialogState(() => saving = true);
                        try {
                          final person = await ContactsService.createNewFriend(
                            firstName: firstNameCtrl.text,
                            lastName: lastNameCtrl.text,
                            phone: phoneCtrl.text,
                            email: emailCtrl.text,
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop(person);
                        } catch (e) {
                          setDialogState(() => saving = false);
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('$e')),
                            );
                          }
                        }
                      },
                child: Text(saving ? 'Guardando...' : 'Guardar y etiquetar'),
              ),
            ],
          ),
        );
      },
    );

    if (created != null && mounted) {
      setState(() {
        _isSolo = false;
        _soloRoast = null;
        _companions.add(created);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${created.name} se guardó en tus contactos ✦'),
        ),
      );
    }
  }

  void _showInviteSheet(TaggedPerson? person) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: RynkColors.obsidian,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                person != null
                    ? 'Invitar a ${person.name} a Rynk'
                    : 'Invitar amistades a Rynk',
                style: const TextStyle(
                  color: RynkColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(
                  Icons.chat_rounded,
                  color: RynkColors.lavenderSoft,
                ),
                title: const Text('WhatsApp'),
                subtitle: const Text('Enviar invitación directa por WhatsApp'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  ContactsService.inviteViaWhatsApp(person);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: RynkColors.lavenderSoft,
                ),
                title: const Text('Instagram / Otras apps'),
                subtitle: const Text('Abrir menú de compartir del teléfono'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  ContactsService.inviteViaSystemShare(person);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.sms_outlined,
                  color: RynkColors.lavenderSoft,
                ),
                title: const Text('SMS'),
                subtitle: const Text('Enviar mensaje de texto tradicional'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  ContactsService.inviteViaSms(person);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _fetchGpsLocation() async {
    setState(() {
      _loadingGps = true;
      _gpsUsed = true;
      _locationInputRevealed = true;
      _nominatimResults = [];
    });
    try {
      final result = await LocationService.getCurrentLocation();
      if (!mounted) return;
      setState(() {
        _locationController.text = result.displayName;
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingGps = false);
    }
  }

  Future<void> _searchNominatim() async {
    final query = _locationController.text.trim();
    if (query.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Escribe al menos 3 letras para buscar en OpenStreetMap.'),
        ),
      );
      return;
    }

    setState(() => _searchingNominatim = true);
    try {
      final results = await LocationService.searchAddressNominatim(query);
      if (!mounted) return;
      setState(() => _nominatimResults = results);
      if (results.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Sin resultados en Nominatim; puedes dejar el texto manual.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error al buscar dirección: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _searchingNominatim = false);
    }
  }

  Future<void> _addExtraPhotoFromGallery() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    setState(() {
      _noMorePhotosReaction = null;
      _extraSourcePhotos.add(picked.path);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isLiveMoment
              ? 'Foto agregada desde galería · tu insignia "Momento en vivo" sigue intacta ✦'
              : 'Foto agregada a tu aventura ✦',
        ),
      ),
    );
  }

  Future<void> _addExtraPhotoWithRynkCamera() async {
    final newPath = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => RynkCameraScreen(
          controller: widget.controller,
          returnPhotoOnly: true,
        ),
      ),
    );
    if (newPath == null || !mounted) return;
    setState(() {
      _noMorePhotosReaction = null;
      _extraSourcePhotos.add(newPath);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Foto tomada con Rynk agregada a tu aventura ✦'),
      ),
    );
  }

  void _goNextStep() {
    if (_step == 0) {
      if (!_isSolo && _companions.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Elige "Estoy solo" o etiqueta al menos una persona para continuar.',
            ),
          ),
        );
        return;
      }
      setState(() => _step = 1);
      return;
    }

    if (_step == 1) {
      if (_locationController.text.trim().isEmpty) {
        if (!_locationInputRevealed) {
          setState(() => _locationInputRevealed = true);
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Dime dónde estás ("Aquí mismo" o escribe un lugar).'),
          ),
        );
        return;
      }
      setState(() => _step = 2);
      return;
    }

    if (_step == 2) {
      if (_storyController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Narra la historia del momento antes de seguir ✦'),
          ),
        );
        return;
      }
      setState(() => _step = 3);
    }
  }

  Future<void> _onTapNoMorePhotosAndSave() async {
    if (_isSaving) return;
    if (_extraSourcePhotos.isEmpty) {
      setState(() {
        _noMorePhotosReaction = SarcasticCopy.pickRandom(
          SarcasticCopy.wizardNoMorePhotosReactions,
        );
      });
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (!mounted) return;
    }
    await _saveMoment();
  }

  Future<void> _saveMoment() async {
    final location = _locationController.text.trim();
    final story = _storyController.text.trim();

    if (location.isEmpty || story.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa ubicación e historia antes de guardar.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final ntpResult = await NtpService.validateCurrentTime();
      if (ntpResult.isTampered) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: RynkColors.surfaceCard,
            title: const Row(
              children: [
                Icon(
                  Icons.history_toggle_off_rounded,
                  color: RynkColors.dangerMuted,
                ),
                SizedBox(width: 8),
                Expanded(child: Text('¡Trampa detectada!')),
              ],
            ),
            content: Text(
              SarcasticCopy.antiCheatMessage(ntpResult.driftMinutes),
              style: const TextStyle(
                color: RynkColors.textSecondary,
                height: 1.45,
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Ya entendí, arreglaré mi reloj'),
              ),
            ],
          ),
        );
        return;
      }

      final momentId = const Uuid().v4();
      final savedPhotoPath = await ImageStorageService.saveCompressedFullPhoto(
        sourcePath: widget.sourcePhotoPath,
        momentId: momentId,
      );

      final savedExtras = <String>[];
      for (int i = 0; i < _extraSourcePhotos.length; i++) {
        final extraSaved = await ImageStorageService.saveCompressedFullPhoto(
          sourcePath: _extraSourcePhotos[i],
          momentId: '${momentId}_extra_$i',
        );
        savedExtras.add(extraSaved);
      }

      String? savedAudioPath;
      if (_recordedAudioTempPath != null) {
        savedAudioPath = await AudioStorageService.saveAmbientAudio(
          tempPath: _recordedAudioTempPath!,
          momentId: momentId,
        );
        _audioSavedPermanently = true;
      }

      final effectiveNow = ntpResult.effectiveTime;
      final special = SpecialDatesCalendar.forDate(effectiveNow);

      final enteredSpatialReveal = await SpatialRevealService.consumeSurpriseRoll();
      final unlockAt = enteredSpatialReveal
          ? await SpatialRevealService.computeUnlockDate(effectiveNow)
          : null;

      final moment = Moment(
        id: momentId,
        photoPath: savedPhotoPath,
        extraPhotoPaths: savedExtras,
        isSolo: _isSolo,
        cropOffsetX: widget.cropOffsetX,
        cropOffsetY: widget.cropOffsetY,
        cropScale: widget.cropScale,
        isLiveMoment: widget.isLiveMoment,
        filterId: widget.filterId,
        companions: List.unmodifiable(_companions),
        locationName: location,
        latitude: _latitude,
        longitude: _longitude,
        story: story,
        createdAt: effectiveNow,
        dateKey: StreakService.formatDateKey(effectiveNow),
        verificationStatus: ntpResult.isVerified
            ? VerificationStatus.verified
            : VerificationStatus.pendingVerification,
        specialDateId: special?.id,
        ntpVerifiedAt: ntpResult.isVerified ? effectiveNow : null,
        audioPath: savedAudioPath,
        isSealed: enteredSpatialReveal,
        unlockAt: unlockAt,
        moodWeather: _selectedMood?.id,
      );

      await widget.controller.saveMoment(moment);

      if (!mounted) return;
      if (enteredSpatialReveal && unlockAt != null) {
        final remainText =
            SpatialRevealService.formatRemaining(unlockAt, effectiveNow);
        FeedbackService.playAchievementUnlocked();
        widget.controller.setPendingAstronautBanner(
          '¡Sorpresa orbital! Sellé tu última foto en Revelado Espacial ($remainText) ✦',
        );
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: RynkColors.surfaceCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(
                color: RynkColors.electricBlue.withValues(alpha: 0.72),
              ),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  color: RynkColors.electricBlue,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '¡Revelado Espacial Sorpresa!',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AstronautAvatarWidget(
                  mood: AstronautMood.celebrando,
                  visorConfig: widget.controller.visorConfig,
                  size: 108,
                  enableFloatAnimation: false,
                ),
                const SizedBox(height: 12),
                Text(
                  'Esta foto entró automáticamente en Revelado Espacial y quedó sellada bajo niebla cósmica. $remainText.\n\nTe avisaré con una notificación en cuanto esté lista para romperse ✦',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: RynkColors.textSecondary,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
              ],
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('¡Me encanta la sorpresa!'),
              ),
            ],
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              ntpResult.isVerified
                  ? 'Aventura sellada para siempre en tu galería de corazones ✦'
                  : 'Guardado sin conexión como "Pendiente de verificación". Tu racha se validará al recuperar internet.',
            ),
          ),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo guardar el momento: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  bool get _astronautOnLeftInLandscape {
    switch (_step) {
      case 0:
        return true;
      case 1:
        return _gpsUsed;
      case 2:
        return !_gpsUsed;
      default:
        return _gpsUsed;
    }
  }

  AstronautMood get _currentWizardMood {
    switch (_step) {
      case 0:
        return _isSolo ? AstronautMood.juzgando : AstronautMood.normal;
      case 1:
        return _gpsUsed ? AstronautMood.celebrando : AstronautMood.normal;
      case 2:
        return AstronautMood.normal;
      default:
        if (_noMorePhotosReaction != null) return AstronautMood.juzgando;
        return _extraSourcePhotos.isNotEmpty
            ? AstronautMood.celebrando
            : AstronautMood.normal;
    }
  }

  String get _currentSpeechBubbleText {
    switch (_step) {
      case 0:
        if (_isSolo && _soloRoast != null) return _soloRoast!;
        if (_companions.isNotEmpty) {
          return '¡Excelente compañía! ${_companions.map((c) => c.name).join(', ')} ya quedan en tu historia ✦';
        }
        return _step0Prompt;
      case 1:
        if (_loadingGps) return 'Escaneando coordenadas espaciales... 📡';
        if (_gpsUsed) return _step1GpsPrompt;
        return _step1Prompt;
      case 2:
        if (_activeSparkPrompt != null) return _activeSparkPrompt!;
        return _step2Prompt;
      default:
        if (_noMorePhotosReaction != null) return _noMorePhotosReaction!;
        if (_extraSourcePhotos.isNotEmpty) {
          return '¡Eso! Ya llevas ${_extraSourcePhotos.length + 1} fotos en esta aventura. ¿Alguna más o sellamos el recuerdo?';
        }
        return _step3Prompt;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackNavigation();
        }
      },
      child: Scaffold(
        backgroundColor: RynkColors.pitchBlack,
        body: ConstellationBackdrop(
          specialEvent: widget.controller.todayEvent,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 560),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.0).animate(animation),
                child: child,
              ),
            ),
            child: switch (_phase) {
              _IntroPhase.fullScreenPhoto => _buildFullScreenReveal(),
              _IntroPhase.galleryHeartPreview => _buildGalleryHeartPreview(),
              _IntroPhase.wizard => _buildStepWizard(),
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFullScreenReveal() {
    final filter = RynkFilters.byId(widget.filterId);
    return GestureDetector(
      key: const ValueKey('phase_fullscreen'),
      onTap: _skipIntroToWizard,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColorFiltered(
            colorFilter: filter.colorFilter,
            child: Image.file(
              File(widget.sourcePhotoPath),
              fit: BoxFit.cover,
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  RynkColors.pitchBlack.withValues(alpha: 0.45),
                  Colors.transparent,
                  RynkColors.pitchBlack.withValues(alpha: 0.78),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 42),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: RynkColors.obsidian.withValues(alpha: 0.86),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: RynkColors.purpleBright),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const MetallicPurpleHeart(size: 18),
                      const SizedBox(width: 8),
                      Text(
                        widget.isLiveMoment
                            ? 'Momento en vivo capturado'
                            : 'Foto lista para tu galería',
                        style: const TextStyle(
                          color: RynkColors.lavenderSoft,
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGalleryHeartPreview() {
    return GestureDetector(
      key: const ValueKey('phase_gallery_preview'),
      onTap: _skipIntroToWizard,
      child: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'VISTA PREVIA EN TU GALERÍA',
                style: TextStyle(
                  color: RynkColors.lavenderGlow,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.8,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: 320,
                height: 300,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      left: 6,
                      top: 8,
                      child: SizedBox(
                        width: 100,
                        height: 100,
                        child: CustomPaint(
                          painter: RynkHeartBorderPainter(
                            borderColor:
                                RynkColors.purpleDeep.withValues(alpha: 0.7),
                            strokeWidth: 1.6,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 6,
                      bottom: 8,
                      child: SizedBox(
                        width: 100,
                        height: 100,
                        child: CustomPaint(
                          painter: RynkHeartBorderPainter(
                            borderColor:
                                RynkColors.purpleDeep.withValues(alpha: 0.7),
                            strokeWidth: 1.6,
                          ),
                        ),
                      ),
                    ),
                    RynkHeartPhoto(
                      photoPath: widget.sourcePhotoPath,
                      size: 240,
                      cropOffsetX: widget.cropOffsetX,
                      cropOffsetY: widget.cropOffsetY,
                      cropScale: widget.cropScale,
                      filterId: widget.filterId,
                      isLiveMoment: widget.isLiveMoment,
                      strokeWidth: 3.0,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Así lucirá tu nuevo corazón',
                    style: TextStyle(
                      color: RynkColors.textPrimary,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(width: 8),
                  MetallicPurpleHeart(size: 20),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Tu astronauta tiene algunas preguntas...',
                style: TextStyle(
                  color: RynkColors.textMuted,
                  fontSize: 13.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Fase 3: Asistente escalado a pantalla completa (vertical y horizontal, cero espacio muerto).
  Widget _buildStepWizard() {
    return SafeArea(
      key: const ValueKey('phase_wizard'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isLandscape =
              constraints.maxWidth > constraints.maxHeight &&
                  constraints.maxWidth >= 640;
          final isLargeScreen = constraints.maxWidth >= 600;
          final scale = isLargeScreen ? 1.18 : 1.04;

          final stepContent = AnimatedSwitcher(
            duration: const Duration(milliseconds: 340),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: KeyedSubtree(
              key: ValueKey('wizard_step_$_step'),
              child: switch (_step) {
                0 => _buildStepCompanions(scale: scale),
                1 => _buildStepLocation(scale: scale),
                2 => _buildStepStory(scale: scale),
                _ => _buildStepMorePhotos(scale: scale),
              },
            ),
          );

          final astronautPanel = _buildDynamicAstronautPanel(
            isLandscape: isLandscape,
            maxWidth: constraints.maxWidth,
            maxHeight: constraints.maxHeight,
            scale: scale,
          );

          return Column(
            children: [
              // Barra superior amplia con progreso + miniatura del corazón
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 18, 6),
                child: Row(
                  children: [
                    IconButton(
                      iconSize: 28,
                      onPressed: _isSaving ? null : _handleBackNavigation,
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: (_step + 1) / 4,
                          minHeight: 8,
                          backgroundColor: RynkColors.surfaceCard,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            RynkColors.purpleBright,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${_step + 1}/4',
                      style: const TextStyle(
                        color: RynkColors.lavenderGlow,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(width: 12),
                    RynkHeartPhoto(
                      photoPath: widget.sourcePhotoPath,
                      size: 48,
                      cropOffsetX: widget.cropOffsetX,
                      cropOffsetY: widget.cropOffsetY,
                      cropScale: widget.cropScale,
                      filterId: widget.filterId,
                      isLiveMoment: widget.isLiveMoment,
                      strokeWidth: 1.8,
                    ),
                  ],
                ),
              ),

              // Cuerpo principal aprovechando TODO el ancho y alto disponible
              Expanded(
                child: isLandscape
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 26,
                          vertical: 8,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: _astronautOnLeftInLandscape
                              ? [
                                  Expanded(flex: 5, child: astronautPanel),
                                  const SizedBox(width: 28),
                                  Expanded(
                                    flex: 7,
                                    child: SingleChildScrollView(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      child: stepContent,
                                    ),
                                  ),
                                ]
                              : [
                                  Expanded(
                                    flex: 7,
                                    child: SingleChildScrollView(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      child: stepContent,
                                    ),
                                  ),
                                  const SizedBox(width: 28),
                                  Expanded(flex: 5, child: astronautPanel),
                                ],
                        ),
                      )
                    : LayoutBuilder(
                        builder: (ctx, bodyBox) => SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: bodyBox.maxHeight - 24,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                astronautPanel,
                                const SizedBox(height: 18),
                                stepContent,
                              ],
                            ),
                          ),
                        ),
                      ),
              ),

              // Barra ergonómica de acción inferior grande y cómoda
              if (_step < 3)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    isLandscape ? 28 : 20,
                    8,
                    isLandscape ? 28 : 20,
                    18,
                  ),
                  child: isLandscape
                      ? Row(
                          children: [
                            if (_step > 0)
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 16,
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                onPressed: _handleBackNavigation,
                                icon: const Icon(Icons.arrow_back_rounded),
                                label: const Text('Paso anterior'),
                              )
                            else
                              const SizedBox.shrink(),
                            const Spacer(),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 28,
                                  vertical: 16,
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              onPressed: _goNextStep,
                              icon: const Icon(Icons.arrow_forward_rounded),
                              label: Text(_nextButtonLabel),
                            ),
                          ],
                        )
                      : SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 18,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: _goNextStep,
                            icon: const Icon(Icons.arrow_forward_rounded),
                            label: Text(_nextButtonLabel),
                          ),
                        ),
                ),
            ],
          );
        },
      ),
    );
  }

  String get _nextButtonLabel {
    if (_step == 0) return 'Siguiente: ¿Dónde estás?';
    if (_step == 1) {
      return _locationInputRevealed
          ? 'Siguiente: Narra la historia'
          : 'Responder ¿dónde estoy?';
    }
    return 'Siguiente: ¿Tienes más fotos?';
  }

  /// Panel del Astronauta grande y proporcional con globo de diálogo amplio.
  Widget _buildDynamicAstronautPanel({
    required bool isLandscape,
    required double maxWidth,
    required double maxHeight,
    required double scale,
  }) {
    final showRadar = _step == 1 && (_loadingGps || _gpsUsed);
    final astronautSize = isLandscape
        ? (maxHeight * 0.52).clamp(190.0, 310.0)
        : (maxWidth * 0.42).clamp(155.0, 230.0);

    final astronautVisual = SizedBox(
      width: astronautSize + (showRadar ? 40 : 0),
      height: astronautSize + (showRadar ? 24 : 0),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (showRadar)
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _radarCtrl,
                builder: (_, __) => CustomPaint(
                  painter: _PurpleRadarWavesPainter(
                    progress: _radarCtrl.value,
                    isScanning: _loadingGps,
                  ),
                ),
              ),
            ),
          AstronautAvatarWidget(
            mood: _currentWizardMood,
            visorConfig: widget.controller.visorConfig,
            size: astronautSize,
            enableFloatAnimation: true,
          ),
        ],
      ),
    );

    final isSparkInsertable = _step == 2 && _activeSparkPrompt != null;
    final speechBubble = AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      child: GestureDetector(
        key: ValueKey(_currentSpeechBubbleText),
        onTap: isSparkInsertable ? _insertActiveSparkIntoStory : null,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: 18 * scale,
            vertical: 14 * scale,
          ),
          decoration: BoxDecoration(
            gradient: RynkColors.purpleCardGradient,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: (isSparkInsertable
                      ? RynkColors.electricBlue
                      : RynkColors.purpleBright)
                  .withValues(alpha: 0.9),
              width: isSparkInsertable ? 1.9 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: (isSparkInsertable
                        ? RynkColors.electricBlue
                        : RynkColors.purplePrimary)
                    .withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _currentSpeechBubbleText,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: RynkColors.lavenderSoft,
                  fontSize: (15.5 * scale).clamp(15.0, 19.0),
                  fontWeight: FontWeight.w800,
                  height: 1.38,
                ),
              ),
              if (isSparkInsertable) ...[
                const SizedBox(height: 6),
                const Text(
                  'Toca esta pregunta para insertarla en tu historia ✦',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: RynkColors.electricBlue,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (isLandscape) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          speechBubble,
          const SizedBox(height: 14),
          astronautVisual,
        ],
      );
    }

    // En vertical: Astronauta grande centrado arriba + globo de diálogo amplio debajo
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        astronautVisual,
        const SizedBox(height: 10),
        speechBubble,
      ],
    );
  }

  /// Paso 1: ¿Con quién estás? con botones y chips grandes.
  Widget _buildStepCompanions({required double scale}) {
    final titleSize = (27 * scale).clamp(26.0, 34.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '¿Con quién estás?',
          style: TextStyle(
            color: RynkColors.textPrimary,
            fontSize: titleSize,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 16),

        InkWell(
          onTap: _selectSolo,
          borderRadius: BorderRadius.circular(22),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            width: double.infinity,
            padding: EdgeInsets.all(18 * scale),
            decoration: BoxDecoration(
              color: _isSolo
                  ? RynkColors.purplePrimary.withValues(alpha: 0.28)
                  : RynkColors.surfaceCard,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _isSolo
                    ? RynkColors.purpleBright
                    : RynkColors.borderSubtle,
                width: _isSolo ? 2.0 : 1.2,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _isSolo
                      ? Icons.person_rounded
                      : Icons.person_outline_rounded,
                  color: RynkColors.lavenderSoft,
                  size: 30,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Estoy solo',
                        style: TextStyle(
                          color: RynkColors.textPrimary,
                          fontSize: (18 * scale).clamp(17.5, 22.0),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Plan individual (mira lo que te responde tu astronauta)',
                        style: TextStyle(
                          color: RynkColors.textSecondary,
                          fontSize: (13.5 * scale).clamp(13.0, 15.5),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_isSolo)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: RynkColors.lavenderSoft,
                    size: 28,
                  ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onPressed: _pickExistingContacts,
              icon: const Icon(Icons.contacts_rounded, size: 21),
              label: const Text('Etiquetar contacto'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onPressed: _addNewFriendDialog,
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 21),
              label: const Text('Agregar nueva amistad'),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onPressed: () => _showInviteSheet(
                _companions.isNotEmpty ? _companions.last : null,
              ),
              icon: const Icon(Icons.send_rounded, size: 20),
              label: const Text('Invitar a Rynk'),
            ),
          ],
        ),

        if (_companions.isNotEmpty) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _companions
                .map(
                  (c) => InputChip(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    backgroundColor: RynkColors.surfaceElevated,
                    side: const BorderSide(color: RynkColors.purpleBright),
                    label: Text(
                      c.name,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => _showInviteSheet(c),
                    onDeleted: () => setState(() => _companions.remove(c)),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }

  /// Paso 2: ¿Dónde estás? escalado y con GPS "Aquí mismo".
  Widget _buildStepLocation({required double scale}) {
    final titleSize = (27 * scale).clamp(26.0, 34.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '¿Dónde estás?',
          style: TextStyle(
            color: RynkColors.textPrimary,
            fontSize: titleSize,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 16),

        AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          child: !_locationInputRevealed
              ? Container(
                  key: const ValueKey('location_cta'),
                  width: double.infinity,
                  padding: EdgeInsets.all(24 * scale),
                  decoration: BoxDecoration(
                    gradient: RynkColors.purpleCardGradient,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: RynkColors.purpleBright.withValues(alpha: 0.75),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.place_rounded,
                        size: 52,
                        color: RynkColors.lavenderSoft,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '¿Listo para ubicar tu corazón?',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: RynkColors.textPrimary,
                          fontSize: (19 * scale).clamp(18.0, 23.0),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 16,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: _loadingGps ? null : _fetchGpsLocation,
                            icon: const Icon(Icons.my_location_rounded),
                            label: const Text('Aquí mismo (GPS)'),
                          ),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 16,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: () =>
                                setState(() => _locationInputRevealed = true),
                            icon: const Icon(Icons.edit_location_alt_rounded),
                            label: const Text('Escribir lugar'),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              : Column(
                  key: const ValueKey('location_input'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _locationController,
                            autofocus: !_gpsUsed,
                            style: const TextStyle(fontSize: 16.5),
                            decoration: const InputDecoration(
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 18,
                              ),
                              hintText:
                                  'Ej. Chapultepec, CDMX o toca "Aquí mismo"',
                              prefixIcon: Icon(Icons.place_outlined, size: 24),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton.filledTonal(
                          padding: const EdgeInsets.all(16),
                          tooltip: 'Buscar en OpenStreetMap (Nominatim)',
                          onPressed:
                              _searchingNominatim ? null : _searchNominatim,
                          icon: _searchingNominatim
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.search_rounded, size: 24),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 15,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        onPressed: _loadingGps ? null : _fetchGpsLocation,
                        icon: _loadingGps
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.my_location_rounded, size: 20),
                        label: Text(
                          _loadingGps ? 'Ubicando GPS...' : 'Aquí mismo (GPS)',
                        ),
                      ),
                    ),
                    if (_nominatimResults.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          color: RynkColors.surfaceCard,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: RynkColors.borderSubtle),
                        ),
                        child: Column(
                          children: _nominatimResults
                              .map(
                                (r) => ListTile(
                                  leading: const Icon(
                                    Icons.location_on_outlined,
                                    size: 20,
                                    color: RynkColors.lavenderGlow,
                                  ),
                                  title: Text(
                                    r.displayName,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                  onTap: () {
                                    setState(() {
                                      _locationController.text = r.displayName;
                                      _latitude = r.latitude;
                                      _longitude = r.longitude;
                                      _nominatimResults = [];
                                    });
                                  },
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  void _triggerAstronautSpark() {
    FeedbackService.playCalendarHeartTap();
    String next = _astronautSparkPrompts[_rng.nextInt(_astronautSparkPrompts.length)];
    if (next == _activeSparkPrompt && _astronautSparkPrompts.length > 1) {
      final idx = (_astronautSparkPrompts.indexOf(next) + 1) %
          _astronautSparkPrompts.length;
      next = _astronautSparkPrompts[idx];
    }
    setState(() => _activeSparkPrompt = next);
  }

  void _insertActiveSparkIntoStory() {
    final prompt = _activeSparkPrompt;
    if (prompt == null) return;
    FeedbackService.playCalendarHeartTap();
    final current = _storyController.text;
    final prefix = current.trim().isEmpty ? '' : '${current.trimRight()}\n\n';
    final nextText = '$prefix✦ $prompt\n';
    _storyController.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length),
    );
    _storyFocusNode.requestFocus();
  }

  /// Paso 3: Narra la historia del momento + Chispa del Astronauta + Clima Espacial.
  Widget _buildStepStory({required double scale}) {
    final titleSize = (27 * scale).clamp(26.0, 34.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Narra la historia',
                style: TextStyle(
                  color: RynkColors.textPrimary,
                  fontSize: titleSize,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Tooltip(
              message: 'Chispa del Astronauta (pregunta guía)',
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: _triggerAstronautSpark,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: RynkColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: RynkColors.electricBlue.withValues(alpha: 0.72),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.psychology_alt_rounded,
                        color: RynkColors.electricBlue,
                        size: 18,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Chispa',
                        style: TextStyle(
                          color: RynkColors.lavenderSoft,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Una vez guardada en Rynk, esta historia queda sellada para siempre.',
          style: TextStyle(
            color: RynkColors.textSecondary,
            fontSize: (14.5 * scale).clamp(14.0, 16.5),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _storyController,
          focusNode: _storyFocusNode,
          autofocus: true,
          maxLines: 7,
          minLines: 5,
          style: const TextStyle(fontSize: 17, height: 1.45),
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            contentPadding: EdgeInsets.all(18),
            hintText:
                'Escribe tu anécdota del día sin filtros. Tu yo del futuro te lo va a agradecer...',
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'CLIMA ESPACIAL DEL DÍA (OPCIONAL)',
          style: TextStyle(
            color: RynkColors.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SpaceWeather.values.map((mood) {
            final selected = _selectedMood == mood;
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                FeedbackService.playCalendarHeartTap();
                setState(() {
                  _selectedMood = selected ? null : mood;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? mood.color.withValues(alpha: 0.28)
                      : RynkColors.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? mood.color : RynkColors.borderSubtle,
                    width: selected ? 1.7 : 1.0,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      mood.icon,
                      size: 16,
                      color: selected ? Colors.white : mood.color,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      mood.label,
                      style: TextStyle(
                        color: selected
                            ? Colors.white
                            : RynkColors.textSecondary,
                        fontSize: 12.5,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        AmbientAudioRecorderCard(
          recordedPath: _recordedAudioTempPath,
          onAudioChanged: (path) =>
              setState(() => _recordedAudioTempPath = path),
        ),
      ],
    );
  }

  /// Paso 4: ¿Tienes más fotos? con botones y miniaturas grandes.
  Widget _buildStepMorePhotos({required double scale}) {
    final titleSize = (27 * scale).clamp(26.0, 34.0);
    final allPhotos = [widget.sourcePhotoPath, ..._extraSourcePhotos];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '¿Tienes más fotos?',
          style: TextStyle(
            color: RynkColors.textPrimary,
            fontSize: titleSize,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.isLiveMoment
              ? 'Puedes añadir fotos de galería o tomar más con Rynk sin perder tu insignia "Momento en vivo".'
              : 'Puedes sumar más recuerdos fotográficos a esta misma aventura antes de sellarla.',
          style: TextStyle(
            color: RynkColors.textSecondary,
            fontSize: (14.5 * scale).clamp(14.0, 16.5),
          ),
        ),
        const SizedBox(height: 16),

        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: allPhotos.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (ctx, i) {
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.file(
                      File(allPhotos[i]),
                      width: 102,
                      height: 112,
                      fit: BoxFit.cover,
                    ),
                  ),
                  if (i == 0)
                    Positioned(
                      bottom: 5,
                      left: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: RynkColors.pitchBlack.withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MetallicPurpleHeart(size: 10, glow: false),
                            SizedBox(width: 3),
                            Text(
                              'Principal',
                              style: TextStyle(
                                color: RynkColors.lavenderSoft,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 20),

        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
              textStyle: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            onPressed: _isSaving ? null : _onTapNoMorePhotosAndSave,
            icon: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const MetallicPurpleHeart(size: 20, glow: false),
            label: Text(
              _isSaving
                  ? 'Validando NTP y guardando...'
                  : 'No, guardar aventura (${allPhotos.length} foto${allPhotos.length == 1 ? '' : 's'})',
            ),
          ),
        ),
        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: _isSaving ? null : _addExtraPhotoFromGallery,
                icon: const Icon(Icons.photo_library_outlined, size: 20),
                label: const Text('Sí, galería'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onPressed: _isSaving ? null : _addExtraPhotoWithRynkCamera,
                icon: const Icon(Icons.camera_alt_rounded, size: 20),
                label: const Text('Sí, con Rynk'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Ondas de radar espacial morado/azul eléctrico dibujadas por código alrededor del astronauta.
class _PurpleRadarWavesPainter extends CustomPainter {
  const _PurpleRadarWavesPainter({
    required this.progress,
    required this.isScanning,
  });

  final double progress;
  final bool isScanning;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = (size.shortestSide * 0.54);

    for (int i = 0; i < 3; i++) {
      final phase = (progress + i / 3.0) % 1.0;
      final radius = maxRadius * (0.28 + phase * 0.72);
      final alpha = (1.0 - phase) * (isScanning ? 0.68 : 0.40);

      final paint = Paint()
        ..color = (i.isEven ? RynkColors.purpleBright : RynkColors.electricBlue)
            .withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isScanning ? 2.6 : 1.8;
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PurpleRadarWavesPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isScanning != isScanning;
}

class _ContactsPickerSheet extends StatefulWidget {
  const _ContactsPickerSheet({
    required this.contacts,
    required this.alreadySelected,
    required this.onSelect,
  });

  final List<Contact> contacts;
  final List<TaggedPerson> alreadySelected;
  final ValueChanged<TaggedPerson> onSelect;

  @override
  State<_ContactsPickerSheet> createState() => _ContactsPickerSheetState();
}

class _ContactsPickerSheetState extends State<_ContactsPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.contacts.where((c) {
      if (_query.isEmpty) return true;
      return c.displayName.toLowerCase().contains(_query.toLowerCase());
    }).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollController) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: RynkColors.borderSubtle,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                hintText: 'Buscar contacto...',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                final c = filtered[i];
                final phone =
                    c.phones.isNotEmpty ? c.phones.first.number : null;
                final picked =
                    widget.alreadySelected.any((p) => p.name == c.displayName);
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: RynkColors.surfaceElevated,
                    child: Text(
                      c.displayName.isNotEmpty
                          ? c.displayName[0].toUpperCase()
                          : '?',
                      style: const TextStyle(color: RynkColors.lavenderSoft),
                    ),
                  ),
                  title: Text(c.displayName),
                  subtitle: phone != null ? Text(phone) : null,
                  trailing: picked
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: RynkColors.purpleBright,
                        )
                      : null,
                  onTap: () {
                    widget.onSelect(
                      TaggedPerson(name: c.displayName, phone: phone),
                    );
                    Navigator.of(context).pop();
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
