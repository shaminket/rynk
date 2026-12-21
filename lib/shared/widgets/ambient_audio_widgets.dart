import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';

import '../../core/services/audio_storage_service.dart';
import '../../core/services/feedback_service.dart';
import '../../core/theme/rynk_theme.dart';

/// Grabador discreto de audio ambiental opcional (máx. 10 segundos) para el paso "Narra la historia".
/// Regla visual estricta: CERO color rojo incluso al grabar (usa pulso morado eléctrico/lavanda).
class AmbientAudioRecorderCard extends StatefulWidget {
  const AmbientAudioRecorderCard({
    super.key,
    required this.recordedPath,
    required this.onAudioChanged,
  });

  final String? recordedPath;
  final ValueChanged<String?> onAudioChanged;

  @override
  State<AmbientAudioRecorderCard> createState() =>
      _AmbientAudioRecorderCardState();
}

class _AmbientAudioRecorderCardState extends State<AmbientAudioRecorderCard>
    with SingleTickerProviderStateMixin {
  static const int _maxSeconds = 10;

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _previewPlayer = AudioPlayer();
  late final AnimationController _pulseCtrl;

  bool _isRecording = false;
  bool _isPlayingPreview = false;
  int _elapsedMs = 0;
  int _savedDurationMs = 0;
  Timer? _recordTimer;
  StreamSubscription<PlayerState>? _playerSub;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _playerSub = _previewPlayer.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() => _isPlayingPreview = state == PlayerState.playing);
    });
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _playerSub?.cancel();
    _pulseCtrl.dispose();
    _previewPlayer.dispose();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    if (_isRecording) {
      await _stopRecording();
      return;
    }

    if (_isPlayingPreview) {
      await _previewPlayer.stop();
    }

    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Activa el permiso de micrófono para grabar audio ambiental.',
              ),
            ),
          );
        }
        return;
      }

      // Eliminamos grabación temporal previa si existía
      if (widget.recordedPath != null) {
        await AudioStorageService.deleteFileIfExists(widget.recordedPath);
        widget.onAudioChanged(null);
      }

      final tempPath = await AudioStorageService.createTempRecordingPath();
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 64000,
          sampleRate: 44100,
        ),
        path: tempPath,
      );

      FeedbackService.playCalendarHeartTap();
      _pulseCtrl.repeat(reverse: true);
      setState(() {
        _isRecording = true;
        _elapsedMs = 0;
      });

      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(milliseconds: 100), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        final nextMs = _elapsedMs + 100;
        if (nextMs >= _maxSeconds * 1000) {
          setState(() => _elapsedMs = _maxSeconds * 1000);
          _stopRecording();
        } else {
          setState(() => _elapsedMs = nextMs);
        }
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo iniciar la grabación: $e')),
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    _recordTimer?.cancel();
    _pulseCtrl.stop();
    _pulseCtrl.reset();
    try {
      final path = await _recorder.stop();
      if (!mounted) return;
      final duration = _elapsedMs.clamp(500, _maxSeconds * 1000);
      setState(() {
        _isRecording = false;
        _savedDurationMs = duration;
      });
      if (path != null && File(path).existsSync()) {
        FeedbackService.playCalendarHeartTap();
        widget.onAudioChanged(path);
      }
    } catch (_) {
      if (mounted) setState(() => _isRecording = false);
    }
  }

  Future<void> _togglePreviewPlayback() async {
    final path = widget.recordedPath;
    if (path == null || !File(path).existsSync()) return;
    if (_isPlayingPreview) {
      await _previewPlayer.pause();
    } else {
      await _previewPlayer.play(DeviceFileSource(path));
    }
  }

  Future<void> _removeAudio() async {
    await _previewPlayer.stop();
    await AudioStorageService.deleteFileIfExists(widget.recordedPath);
    if (mounted) {
      setState(() {
        _elapsedMs = 0;
        _savedDurationMs = 0;
      });
    }
    widget.onAudioChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasRecorded = widget.recordedPath != null && !_isRecording;
    final progress = (_elapsedMs / (_maxSeconds * 1000)).clamp(0.0, 1.0);
    final displaySec = (_isRecording ? _elapsedMs : _savedDurationMs) / 1000.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: RynkColors.surfaceCard.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _isRecording
              ? RynkColors.lavenderGlow.withValues(alpha: 0.85)
              : hasRecorded
                  ? scheme.primary.withValues(alpha: 0.7)
                  : RynkColors.borderSubtle,
          width: _isRecording ? 1.6 : 1.1,
        ),
      ),
      child: Row(
        children: [
          // Botón de micrófono con anillo de progreso circular (morado eléctrico / lavanda, CERO rojo)
          GestureDetector(
            onTap: _toggleRecording,
            child: AnimatedBuilder(
              animation: _pulseCtrl,
              builder: (context, child) {
                final glowAlpha =
                    _isRecording ? (0.28 + 0.36 * _pulseCtrl.value) : 0.0;
                return Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: _isRecording
                        ? [
                            BoxShadow(
                              color: RynkColors.purpleBright
                                  .withValues(alpha: glowAlpha),
                              blurRadius: 18,
                              spreadRadius: 2,
                            ),
                            BoxShadow(
                              color: RynkColors.electricBlue
                                  .withValues(alpha: glowAlpha * 0.7),
                              blurRadius: 12,
                            ),
                          ]
                        : null,
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 50,
                        height: 50,
                        child: CircularProgressIndicator(
                          value: _isRecording
                              ? progress
                              : (hasRecorded ? 1.0 : 0.0),
                          strokeWidth: 3.0,
                          backgroundColor:
                              RynkColors.lavenderGlow.withValues(alpha: 0.16),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            _isRecording
                                ? RynkColors.lavenderSoft
                                : scheme.primary,
                          ),
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: _isRecording
                                ? const [
                                    RynkColors.purpleBright,
                                    RynkColors.electricBlue,
                                  ]
                                : [
                                    scheme.primary.withValues(alpha: 0.36),
                                    RynkColors.obsidian,
                                  ],
                          ),
                        ),
                        child: Icon(
                          _isRecording
                              ? Icons.stop_rounded
                              : Icons.mic_none_rounded,
                          color: RynkColors.lavenderSoft,
                          size: 21,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 12),

          // Texto de estado
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isRecording
                      ? 'Grabando audio ambiental... ${displaySec.toStringAsFixed(1)}s / ${_maxSeconds}s'
                      : hasRecorded
                          ? 'Audio ambiental listo (${displaySec.toStringAsFixed(1)}s)'
                          : 'Audio ambiental (opcional · máx. 10s)',
                  style: TextStyle(
                    color: _isRecording
                        ? RynkColors.lavenderSoft
                        : RynkColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _isRecording
                      ? 'Toca el micrófono para detener antes de los 10 segundos.'
                      : hasRecorded
                          ? 'Se guardará junto a tu recuerdo y en tu copia .zip.'
                          : 'Captura el sonido real de este momento para revivirlo después.',
                  style: const TextStyle(
                    color: RynkColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),

          if (hasRecorded) ...[
            IconButton(
              tooltip: _isPlayingPreview ? 'Pausar' : 'Escuchar',
              onPressed: _togglePreviewPlayback,
              icon: Icon(
                _isPlayingPreview
                    ? Icons.pause_circle_filled_rounded
                    : Icons.play_circle_filled_rounded,
                color: RynkColors.lavenderSoft,
                size: 28,
              ),
            ),
            IconButton(
              tooltip: 'Quitar audio',
              onPressed: _removeAudio,
              icon: const Icon(
                Icons.close_rounded,
                color: RynkColors.textMuted,
                size: 20,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Reproductor minimalista de audio ambiental para Galería y Flashbacks:
/// botón play/pausa + onda de progreso sutil en morado/lavanda/azul eléctrico.
class AmbientAudioPlayerCard extends StatefulWidget {
  const AmbientAudioPlayerCard({
    super.key,
    required this.audioPath,
    this.accentColor,
  });

  final String audioPath;
  final Color? accentColor;

  @override
  State<AmbientAudioPlayerCard> createState() => _AmbientAudioPlayerCardState();
}

class _AmbientAudioPlayerCardState extends State<AmbientAudioPlayerCard> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = const Duration(seconds: 10);

  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<void>? _completeSub;

  @override
  void initState() {
    super.initState();
    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _isPlaying = s == PlayerState.playing);
    });
    _posSub = _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _durSub = _player.onDurationChanged.listen((d) {
      if (mounted && d.inMilliseconds > 0) setState(() => _duration = d);
    });
    _completeSub = _player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _completeSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (!File(widget.audioPath).existsSync()) return;
    if (_isPlaying) {
      await _player.pause();
    } else {
      await _player.play(DeviceFileSource(widget.audioPath));
    }
  }

  String _fmt(Duration d) {
    final secs = d.inSeconds.clamp(0, 59);
    return '0:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (!File(widget.audioPath).existsSync()) {
      return const SizedBox.shrink();
    }
    final accent = widget.accentColor ?? RynkColors.purpleBright;
    final totalMs = math.max(1, _duration.inMilliseconds);
    final progress = (_position.inMilliseconds / totalMs).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: RynkColors.obsidian.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accent.withValues(alpha: _isPlaying ? 0.72 : 0.36),
        ),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: _togglePlay,
            borderRadius: BorderRadius.circular(22),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    accent,
                    RynkColors.electricBlue.withValues(alpha: 0.85),
                  ],
                ),
              ),
              child: Icon(
                _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const Text(
                      'AUDIO AMBIENTAL',
                      style: TextStyle(
                        color: RynkColors.lavenderGlow,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${_fmt(_position)} / ${_fmt(_duration)}',
                      style: const TextStyle(
                        color: RynkColors.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 18,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _SubtleAudioWavePainter(
                      progress: progress,
                      activeColor: accent,
                      inactiveColor:
                          RynkColors.lavenderGlow.withValues(alpha: 0.22),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SubtleAudioWavePainter extends CustomPainter {
  const _SubtleAudioWavePainter({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
  });

  final double progress;
  final Color activeColor;
  final Color inactiveColor;

  @override
  void paint(Canvas canvas, Size size) {
    const barCount = 28;
    final barW = 2.6;
    final spacing = (size.width - barCount * barW) / (barCount - 1);
    final activeBars = (barCount * progress).round();

    for (int i = 0; i < barCount; i++) {
      final norm = (math.sin(i * 0.72) * 0.5 + 0.5) * 0.65 +
          (math.cos(i * 1.35) * 0.5 + 0.5) * 0.35;
      final h = (size.height * (0.28 + norm * 0.72)).clamp(4.0, size.height);
      final x = i * (barW + spacing);
      final top = (size.height - h) / 2;

      final paint = Paint()
        ..color = i < activeBars ? activeColor : inactiveColor
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, top, barW, h),
          const Radius.circular(2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SubtleAudioWavePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor;
}
