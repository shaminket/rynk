import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Detector de sacudida ("Agitar para Viajar en el Tiempo") basado en acelerómetro.
/// Incluye enfriamiento obligatorio de 2 segundos para evitar múltiples disparos accidentales.
class ShakeDetectorService {
  ShakeDetectorService({
    required this.onShake,
    this.shakeThresholdG = 2.45,
    this.cooldown = const Duration(seconds: 2),
  });

  final VoidCallback onShake;
  final double shakeThresholdG;
  final Duration cooldown;

  StreamSubscription<AccelerometerEvent>? _sub;
  DateTime? _lastTrigger;
  bool _enabled = false;

  void start() {
    if (_sub != null) return;
    _enabled = true;
    _sub = accelerometerEventStream(
      samplingPeriod: SensorInterval.uiInterval,
    ).listen(
      (event) {
        if (!_enabled) return;
        const gravity = 9.80665;
        final gx = event.x / gravity;
        final gy = event.y / gravity;
        final gz = event.z / gravity;
        final gForce = math.sqrt(gx * gx + gy * gy + gz * gz);

        if (gForce >= shakeThresholdG) {
          final now = DateTime.now();
          if (_lastTrigger == null || now.difference(_lastTrigger!) >= cooldown) {
            _lastTrigger = now;
            onShake();
          }
        }
      },
      onError: (_) {
        // Algunos dispositivos/emuladores no exponen acelerómetro; degradar silenciosamente.
      },
    );
  }

  void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  void dispose() {
    _enabled = false;
    _sub?.cancel();
    _sub = null;
  }
}
