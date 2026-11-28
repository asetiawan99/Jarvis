import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../data/import/image_prep.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';

/// Hasil penyesuaian foto sebelum OCR.
class ImageAdjustment {
  const ImageAdjustment(this.quarterTurns, this.crop);

  final int quarterTurns;
  final CropRect crop;
}

/// Koreksi rotasi dan potong foto jadwal sebelum dibaca OCR (PRD §13).
/// Memotong pada tabel saja membuat hasil OCR jauh lebih rapi.
class ImageAdjustScreen extends StatefulWidget {
  const ImageAdjustScreen({
    required this.fileName,
    required this.bytes,
    super.key,
  });

  final String fileName;
  final Uint8List bytes;

  @override
  State<ImageAdjustScreen> createState() => _ImageAdjustScreenState();
}

class _ImageAdjustScreenState extends State<ImageAdjustScreen> {
  int _turns = 0;
  Rect _crop = const Rect.fromLTRB(0, 0, 1, 1);

  void _rotate(int delta) => setState(() {
    _turns = (_turns + delta) % 4;
    _crop = const Rect.fromLTRB(0, 0, 1, 1);
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ScreenHeader(title: 'Siapkan foto', subtitle: widget.fileName),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              AppSpacing.sm,
            ),
            child: NoticeBanner(
              icon: Icons.crop,
              message:
                  'Putar sampai tulisan tegak, lalu geser sudut kotak agar '
                  'hanya tabel jadwal yang terambil. Hasil OCR tetap harus '
                  'Anda periksa baris per baris.',
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Center(
                child: RotatedBox(
                  quarterTurns: _turns,
                  child: _CropArea(
                    bytes: widget.bytes,
                    turns: _turns,
                    crop: _crop,
                    onChanged: (r) => setState(() => _crop = r),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.sm,
                AppSpacing.screen,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  IconButton.outlined(
                    key: const Key('img-rotate-left'),
                    tooltip: 'Putar ke kiri',
                    onPressed: () => _rotate(-1),
                    icon: const Icon(Icons.rotate_left),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  IconButton.outlined(
                    key: const Key('img-rotate-right'),
                    tooltip: 'Putar ke kanan',
                    onPressed: () => _rotate(1),
                    icon: const Icon(Icons.rotate_right),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('img-read'),
                      onPressed: () => Navigator.of(context).pop(
                        ImageAdjustment(
                          _turns,
                          CropRect(
                            _crop.left,
                            _crop.top,
                            _crop.right,
                            _crop.bottom,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: const Text('Baca teks'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gambar dengan kotak potong yang sudutnya bisa digeser. Kotak dinyatakan
/// dalam pecahan gambar SETELAH diputar; karena seluruh area ikut diputar
/// dengan [RotatedBox], koordinat dikonversi balik di sini.
class _CropArea extends StatelessWidget {
  const _CropArea({
    required this.bytes,
    required this.turns,
    required this.crop,
    required this.onChanged,
  });

  final Uint8List bytes;
  final int turns;
  final Rect crop;
  final ValueChanged<Rect> onChanged;

  /// Pecahan pada gambar asli (sebelum putar) → pecahan setelah putar.
  Rect _toRotated(Rect r) => switch (turns % 4) {
    1 => Rect.fromLTRB(1 - r.bottom, r.left, 1 - r.top, r.right),
    2 => Rect.fromLTRB(1 - r.right, 1 - r.bottom, 1 - r.left, 1 - r.top),
    3 => Rect.fromLTRB(r.top, 1 - r.right, r.bottom, 1 - r.left),
    _ => r,
  };

  Rect _fromRotated(Rect r) => switch (turns % 4) {
    1 => Rect.fromLTRB(r.top, 1 - r.right, r.bottom, 1 - r.left),
    2 => Rect.fromLTRB(1 - r.right, 1 - r.bottom, 1 - r.left, 1 - r.top),
    3 => Rect.fromLTRB(1 - r.bottom, r.left, 1 - r.top, r.right),
    _ => r,
  };

  /// Ruang di sekeliling gambar agar titik sudut utuh, bisa disentuh, dan
  /// tidak bertabrakan dengan gestur "kembali" di tepi layar Android.
  static const double _pad = 28;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.all(_pad),
          child: Image.memory(bytes, gaplessPlayback: true),
        ),
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth - 2 * _pad;
              final h = box.maxHeight - 2 * _pad;
              // Kotak tersimpan dalam koordinat setelah putar;
              // tampilkan pada gambar asli (di dalam RotatedBox).
              final local = _fromRotated(crop);
              void drag(Alignment corner, DragUpdateDelta d) {
                final dx = d.dx / w;
                final dy = d.dy / h;
                var l = local.left, t = local.top;
                var r = local.right, b = local.bottom;
                if (corner.x < 0) l = (l + dx).clamp(0.0, r - 0.1);
                if (corner.x > 0) r = (r + dx).clamp(l + 0.1, 1.0);
                if (corner.y < 0) t = (t + dy).clamp(0.0, b - 0.1);
                if (corner.y > 0) b = (b + dy).clamp(t + 0.1, 1.0);
                onChanged(_toRotated(Rect.fromLTRB(l, t, r, b)));
              }

              final rect = Rect.fromLTRB(
                _pad + local.left * w,
                _pad + local.top * h,
                _pad + local.right * w,
                _pad + local.bottom * h,
              );
              return Stack(
                children: [
                  Positioned.fromRect(
                    rect: rect,
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AppColors.primary,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (final corner in const [
                    Alignment.topLeft,
                    Alignment.topRight,
                    Alignment.bottomLeft,
                    Alignment.bottomRight,
                  ])
                    Positioned(
                      left: (corner.x < 0 ? rect.left : rect.right) - 24,
                      top: (corner.y < 0 ? rect.top : rect.bottom) - 24,
                      child: GestureDetector(
                        onPanUpdate: (d) => drag(
                          corner,
                          DragUpdateDelta(d.delta.dx, d.delta.dy),
                        ),
                        child: Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.surface,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class DragUpdateDelta {
  const DragUpdateDelta(this.dx, this.dy);

  final double dx;
  final double dy;
}

/// Gambar sumber (halaman PDF/foto) yang bisa diperbesar, untuk
/// mencocokkan hasil baca dengan aslinya (PRD §13).
class SourceImageScreen extends StatelessWidget {
  const SourceImageScreen({required this.load, required this.title, super.key});

  final Future<Uint8List?> Function() load;
  final String title;

  static Future<void> open(
    BuildContext context, {
    required Future<Uint8List?> Function() load,
    required String title,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/import/source'),
      builder: (_) => SourceImageScreen(load: load, title: title),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ScreenHeader(title: 'Sumber', subtitle: title),
      body: FutureBuilder<Uint8List?>(
        future: load(),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data;
          if (data == null) {
            return const Center(child: Text('Gambar sumber tidak tersedia.'));
          }
          return InteractiveViewer(
            maxScale: 6,
            child: Center(child: Image.memory(data)),
          );
        },
      ),
    );
  }
}
