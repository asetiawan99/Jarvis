// Membuat file contoh PDF teks, PDF scan, dan foto tabel (isi fiktif)
// untuk uji impor Tahap C-2.
//
// Jalankan dari root repo:
//   dart run tool/make_pdf_image_fixtures.dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const rows = [
  ['Tanggal', 'Kegiatan', 'Jam'],
  ['01/12/2026', 'Rapat K3', '09.00-10.30'],
  ['03/12/2026', 'Inspeksi SP 21', '08.00-10.00'],
  ['15/12/2026', 'Servis motor', '16.00'],
];
const columnsX = [40.0, 170.0, 360.0];

/// PDF minimal dengan objek-objek [objects] (isi tanpa "n 0 obj").
Uint8List writePdf(List<List<int>> objects) {
  final out = BytesBuilder()..add(latin1.encode('%PDF-1.4\n'));
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(out.length);
    out
      ..add(latin1.encode('${i + 1} 0 obj\n'))
      ..add(objects[i])
      ..add(latin1.encode('\nendobj\n'));
  }
  final xref = out.length;
  final b = StringBuffer(
    'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n',
  );
  for (final o in offsets) {
    b.write('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  b.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
    'startxref\n$xref\n%%EOF\n',
  );
  out.add(latin1.encode(b.toString()));
  return out.toBytes();
}

List<int> s(String text) => latin1.encode(text);

Uint8List textPdf() {
  final content = StringBuffer();
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < rows[r].length; c++) {
      final y = 780 - r * 24;
      content.write(
        'BT /F1 12 Tf ${columnsX[c]} $y Td (${rows[r][c]}) Tj ET\n',
      );
    }
  }
  final stream = content.toString();
  return writePdf([
    s('<< /Type /Catalog /Pages 2 0 R >>'),
    s('<< /Type /Pages /Kids [3 0 R] /Count 1 >>'),
    s(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
      '/Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
    ),
    s('<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'),
    s('<< /Length ${stream.length} >>\nstream\n${stream}endstream'),
  ]);
}

/// Kalender bulanan fiktif (Desember 2026) seperti kalender pendidikan:
/// judul huruf renggang, kotak per tanggal, kotak merah = libur, tulisan
/// yang melebar beberapa hari, dan daftar di samping.
Uint8List calendarPdf() {
  final c = StringBuffer();
  const left = 30.0;
  const colW = 85.0;
  const gridTop = 470.0;
  const rowH = 85.0;
  const first = 2; // 1 Des 2026 = Selasa (Minggu di kolom pertama)
  int colOf(int d) => (first + d - 1) % 7;
  int rowOf(int d) => (first + d - 1) ~/ 7;
  double w(String t, double size, [double tc = 0]) =>
      t.length * size * 0.55 + t.length * tc;
  void text(
    String t,
    double x,
    double y,
    double size, {
    double tc = 0,
    bool white = false,
  }) {
    c.write(
      'BT ${white ? '1 g' : '0 g'} /F1 $size Tf $tc Tc '
      '${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} Td ($t) Tj ET\n',
    );
  }

  void fill(int d, String rgb) {
    final x = left + colOf(d) * colW;
    final y = gridTop - (rowOf(d) + 1) * rowH;
    c.write('$rgb rg $x $y $colW $rowH re f\n');
  }

  // Warna kotak: merah = libur, kuning = kegiatan.
  for (final d in [25, 26]) {
    fill(d, '1 0.2 0.2');
  }
  for (final d in [1, 2, 3, 5, 18, 19, 23]) {
    fill(d, '1 0.87 0.35');
  }
  // Garis grid.
  c.write('0.7 G 0.6 w\n');
  for (var r = 0; r < 5; r++) {
    for (var k = 0; k < 7; k++) {
      c.write(
        '${left + k * colW} ${gridTop - (r + 1) * rowH} $colW $rowH re S\n',
      );
    }
  }
  text('DESEMBER', 300, 540, 28, tc: 8);
  text('2026', 440, 505, 22);
  const days = ['MINGGU', 'SENIN', 'SELASA', 'RABU', 'KAMIS', 'JUMAT', 'SABTU'];
  for (var k = 0; k < 7; k++) {
    final x = left + k * colW + (colW - w(days[k], 7, 2)) / 2;
    text(days[k], x, gridTop + 6, 7, tc: 2);
  }
  for (var d = 1; d <= 31; d++) {
    final x = left + (colOf(d) + 1) * colW - 6 - w('$d', 11);
    final y = gridTop - rowOf(d) * rowH - 14;
    text('$d', x, y, 11, white: d == 25 || d == 26);
  }
  void cell(int d, List<String> lines, {bool white = false}) {
    for (var i = 0; i < lines.length; i++) {
      final x = left + colOf(d) * colW + (colW - w(lines[i], 9)) / 2;
      final y = gridTop - rowOf(d) * rowH - 40 - i * 11;
      text(lines[i], x, y, 9, white: white);
    }
  }

  void span(int from, int to, String t, double size) {
    final mid = left + (colOf(from) + colOf(to) + 1) * colW / 2;
    final y = gridTop - rowOf(from) * rowH - 48;
    text(t, mid - w(t, size) / 2, y, size);
  }

  span(1, 3, 'CLASSMEETING AKHIR SEMESTER', 13);
  cell(5, ['FINALISASI', 'RKA 2027']);
  cell(12, ['PEMBINAAN', 'SABTU']);
  span(18, 19, 'DISKUSI PERKEMBANGAN ANAK', 10);
  cell(23, ['PEMBAGIAN', 'RAPOR', '08.00-10.00']);
  cell(25, ['KELAHIRAN', 'YESUS'], white: true);
  cell(26, ['LIBUR', 'YAYASAN'], white: true);
  // Daftar di samping kalender.
  text('RAPAT EVENT', 660, 470, 8, tc: 2);
  text('8:', 665, 445, 13);
  text('Bagi Rapor', 665, 428, 13);
  text('17:', 665, 405, 13);
  text('Kokurikuler', 665, 388, 13);
  text('LATIHAN HAFLAH', 660, 350, 8, tc: 2);
  text('1.SENIN 7 DES', 665, 330, 13);
  text('2.RABU 9 DES', 665, 312, 13);

  final stream = c.toString();
  return writePdf([
    s('<< /Type /Catalog /Pages 2 0 R >>'),
    s('<< /Type /Pages /Kids [3 0 R] /Count 1 >>'),
    s(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 842 596] '
      '/Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
    ),
    s(
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
      '/Encoding /WinAnsiEncoding >>',
    ),
    s('<< /Length ${stream.length} >>\nstream\n${stream}endstream'),
  ]);
}

img.Image tableImage() {
  final image = img.Image(width: 1400, height: 420);
  img.fill(image, color: img.ColorRgb8(255, 255, 255));
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < rows[r].length; c++) {
      img.drawString(
        image,
        rows[r][c],
        font: img.arial48,
        x: 40 + (columnsX[c] * 2.4).round() - 96,
        y: 40 + r * 90,
        color: img.ColorRgb8(0, 0, 0),
      );
    }
  }
  return image;
}

Uint8List scanPdf(img.Image image) {
  final jpg = img.encodeJpg(image, quality: 92);
  final w = image.width;
  final h = image.height;
  // Halaman selebar gambar (pt) agar mudah.
  final content = 'q $w 0 0 $h 0 0 cm /Im1 Do Q\n';
  return writePdf([
    s('<< /Type /Catalog /Pages 2 0 R >>'),
    s('<< /Type /Pages /Kids [3 0 R] /Count 1 >>'),
    s(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $w $h] '
      '/Resources << /XObject << /Im1 4 0 R >> >> /Contents 5 0 R >>',
    ),
    [
      ...s(
        '<< /Type /XObject /Subtype /Image /Width $w /Height $h '
        '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode '
        '/Length ${jpg.length} >>\nstream\n',
      ),
      ...jpg,
      ...s('\nendstream'),
    ],
    s('<< /Length ${content.length} >>\nstream\n${content}endstream'),
  ]);
}

void main() {
  const dir = 'test/fixtures/import';
  Directory(dir).createSync(recursive: true);
  File('$dir/jadwal_teks.pdf').writeAsBytesSync(textPdf());
  final image = tableImage();
  File('$dir/jadwal_foto.png').writeAsBytesSync(img.encodePng(image));
  File('$dir/jadwal_scan.pdf').writeAsBytesSync(scanPdf(image));
  File('$dir/kalender_contoh.pdf').writeAsBytesSync(calendarPdf());
  stdout.writeln('Fixture PDF/foto dibuat di $dir');
}
