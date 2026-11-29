import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../../domain/import/month_calendar.dart';

/// Warna latar tiap kotak tanggal pada gambar halaman (merah = libur,
/// kuning = sorotan kegiatan). [scale] = piksel gambar per satuan koordinat
/// kotak (lebar render ÷ lebar halaman PDF; 1 untuk koordinat OCR).
Future<Map<DateTime, CellColor>> cellColorsFromPng(
  Uint8List png,
  double scale,
  List<CalendarCellBox> cells,
) => Isolate.run(() => cellColorsFromPngSync(png, scale, cells));

Map<DateTime, CellColor> cellColorsFromPngSync(
  Uint8List png,
  double scale,
  List<CalendarCellBox> cells,
) {
  final image = img.decodePng(png);
  if (image == null) return {};
  final out = <DateTime, CellColor>{};
  for (final c in cells) {
    final w = (c.right - c.left) * scale;
    final h = (c.bottom - c.top) * scale;
    final counts = <CellColor, int>{};
    var total = 0;
    // Titik contoh di dalam kotak (menjauhi garis tepi).
    for (var i = 0; i < 6; i++) {
      for (var j = 0; j < 6; j++) {
        final x = (c.left * scale + w * (0.12 + 0.76 * i / 5)).round();
        final y = (c.top * scale + h * (0.12 + 0.76 * j / 5)).round();
        if (x < 0 || y < 0 || x >= image.width || y >= image.height) continue;
        final p = image.getPixel(x, y);
        total++;
        final k = classifyCellColor(p.r.toInt(), p.g.toInt(), p.b.toInt());
        if (k != null) counts[k] = (counts[k] ?? 0) + 1;
      }
    }
    for (final e in counts.entries) {
      if (total > 0 && e.value / total >= 0.35) out[c.date] = e.key;
    }
  }
  return out;
}
