import 'package:flutter/material.dart';

import '../../core/services/astronaut_prefs_service.dart';
import '../../core/services/biometric_lock_service.dart';
import '../../core/state/rynk_controller.dart';
import '../../core/theme/rynk_theme.dart';
import '../../shared/widgets/rynk_heart.dart';
import '../astronaut/astronaut_avatar_widget.dart';

/// Barrera minimalista de seguridad biométrica / PIN en negro y morado.
/// Si el candado está activado en Configuración, bloquea el acceso al abrir la app
/// o al volver del segundo plano hasta completar huella, rostro o PIN del dispositivo.
class BiometricLockGate extends StatefulWidget {
  const BiometricLockGate({
    super.key,
    required this.controller,
    required this.child,
  });

  final RynkController controller;
  final Widget child;

  @override
  State<BiometricLockGate> createState() => _BiometricLockGateState();
}

class _BiometricLockGateState extends State<BiometricLockGate>
    with WidgetsBindingObserver {
  bool _isLocked = false;
  bool _authenticating = false;
  bool _wentBackground = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isLocked = widget.controller.biometricLockEnabled;
    if (_isLocked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _promptUnlock());
    }
  }

  @override
  void didUpdateWidget(covariant BiometricLockGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.controller.biometricLockEnabled && _isLocked) {
      setState(() => _isLocked = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.controller.biometricLockEnabled) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wentBackground = true;
      if (!_authenticating && !_isLocked && mounted) {
        setState(() => _isLocked = true);
      }
    } else if (state == AppLifecycleState.resumed && _wentBackground) {
      _wentBackground = false;
      if (_isLocked && !_authenticating) {
        _promptUnlock();
      }
    }
  }

  Future<void> _promptUnlock() async {
    if (_authenticating || !mounted) return;
    setState(() => _authenticating = true);
    try {
      final ok = await BiometricLockService.authenticate(
        reason: 'Usa tu huella, rostro o PIN para abrir Rynk',
      );
      if (ok && mounted) {
        setState(() => _isLocked = false);
      }
    } finally {
      if (mounted) {
        setState(() => _authenticating = false);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLocked || !widget.controller.biometricLockEnabled) {
      return widget.child;
    }

    final palette = widget.controller.appPalette;

    return Scaffold(
      backgroundColor: palette.background,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              palette.background,
              Color.lerp(palette.background, palette.accent, 0.14)!,
              RynkColors.pitchBlack,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AstronautAvatarWidget(
                    mood: AstronautMood.normal,
                    visorConfig: widget.controller.visorConfig,
                    size: 164,
                    enableFloatAnimation: true,
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MetallicPurpleHeart(
                        size: 20,
                        baseColor: palette.accent,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'RYNK BLOQUEADO',
                        style: TextStyle(
                          color: RynkColors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2.0,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Tu diario espacial está protegido con biometría o PIN del dispositivo.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: RynkColors.textSecondary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 26),
                  FilledButton.icon(
                    onPressed: _authenticating ? null : _promptUnlock,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 15,
                      ),
                    ),
                    icon: _authenticating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.fingerprint_rounded, size: 22),
                    label: Text(
                      _authenticating
                          ? 'Verificando...'
                          : 'Desbloquear con Huella / PIN',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
