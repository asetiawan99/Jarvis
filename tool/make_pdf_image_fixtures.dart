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
  stdout.writeln('Fixture PDF/foto dibuat di $dir');
}
