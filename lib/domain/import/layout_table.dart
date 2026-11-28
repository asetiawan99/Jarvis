import 'dart:math';

import 'sheet.dart';

/// Potongan teks berposisi dari PDF teks atau hasil OCR. Koordinat layar:
/// sumbu y ke bawah ([top] < [bottom]).
class TextBox {
  const TextBox(this.text, this.left, this.top, this.right, this.bottom);

  final String text;
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get height => bottom - top;
  double get centerY => (top + bottom) / 2;
}

/// Menyusun ulang teks berposisi menjadi tabel (baris dan kolom) agar bisa
/// dipetakan seperti sheet Excel (PRD §13: "susunan tabel mungkin memerlukan
/// pemetaan manual" — hasilnya tetap ditinjau pengguna).
///
/// 1. Kata dikelompokkan per baris menurut posisi vertikal.
/// 2. Kata yang berdekatan dalam satu baris digabung menjadi satu sel;
///    celah lebar memisahkan sel.
/// 3. Posisi kiri sel di semua baris dikelompokkan menjadi kolom.
SourceSheet layoutToSheet(List<TextBox> boxes, {required String name}) {
  final words = [
    for (final b in boxes)
      if (b.text.trim().isNotEmpty && b.height > 0) b,
  ];
  if (words.isEmpty) return SourceSheet(name: name, rows: const []);
  final heights = words.map((w) => w.height).toList()..sort();
  final h = heights[heights.length ~/ 2];

  // 1. Baris.
  words.sort((a, b) => a.centerY.compareTo(b.centerY));
  final lines = <List<TextBox>>[];
  var center = double.negativeInfinity;
  for (final w in words) {
    if (lines.isEmpty || (w.centerY - center).abs() > h * 0.55) {
      lines.add([w]);
      center = w.centerY;
    } else {
      final line = lines.last..add(w);
      center = line.map((x) => x.centerY).reduce((a, b) => a + b) / line.length;
    }
  }

  // 2. Sel per baris.
  final cellLines = <List<TextBox>>[];
  for (final line in lines) {
    line.sort((a, b) => a.left.compareTo(b.left));
    final cells = <TextBox>[];
    for (final w in line) {
      if (cells.isNotEmpty && w.left - cells.last.right < h * 0.9) {
        final c = cells.removeLast();
        cells.add(
          TextBox(
            '${c.text} ${w.text}',
            c.left,
            c.top < w.top ? c.top : w.top,
            w.right > c.right ? w.right : c.right,
            c.bottom > w.bottom ? c.bottom : w.bottom,
          ),
        );
      } else {
        cells.add(w);
      }
    }
    cellLines.add(cells);
  }

  // 3. Kolom dari posisi kiri sel.
  final lefts = [
    for (final l in cellLines)
      for (final c in l) c.left,
  ]..sort();
  final anchors = <double>[];
  for (final x in lefts) {
    if (anchors.isEmpty || x - anchors.last > h * 1.5) anchors.add(x);
  }
  int columnOf(double x) {
    var best = 0;
    for (var i = 0; i < anchors.length; i++) {
      if (anchors[i] <= x + h * 0.75) best = i;
    }
    return best;
  }

  final rows = <List<CellValue>>[];
  for (final l in cellLines) {
    final row = List<String?>.filled(anchors.length, null);
    for (final c in l) {
      final i = columnOf(c.left);
      final text = c.text.trim();
      row[i] = row[i] == null ? text : '${row[i]} $text';
    }
    rows.add([
      for (final t in row) t == null ? const EmptyCell() : TextCell(t),
    ]);
  }
  return SourceSheet(name: name, rows: rows);
}

/// Kata dari teks PDF per karakter: karakter berurutan tanpa spasi/baris
/// baru digabung, kotaknya disatukan. [pageHeight] membalik sumbu y PDF.
List<TextBox> wordsFromChars(
  String text,
  List<({double left, double top, double right, double bottom})> rects, {
  required double pageHeight,
}) {
  final out = <TextBox>[];
  final buf = StringBuffer();
  double? l, t, r, b;
  void flush() {
    if (buf.isNotEmpty && l != null) {
      out.add(TextBox(buf.toString(), l!, t!, r!, b!));
    }
    buf.clear();
    l = t = r = b = null;
  }

  final n = text.length < rects.length ? text.length : rects.length;
  for (var i = 0; i < n; i++) {
    final ch = text[i];
    if (ch.trim().isEmpty) {
      flush();
      continue;
    }
    final rc = rects[i];
    // PDF: y ke atas (top > bottom) → layar: y ke bawah.
    final top = pageHeight - rc.top;
    final bottom = pageHeight - rc.bottom;
    // Karakter yang jauh dari sebelumnya (kolom lain) atau di baris lain
    // memulai kata baru. Ukuran acuan = tinggi kata/karakter terbesar,
    // karena kotak tanda baca (titik, koma) jauh lebih pendek dari huruf.
    if (r != null) {
      final ref = max(b! - t!, bottom - top);
      final gap = rc.left - r!;
      final mid = (top + bottom) / 2;
      final sameLine = mid >= t! - ref * 0.6 && mid <= b! + ref * 0.6;
      if (gap > ref * 0.6 || gap < -ref * 2 || !sameLine) flush();
    }
    buf.write(ch);
    l = l == null ? rc.left : (rc.left < l! ? rc.left : l);
    t = t == null ? top : (top < t! ? top : t);
    r = r == null ? rc.right : (rc.right > r! ? rc.right : r);
    b = b == null ? bottom : (bottom > b! ? bottom : b);
  }
  flush();
  return out;
}
