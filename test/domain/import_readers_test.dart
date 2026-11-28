import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/data/import/csv_reader.dart';
import 'package:jarvis/data/import/xlsx_reader.dart';
import 'package:jarvis/domain/import/date_text.dart';
import 'package:jarvis/domain/import/file_check.dart';
import 'package:jarvis/domain/import/sheet.dart';
import 'package:jarvis/domain/import_models.dart';

Uint8List fixture(String name) =>
    File('test/fixtures/import/$name').readAsBytesSync();

/// XLSX buatan tangan: sel berformula dengan nilai tersimpan.
Uint8List formulaWorkbook() {
  final a = Archive();
  void add(String path, String text) {
    final bytes = utf8.encode(text);
    a.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  add('[Content_Types].xml', '<Types/>');
  add(
    'xl/workbook.xml',
    '<workbook xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="Data" sheetId="1" r:id="rId1"/></sheets></workbook>',
  );
  add(
    'xl/_rels/workbook.xml.rels',
    '<Relationships><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>',
  );
  add(
    'xl/styles.xml',
    '<styleSheet><cellXfs count="2"><xf numFmtId="0"/><xf numFmtId="14"/></cellXfs></styleSheet>',
  );
  add(
    'xl/worksheets/sheet1.xml',
    '<worksheet><sheetData>'
        '<row r="1"><c r="A1" s="1"><v>46357</v></c>'
        '<c r="B1" s="1"><f>A1+1</f><v>46358</v></c>'
        '<c r="C1" t="str"><f>"Shift "&amp;"pagi"</f><v>Shift pagi</v></c>'
        '<c r="D1" t="e"><f>1/0</f><v>#DIV/0!</v></c>'
        '<c r="F1" t="inlineStr"><is><t>teks</t></is></c></row>'
        '</sheetData></worksheet>',
  );
  return Uint8List.fromList(ZipEncoder().encode(a));
}

void main() {
  group('pemeriksaan file', () {
    test('format dikenali dari isi', () {
      expect(
        checkImportFile('a.xlsx', fixture('roster_mendatar.xlsx')).format,
        ImportFormat.xlsx,
      );
      expect(
        checkImportFile('k.ics', fixture('kuliah.ics')).format,
        ImportFormat.ics,
      );
      expect(
        checkImportFile('j.csv', fixture('jadwal_latin1.csv')).format,
        ImportFormat.csv,
      );
      // Ekstensi salah tetap dikenali dari isi.
      expect(
        checkImportFile('salah.txt', fixture('kuliah.ics')).format,
        ImportFormat.ics,
      );
    });

    test(
      'XLS lama, XLSM, PDF/foto (C-2), kosong, dan terlalu besar ditolak',
      () {
        expect(
          checkImportFile('lama.xls', fixture('lama.xls')).rejection,
          contains('XLS lama'),
        );
        expect(
          checkImportFile('m.xlsm', fixture('makro.xlsm')).rejection,
          contains('makro'),
        );
        expect(
          checkImportFile(
            'a.pdf',
            Uint8List.fromList(utf8.encode('%PDF-1.7')),
          ).rejection,
          contains('C-2'),
        );
        expect(
          checkImportFile(
            'f.jpg',
            Uint8List.fromList([0xFF, 0xD8, 0xFF, 0]),
          ).rejection,
          contains('C-2'),
        );
        expect(checkImportFile('x.csv', Uint8List(0)).accepted, isFalse);
        expect(
          checkImportFile(
            'besar.csv',
            Uint8List(ImportLimits.maxFileMb * 1024 * 1024 + 1),
          ).rejection,
          contains('20 MB'),
        );
        expect(
          checkImportFile(
            'foto.heic',
            Uint8List.fromList([0, 0, 0, 0]),
          ).rejection,
          contains('HEIC'),
        );
      },
    );
  });

  group('XLSX', () {
    test('roster: tanggal header dibaca sebagai tanggal', () {
      final sheets = const XlsxReader().read(fixture('roster_mendatar.xlsx'));
      expect(sheets.map((s) => s.name), ['Roster Des 2026', 'Catatan']);
      final s = sheets.first;
      final header = s.cell(1, 2);
      expect(header, isA<DateCell>());
      expect((header as DateCell).value, DateTime(2026, 12, 1));
      expect(s.cell(2, 0).display, 'Andi');
      expect(s.cell(2, 2).display, 'S');
      expect(s.locationOf(2, 2), 'Roster Des 2026!C3');
    });

    test('formula tidak dijalankan: yang dibaca nilai tersimpan', () {
      final s = const XlsxReader().read(formulaWorkbook()).single;
      expect((s.cell(0, 0) as DateCell).value, DateTime(2026, 12, 1));
      expect((s.cell(0, 1) as DateCell).value, DateTime(2026, 12, 2));
      expect(s.cell(0, 2).display, 'Shift pagi');
      expect(s.cell(0, 3).isEmpty, isTrue, reason: 'sel error diabaikan');
      expect(s.cell(0, 4).isEmpty, isTrue);
      expect(s.cell(0, 5).display, 'teks');
    });

    test('file rusak ditolak dengan pesan', () {
      expect(
        () => const XlsxReader().read(Uint8List.fromList([1, 2, 3])),
        throwsA(isA<XlsxReadException>()),
      );
    });
  });

  group('CSV', () {
    test('BOM UTF-8, titik koma, dan tanda kutip', () {
      final r = const CsvReader().read(
        fixture('jadwal_semicolon_bom.csv'),
        sheetName: 'jadwal',
      );
      expect(r.encoding, TextEncodingChoice.utf8);
      expect(r.delimiter, CsvDelimiter.semicolon);
      expect(r.sheet.cell(0, 0).display, 'Tanggal', reason: 'BOM dibuang');
      expect(r.sheet.cell(1, 4).display, 'Ruang rapat; lantai 2');
      expect(r.sheet.rowCount, 4);
    });

    test('Latin-1 dikenali otomatis; encoding bisa dipilih', () {
      final auto = const CsvReader().read(
        fixture('jadwal_latin1.csv'),
        sheetName: 'x',
      );
      expect(auto.encoding, TextEncodingChoice.latin1);
      expect(auto.sheet.cell(1, 1).display, 'Café dengan klien');
      final forced = const CsvReader().read(
        fixture('jadwal_latin1.csv'),
        sheetName: 'x',
        encoding: TextEncodingChoice.utf8,
      );
      expect(forced.sheet.cell(1, 1).display, isNot('Café dengan klien'));
    });
  });

  group('tanggal dan jam', () {
    test('urutan ambigu ditandai, tidak ditebak diam-diam', () {
      final p = parseDateText('01/02/2027')!;
      expect(p.ambiguousOrder, isTrue);
      expect(p.resolve(), DateTime(2027, 2, 1));
      expect(
        parseDateText('01/02/2027', order: DateOrder.mdy)!.resolve(),
        DateTime(2027, 1, 2),
      );
      expect(parseDateText('13/02/2027')!.ambiguousOrder, isFalse);
      expect(parseDateText('02/02/2027')!.ambiguousOrder, isFalse);
    });

    test('tanpa tahun wajib dipilih', () {
      final p = parseDateText('Sen, 28 Des')!;
      expect(p.missingYear, isTrue);
      expect(p.resolve(), isNull);
      expect(p.resolve(assumedYear: 2026), DateTime(2026, 12, 28));
    });

    test('format umum Indonesia dan ISO', () {
      expect(
        parseDateText('28 November 2026')!.resolve(),
        DateTime(2026, 11, 28),
      );
      expect(parseDateText('2026-11-28')!.resolve(), DateTime(2026, 11, 28));
      expect(parseDateText('28-11-26')!.resolve(), DateTime(2026, 11, 28));
      expect(parseDateText('31/02/2026')!.resolve(), isNull);
      expect(parseDateText('Basis Data'), isNull);
    });

    test('jam dan rentang jam', () {
      expect(parseTimeText('07.00'), (7, 0));
      expect(parseTimeText('7:30 WIB'), (7, 30));
      expect(parseTimeText('0700'), (7, 0));
      expect(parseTimeText('25.00'), isNull);
      expect(parseTimeRange('23.00 - 07.00'), ((23, 0), (7, 0)));
      expect(parseTimeRange('08.00 s/d 09.40'), ((8, 0), (9, 40)));
      expect(timeOfCell(const NumberCell(0.29166666)), (7, 0));
    });
  });
}
