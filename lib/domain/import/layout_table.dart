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
  // 1. Potongan: karakter berurutan pada baris yang sama. Spasi dicatat
  // (bukan langsung memisah) karena pembaca PDF bisa menyisipkan spasi
  // buatan di antara huruf yang ditulis renggang ("EVE NT").
  final runs = <List<TextBox>>[];
  final spaceBefore = <TextBox>{};
  var cur = <TextBox>[];
  var pendingSpace = false;
  void endRun() {
    if (cur.isNotEmpty) runs.add(cur);
    cur = [];
    pendingSpace = false;
  }

  final n = text.length < rects.length ? text.length : rects.length;
  for (var i = 0; i < n; i++) {
    final ch = text[i];
    if (ch == ' ' || ch == ' ') {
      pendingSpace = true;
      continue;
    }
    if (ch.trim().isEmpty) {
      endRun();
      continue;
    }
    final rc = rects[i];
    // PDF: y ke atas (top > bottom) → layar: y ke bawah.
    final c = TextBox(
      ch,
      rc.left,
      pageHeight - rc.top,
      rc.right,
      pageHeight - rc.bottom,
    );
    if (cur.isNotEmpty) {
      final p = cur.last;
      final ref = max(p.height, c.height);
      final sameLine =
          c.centerY >= p.top - ref * 0.6 && c.centerY <= p.bottom + ref * 0.6;
      if (!sameLine || c.left - p.right < -ref * 2) endRun();
    }
    if (pendingSpace && cur.isNotEmpty) spaceBefore.add(c);
    pendingSpace = false;
    cur.add(c);
  }
  endRun();

  // 2. Kata: dipecah pada spasi yang lebih lebar dari jarak huruf biasa,
  // atau pada celah tanpa spasi yang jauh lebih lebar (kolom lain). Huruf
  // renggang (tracking, mis. judul "R A P A T") tetap satu kata. Ukuran
  // acuan = tinggi kata/karakter terbesar (kotak tanda baca lebih pendek).
  // Celah sangat lebar (kolom lain) memisah lebih dulu, agar jarak huruf
  // biasa dihitung per bagian.
  final segments = <List<TextBox>>[];
  for (final run in runs) {
    var seg = <TextBox>[run.first];
    for (var k = 1; k < run.length; k++) {
      final ref = max(run[k].height, run[k - 1].height);
      if (run[k].left - run[k - 1].right > ref * 1.2) {
        segments.add(seg);
        seg = [];
      }
      seg.add(run[k]);
    }
    segments.add(seg);
  }

  final out = <TextBox>[];
  for (final run in segments) {
    final gaps = [
      for (var k = 1; k < run.length; k++)
        if (!spaceBefore.contains(run[k])) run[k].left - run[k - 1].right,
    ]..sort();
    final usual = gaps.length >= 3 ? max(0.0, gaps[gaps.length ~/ 2]) : 0.0;
    final buf = StringBuffer();
    double? l, t, r, b;
    void flush() {
      if (buf.isNotEmpty && l != null) {
        out.add(TextBox(buf.toString(), l!, t!, r!, b!));
      }
      buf.clear();
      l = t = r = b = null;
    }

    for (final c in run) {
      if (r != null) {
        final ref = max(b! - t!, c.height);
        final gap = c.left - r!;
        final split = spaceBefore.contains(c)
            ? gap > max(ref * 0.15, usual * 1.5)
            : gap > max(ref * 0.6, usual * 1.8);
        if (split) flush();
      }
      buf.write(c.text);
      l = l == null ? c.left : min(l!, c.left);
      t = t == null ? c.top : min(t!, c.top);
      r = r == null ? c.right : max(r!, c.right);
      b = b == null ? c.bottom : max(b!, c.bottom);
    }
    flush();
  }
  return out;
}
