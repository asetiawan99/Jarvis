import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../../domain/import/date_text.dart';
import '../../domain/import/sheet.dart';

class XlsxReadException implements Exception {
  const XlsxReadException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Pembaca XLSX minimal: nilai sel saja, tanpa menjalankan formula.
///
/// Sel berformula dibaca dari nilai tersimpan (`<v>`) di file. Tanggal
/// dikenali dari format angka sel (styles.xml). Makro tidak dibaca.
class XlsxReader {
  const XlsxReader({this.maxRows = 5000, this.maxColumns = 400});

  /// Batas pengaman agar file raksasa tidak membekukan HP.
  final int maxRows;
  final int maxColumns;

  List<SourceSheet> read(Uint8List bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } on Object {
      throw const XlsxReadException('File Excel rusak atau bukan .xlsx.');
    }
    String? text(String path) {
      final f = archive.findFile(path);
      if (f == null) return null;
      return String.fromCharCodes(f.content);
    }

    String? utf8Text(String path) {
      final f = archive.findFile(path);
      if (f == null) return null;
      return _decodeUtf8(f.content);
    }

    final workbookXml = utf8Text('xl/workbook.xml');
    if (workbookXml == null) {
      throw const XlsxReadException('Isi workbook tidak ditemukan.');
    }
    final shared = _sharedStrings(utf8Text('xl/sharedStrings.xml'));
    final dateStyles = _dateStyles(utf8Text('xl/styles.xml'));
    final rels = _relationships(text('xl/_rels/workbook.xml.rels'));

    final workbook = XmlDocument.parse(workbookXml);
    final date1904 = workbook
        .findAllElements('workbookPr')
        .any(
          (e) =>
              e.getAttribute('date1904') == '1' ||
              e.getAttribute('date1904') == 'true',
        );
    final sheets = <SourceSheet>[];
    for (final s in workbook.findAllElements('sheet')) {
      final name = s.getAttribute('name') ?? 'Sheet${sheets.length + 1}';
      final rid =
          s.getAttribute('r:id') ??
          s.attributes
              .where((a) => a.name.local == 'id')
              .map((a) => a.value)
              .firstOrNull;
      final target = rels[rid];
      if (target == null) continue;
      final path = target.startsWith('/')
          ? target.substring(1)
          : 'xl/${target.replaceFirst('./', '')}';
      final xml = utf8Text(path);
      if (xml == null) continue;
      sheets.add(
        SourceSheet(
          name: name,
          rows: _rows(xml, shared, dateStyles, date1904: date1904),
        ),
      );
    }
    if (sheets.isEmpty) {
      throw const XlsxReadException('Tidak ada sheet yang bisa dibaca.');
    }
    return sheets;
  }

  static String _decodeUtf8(List<int> bytes) {
    try {
      return const Utf8Decoder().convert(bytes);
    } on FormatException {
      return String.fromCharCodes(bytes);
    }
  }

  static Map<String?, String> _relationships(String? xml) {
    if (xml == null) return {};
    final doc = XmlDocument.parse(xml);
    return {
      for (final r in doc.findAllElements('Relationship'))
        r.getAttribute('Id'): r.getAttribute('Target') ?? '',
    };
  }

  static List<String> _sharedStrings(String? xml) {
    if (xml == null) return const [];
    final doc = XmlDocument.parse(xml);
    return [
      for (final si in doc.findAllElements('si'))
        si.findAllElements('t').map((t) => t.innerText).join(),
    ];
  }

  /// Indeks gaya sel (cellXfs) yang memakai format tanggal/jam.
  /// Nilai: (punya tanggal, punya jam).
  static Map<int, (bool, bool)> _dateStyles(String? xml) {
    if (xml == null) return {};
    final doc = XmlDocument.parse(xml);
    final custom = <int, String>{
      for (final f in doc.findAllElements('numFmt'))
        int.tryParse(f.getAttribute('numFmtId') ?? '') ?? -1:
            f.getAttribute('formatCode') ?? '',
    };
    (bool, bool)? kindOf(int id) {
      if (id >= 14 && id <= 17) return (true, false);
      if (id == 22) return (true, true);
      if ((id >= 18 && id <= 21) || (id >= 45 && id <= 47)) {
        return (false, true);
      }
      final code = custom[id];
      if (code == null) return null;
      // Buang teks berkutip dan warna/kondisi dalam kurung siku.
      final c = code
          .replaceAll(RegExp(r'"[^"]*"'), '')
          .replaceAll(RegExp(r'\[[^\]]*\]'), '')
          .toLowerCase();
      final hasDate =
          RegExp('[dy]').hasMatch(c) ||
          (c.contains('m') && !c.contains('h') && !c.contains('s'));
      final hasTime = c.contains('h') || c.contains('s');
      if (!hasDate && !hasTime) return null;
      return (hasDate, hasTime);
    }

    final result = <int, (bool, bool)>{};
    final cellXfs = doc.findAllElements('cellXfs').firstOrNull;
    if (cellXfs == null) return result;
    var i = 0;
    for (final xf in cellXfs.findElements('xf')) {
      final id = int.tryParse(xf.getAttribute('numFmtId') ?? '') ?? 0;
      final kind = kindOf(id);
      if (kind != null) result[i] = kind;
      i++;
    }
    return result;
  }

  List<List<CellValue>> _rows(
    String xml,
    List<String> shared,
    Map<int, (bool, bool)> dateStyles, {
    required bool date1904,
  }) {
    final doc = XmlDocument.parse(xml);
    final rows = <List<CellValue>>[];
    for (final row in doc.findAllElements('row')) {
      final r =
          (int.tryParse(row.getAttribute('r') ?? '') ?? rows.length + 1) - 1;
      if (r >= maxRows) break;
      while (rows.length <= r) {
        rows.add(<CellValue>[]);
      }
      final cells = rows[r];
      var nextCol = 0;
      for (final c in row.findElements('c')) {
        final ref = c.getAttribute('r');
        final col = ref == null
            ? nextCol
            : columnIndex(RegExp('^[A-Z]+').firstMatch(ref)?[0] ?? 'A');
        nextCol = col + 1;
        if (col >= maxColumns) continue;
        while (cells.length <= col) {
          cells.add(const EmptyCell());
        }
        cells[col] = _cell(c, shared, dateStyles, date1904: date1904);
      }
    }
    return rows;
  }

  static CellValue _cell(
    XmlElement c,
    List<String> shared,
    Map<int, (bool, bool)> dateStyles, {
    required bool date1904,
  }) {
    final type = c.getAttribute('t');
    final style = int.tryParse(c.getAttribute('s') ?? '') ?? 0;
    // Nilai tersimpan; elemen <f> (formula) diabaikan, tidak dijalankan.
    final v = c.findElements('v').firstOrNull?.innerText;
    switch (type) {
      case 's':
        final i = int.tryParse(v ?? '');
        return i == null || i >= shared.length
            ? const EmptyCell()
            : TextCell(shared[i]);
      case 'inlineStr':
        return TextCell(c.findAllElements('t').map((t) => t.innerText).join());
      case 'str':
        return v == null ? const EmptyCell() : TextCell(v);
      case 'b':
        return TextCell(v == '1' ? 'TRUE' : 'FALSE');
      case 'e':
        return const EmptyCell(); // sel error (#REF!, dll.)
      case 'd':
        final d = v == null ? null : DateTime.tryParse(v);
        return d == null ? const EmptyCell() : DateCell(d);
    }
    if (v == null || v.isEmpty) return const EmptyCell();
    final n = double.tryParse(v);
    if (n == null) return TextCell(v);
    final kind = dateStyles[style];
    if (kind != null) {
      final serial = date1904 ? n + 1462 : n;
      final (hasDate, hasTime) = kind;
      if (!hasDate) {
        final minutes = ((n - n.floor()) * 24 * 60).round();
        return DateCell(
          DateTime(2000, 1, 1, (minutes ~/ 60) % 24, minutes % 60),
          hasDate: false,
          hasTime: true,
        );
      }
      return DateCell(
        excelSerialToDate(serial),
        hasTime: hasTime && n != n.floorToDouble(),
      );
    }
    return NumberCell(n);
  }
}
