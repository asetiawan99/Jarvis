import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/import/hocr.dart';
import 'package:jarvis/domain/import/layout_table.dart';
import 'package:jarvis/domain/import/roster_import.dart';
import 'package:jarvis/domain/import/table_import.dart';

/// Kotak kata pada baris [row] mulai dari x tertentu (tinggi 10).
TextBox word(String t, double x, int row, {double jitter = 0}) => TextBox(
  t,
  x,
  20.0 * row + jitter,
  x + t.length * 5.0,
  20.0 * row + 10 + jitter,
);

void main() {
  test('kata disusun menjadi baris dan kolom tabel', () {
    final sheet = layoutToSheet([
      word('Tanggal', 10, 0),
      word('Mata', 120, 0),
      word('Kuliah', 147, 0),
      word('Jam', 300, 0),
      word('01/12/2026', 10, 1, jitter: 2),
      word('Basis', 120, 1),
      word('Data', 148, 1, jitter: -1),
      word('08.00-09.40', 300, 1),
      word('02/12/2026', 10, 2),
      word('RPL', 120, 2),
      // Jam kosong di baris ini.
    ], name: 'Hal 1');
    expect(sheet.rowCount, 3);
    expect(sheet.cell(0, 1).display, 'Mata Kuliah');
    expect(sheet.cell(1, 0).display, '01/12/2026');
    expect(sheet.cell(1, 1).display, 'Basis Data');
    expect(sheet.cell(1, 2).display, '08.00-09.40');
    expect(sheet.cell(2, 2).isEmpty, isTrue);

    final m = guessTableMapping(sheet);
    expect(m.titleColumn, 1);
    expect(m.dateColumn, 0);
    final b = buildTableCandidates(sheet, m, zoneLabel: '');
    expect(b.candidates.first.spec.title, 'Basis Data');
    expect(b.candidates.first.spec.start, DateTime(2026, 12, 1, 8));
  });

  test('roster hasil OCR tetap dikenali sebagai roster', () {
    final boxes = <TextBox>[word('Nama', 10, 0)];
    for (var d = 1; d <= 7; d++) {
      boxes.add(word('$d/12', 60.0 + d * 40, 0));
    }
    boxes.add(word('Andi', 10, 1));
    for (var d = 1; d <= 7; d++) {
      boxes.add(word(d.isEven ? 'M' : 'S', 60.0 + d * 40, 1));
    }
    final sheet = layoutToSheet(boxes, name: 'Foto');
    final m = guessRosterMapping(sheet)!;
    expect(m.dateRow, 0);
    expect(m.firstDateColumn, 1);
    expect(rosterNames(sheet, m), ['Andi']);
  });

  test('teks PDF per karakter: y dibalik, spasi memisah kata', () {
    final rects = <({double left, double top, double right, double bottom})>[];
    const text = 'Rapat K3';
    for (var i = 0; i < text.length; i++) {
      rects.add((
        left: 10.0 + i * 6,
        top: 790.0,
        right: 15.0 + i * 6,
        bottom: 780.0,
      ));
    }
    final words = wordsFromChars(text, rects, pageHeight: 800);
    expect(words.map((w) => w.text), ['Rapat', 'K3']);
    expect(words.first.top, 10);
    expect(words.first.bottom, 20);
  });

  test('hOCR Tesseract dibaca menjadi kotak kata', () {
    const hocr = '''
<div class="ocr_page">
 <span class="ocr_line" title="bbox 10 10 200 30">
  <span class="ocrx_word" title="bbox 10 10 60 30; x_wconf 91">Shift</span>
  <span class="ocrx_word" title="bbox 70 10 120 30; x_wconf 88">pagi</span>
  <span class="ocrx_word" title="bbox 130 10 140 30; x_wconf 10"> </span>
 </span>
</div>''';
    final words = parseHocrWords(hocr);
    expect(words.map((w) => w.text), ['Shift', 'pagi']);
    expect(words.first.right, 60);
    expect(parseHocrWords('<rusak'), isEmpty);
  });

  test('tanda baca berkotak pendek tidak memecah kata (09.00-10.30)', () {
    const text = '09.00-10.30';
    final rects = <({double left, double top, double right, double bottom})>[];
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      final isDot = ch == '.';
      final isDash = ch == '-';
      rects.add((
        left: 10.0 + i * 6,
        // Titik hanya setinggi 1,5 pt di garis dasar; strip di tengah.
        top: isDot ? 781.5 : (isDash ? 785.0 : 789.0),
        right: 14.0 + i * 6,
        bottom: isDash ? 784.0 : 780.0,
      ));
    }
    final words = wordsFromChars(text, rects, pageHeight: 800);
    expect(words.map((w) => w.text), ['09.00-10.30']);
  });

  test('huruf renggang + spasi buatan pembaca PDF tetap satu kata', () {
    // "RAPAT EVENT" dengan tracking 4 pt; pembaca menyisipkan spasi palsu
    // di "EVE NT" (celah sama dengan huruf lain), spasi asli lebih lebar.
    const text = 'RAPAT EVE NT Bagi Rapor';
    // Lebar tambahan tiap spasi: asli (6), buatan (0), kolom lain (40),
    // spasi biasa teks rapat (3).
    const spaceExtra = [6.0, 0.0, 40.0, 3.0];
    final rects = <({double left, double top, double right, double bottom})>[];
    var x = 0.0;
    var spaces = 0;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      final small = i >= 13;
      if (ch == ' ') {
        rects.add((left: x, top: 790.0, right: x, bottom: 780.0));
        x += spaceExtra[spaces++];
        continue;
      }
      rects.add((left: x, top: 790.0, right: x + 6, bottom: 780.0));
      x += 6 + (small ? 0.5 : 4);
    }
    final words = wordsFromChars(text, rects, pageHeight: 800);
    expect(words.map((w) => w.text), ['RAPAT', 'EVENT', 'Bagi', 'Rapor']);
  });
}
