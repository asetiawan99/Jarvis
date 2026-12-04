import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/data/import/csv_reader.dart';
import 'package:jarvis/data/import/xlsx_reader.dart';
import 'package:jarvis/domain/import/sheet.dart';
import 'package:jarvis/domain/import/table_import.dart';
import 'package:jarvis/domain/models.dart';

/// Template jadwal di docs/template (dibuat tool/make_template.py) harus
/// selalu terbaca otomatis tanpa pemetaan manual.
void main() {
  void expectTemplate(SourceSheet sheet) {
    final m = guessTableMapping(sheet);
    expect(m.isComplete, isTrue);
    expect(
      (m.dateColumn, m.titleColumn, m.startColumn, m.categoryColumn),
      (0, 1, 2, 3),
    );
    expect(m.noteColumn, 4);
    final b = buildTableCandidates(sheet, m, zoneLabel: '');
    expect(b.needsDateOrder, isFalse, reason: 'tanggal tidak ambigu');
    expect(b.needsYear, isFalse);
    final c = b.candidates;
    expect(c, hasLength(8));
    expect(c.every((x) => x.problem == null), isTrue);
    expect(c[0].spec.allDay, isTrue);
    expect(c[0].spec.start, DateTime(2027, 1, 4));
    expect(c[0].spec.category, Category.pekerjaan);
    expect(c[1].spec.start, DateTime(2027, 1, 6, 13));
    expect(c[1].spec.end, DateTime(2027, 1, 6, 15));
    expect(c[2].spec.category, Category.kuliah);
    expect(c[3].spec.title, 'Servis motor');
    expect(c[3].spec.category, Category.pribadi);
    expect(c[4].spec.category, m.defaultCategory, reason: 'kategori kosong');
    expect(c[6].spec.category, Category.rapatKoordinasi);
    expect(c[7].spec.category, Category.bank);
  }

  test('template XLSX terbaca otomatis', () {
    final sheets = const XlsxReader().read(
      File('docs/template/template_jadwal.xlsx').readAsBytesSync(),
    );
    expect(sheets.map((s) => s.name), ['Jadwal', 'Petunjuk']);
    expectTemplate(sheets.first);
  });

  test('template CSV terbaca otomatis', () {
    final r = const CsvReader().read(
      File('docs/template/template_jadwal.csv').readAsBytesSync(),
      sheetName: 'template_jadwal',
    );
    expectTemplate(r.sheet);
  });
}
