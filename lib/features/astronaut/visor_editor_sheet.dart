import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/astronaut_prefs_service.dart';
import '../../core/theme/rynk_theme.dart';

/// Menú flotante elegante para personalizar el visor del astronauta con:
/// - Foto propia (recortada con ClipOval y encuadrable con InteractiveViewer)
/// - Emoji curado estilo espacial/morado o cualquier emoji del teclado
Future<AstronautVisorConfig?> showVisorEditorSheet(
  BuildContext context, {
  required AstronautVisorConfig current,
  required AstronautMood mood,
}) {
  return showModalBottomSheet<AstronautVisorConfig>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _VisorEditorSheet(current: current, mood: mood),
  );
}

class _VisorEditorSheet extends StatefulWidget {
  const _VisorEditorSheet({
    required this.current,
    required this.mood,
  });

  final AstronautVisorConfig current;
  final AstronautMood mood;

  @override
  State<_VisorEditorSheet> createState() => _VisorEditorSheetState();
}

class _VisorEditorSheetState extends State<_VisorEditorSheet> {
  static const List<String> _curatedEmojis = [
    '😎',
    '👽',
    '👾',
    '🤖',
    '😈',
    '🫡',
    '🥹',
    '🤩',
    '🐱',
    '🐶',
    '🦊',
    '🐻',
    '🌙',
    '✨',
    '💜',
    '🔥',
  ];

  late bool _photoTab;
  String? _draftPhotoPath;
  late String _selectedEmoji;
  final TextEditingController _customEmojiCtrl = TextEditingController();
  final TransformationController _transformCtrl = TransformationController();
  bool _saving = false;

  static const double _previewSize = 210;

  @override
  void initState() {
    super.initState();
    _photoTab = widget.current.type == VisorContentType.photo;
    _draftPhotoPath = widget.current.photoPath;
    _selectedEmoji = widget.current.emoji ?? '😎';
    _customEmojiCtrl.text =
        _curatedEmojis.contains(_selectedEmoji) ? '' : _selectedEmoji;
  }

  @override
  void dispose() {
    _customEmojiCtrl.dispose();
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 88);
    if (picked == null || !mounted) return;
    _transformCtrl.value = Matrix4.identity();
    setState(() {
      _photoTab = true;
      _draftPhotoPath = picked.path;
    });
  }

  Future<void> _saveSelection() async {
    setState(() => _saving = true);
    try {
      if (_photoTab) {
        if (_draftPhotoPath == null || !File(_draftPhotoPath!).existsSync()) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Elige primero una foto para tu visor.'),
            ),
          );
          setState(() => _saving = false);
          return;
        }
        final m = _transformCtrl.value;
        final scale = m.getMaxScaleOnAxis().clamp(0.8, 4.0);
        final tx = m.storage[12];
        final ty = m.storage[13];
        final visorW = _previewSize * 0.37;
        final visorH = _previewSize * 0.275;

        final saved = await AstronautPrefsService.savePhoto(
          sourcePath: _draftPhotoPath!,
          offsetX: (tx / visorW).clamp(-1.0, 1.0),
          offsetY: (ty / visorH).clamp(-1.0, 1.0),
          scale: scale,
        );
        if (mounted) Navigator.of(context).pop(saved);
      } else {
        final typed = _customEmojiCtrl.text.trim();
        final emoji = typed.isNotEmpty ? typed : _selectedEmoji;
        final saved = await AstronautPrefsService.saveEmoji(emoji);
        if (mounted) Navigator.of(context).pop(saved);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 24, 12, 12),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
      decoration: BoxDecoration(
        color: RynkColors.obsidian.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: RynkColors.purpleBright.withValues(alpha: 0.55),
        ),
        boxShadow: [
          BoxShadow(
            color: RynkColors.purplePrimary.withValues(alpha: 0.25),
            blurRadius: 28,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: RynkColors.borderSubtle,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Personaliza tu casco ✦',
              style: TextStyle(
                color: RynkColors.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Pon tu foto (o la de tu mascota) o elige un emoji dentro del visor.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: RynkColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 14),

            // Selector Foto / Emoji
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: false,
                  icon: Icon(Icons.emoji_emotions_outlined, size: 18),
                  label: Text('Emoji'),
                ),
                ButtonSegment<bool>(
                  value: true,
                  icon: Icon(Icons.photo_camera_front_outlined, size: 18),
                  label: Text('Foto propia'),
                ),
              ],
              selected: {_photoTab},
              onSelectionChanged: (set) => setState(() => _photoTab = set.first),
            ),
            const SizedBox(height: 14),

            // Vista previa interactiva en tiempo real (3 capas con InteractiveViewer en foto)
            SizedBox(
              width: _previewSize,
              height: _previewSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    left: _previewSize * 0.315,
                    top: _previewSize * 0.172,
                    width: _previewSize * 0.37,
                    height: _previewSize * 0.275,
                    child: ClipOval(
                      child: Container(
                        color: const Color(0xFF160D2E),
                        child: _photoTab
                            ? (_draftPhotoPath != null &&
                                    File(_draftPhotoPath!).existsSync()
                                ? InteractiveViewer(
                                    transformationController: _transformCtrl,
                                    minScale: 0.9,
                                    maxScale: 3.5,
                                    boundaryMargin: const EdgeInsets.all(60),
                                    child: Image.file(
                                      File(_draftPhotoPath!),
                                      fit: BoxFit.cover,
                                    ),
                                  )
                                : const Center(
                                    child: Icon(
                                      Icons.add_a_photo_outlined,
                                      color: RynkColors.lavenderGlow,
                                    ),
                                  ))
                            : Center(
                                child: Text(
                                  _customEmojiCtrl.text.trim().isNotEmpty
                                      ? _customEmojiCtrl.text.trim()
                                      : _selectedEmoji,
                                  style: const TextStyle(fontSize: 34),
                                ),
                              ),
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: Image.asset(
                      widget.mood.assetPath,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Image.asset(
                        AstronautMood.fallbackAsset,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (_photoTab) ...[
              const SizedBox(height: 6),
              const Text(
                'Pellizca y arrastra dentro del visor para encuadrar tu foto.',
                style: TextStyle(color: RynkColors.textMuted, fontSize: 11.5),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: const Text('Elegir de galería'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _pickPhoto(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: const Text('Tomar selfie'),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: _curatedEmojis.map((emoji) {
                  final selected = _customEmojiCtrl.text.trim().isEmpty &&
                      _selectedEmoji == emoji;
                  return GestureDetector(
                    onTap: () {
                      _customEmojiCtrl.clear();
                      setState(() => _selectedEmoji = emoji);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected
                            ? RynkColors.purplePrimary.withValues(alpha: 0.35)
                            : RynkColors.surfaceCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? RynkColors.lavenderGlow
                              : RynkColors.borderSubtle,
                          width: selected ? 1.8 : 1.0,
                        ),
                      ),
                      child: Text(emoji, style: const TextStyle(fontSize: 22)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _customEmojiCtrl,
                maxLength: 4,
                textAlign: TextAlign.center,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  counterText: '',
                  hintText: 'O escribe cualquier emoji de tu teclado',
                  prefixIcon: Icon(Icons.keyboard_alt_outlined, size: 19),
                ),
              ),
            ],

            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _saveSelection,
                icon: const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Guardando...' : 'Guardar en mi casco'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
