import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';

import '../../domain/import/sheet.dart';

/// Encoding teks CSV yang bisa dipilih pengguna (PRD §13).
enum TextEncodingChoice {
  auto('Otomatis'),
  utf8('UTF-8'),
  utf16le('UTF-16 LE'),
  utf16be('UTF-16 BE'),
  latin1('Windows-1252 / Latin-1');

  const TextEncodingChoice(this.label);
  final String label;
}

/// Pemisah kolom CSV.
enum CsvDelimiter {
  auto('Otomatis', null),
  comma('Koma (,)', ','),
  semicolon('Titik koma (;)', ';'),
  tab('Tab', '\t'),
  pipe('Garis tegak (|)', '|');

  const CsvDelimiter(this.label, this.char);
  final String label;
  final String? char;
}

class CsvReadResult {
  const CsvReadResult({
    required this.sheet,
    required this.encoding,
    required this.delimiter,
  });

  final SourceSheet sheet;

  /// Encoding yang benar-benar dipakai (bukan "auto").
  final TextEncodingChoice encoding;
  final CsvDelimiter delimiter;
}

class CsvReader {
  const CsvReader({this.maxRows = 5000});

  final int maxRows;

  CsvReadResult read(
    Uint8List bytes, {
    required String sheetName,
    TextEncodingChoice encoding = TextEncodingChoice.auto,
    CsvDelimiter delimiter = CsvDelimiter.auto,
  }) {
    final (text, usedEncoding) = decode(bytes, encoding);
    final used = delimiter == CsvDelimiter.auto
        ? detectDelimiter(text)
        : delimiter;
    final rows = Csv(
      fieldDelimiter: used.char!,
      autoDetect: false,
      skipEmptyLines: false,
    ).decode(text);
    final cells = <List<CellValue>>[
      for (final r in rows.take(maxRows))
        [
          for (final v in r)
            v == null || v.toString().trim().isEmpty
                ? const EmptyCell()
                : TextCell(v.toString().trim()),
        ],
    ];
    // Buang baris kosong di akhir file.
    while (cells.isNotEmpty && cells.last.every((c) => c.isEmpty)) {
      cells.removeLast();
    }
    return CsvReadResult(
      sheet: SourceSheet(name: sheetName, rows: cells),
      encoding: usedEncoding,
      delimiter: used,
    );
  }

  static (String, TextEncodingChoice) decode(
    Uint8List bytes,
    TextEncodingChoice choice,
  ) {
    String utf16(Uint8List b, {required bool little, int skip = 0}) {
      final units = <int>[];
      for (var i = skip; i + 1 < b.length; i += 2) {
        units.add(little ? b[i] | (b[i + 1] << 8) : (b[i] << 8) | b[i + 1]);
      }
      return String.fromCharCodes(units);
    }

    final bom8 =
        bytes.length >= 3 &&
        bytes[0] == 0xEF &&
        bytes[1] == 0xBB &&
        bytes[2] == 0xBF;
    final bomLe = bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE;
    final bomBe = bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF;
    switch (choice) {
      case TextEncodingChoice.utf8:
        return (
          utf8.decode(bom8 ? bytes.sublist(3) : bytes, allowMalformed: true),
          choice,
        );
      case TextEncodingChoice.utf16le:
        return (utf16(bytes, little: true, skip: bomLe ? 2 : 0), choice);
      case TextEncodingChoice.utf16be:
        return (utf16(bytes, little: false, skip: bomBe ? 2 : 0), choice);
      case TextEncodingChoice.latin1:
        return (latin1.decode(bytes), choice);
      case TextEncodingChoice.auto:
        if (bom8) return decode(bytes, TextEncodingChoice.utf8);
        if (bomLe) return decode(bytes, TextEncodingChoice.utf16le);
        if (bomBe) return decode(bytes, TextEncodingChoice.utf16be);
        try {
          return (utf8.decode(bytes), TextEncodingChoice.utf8);
        } on FormatException {
          return (latin1.decode(bytes), TextEncodingChoice.latin1);
        }
    }
  }

  /// Pemisah yang paling konsisten di beberapa baris pertama.
  static CsvDelimiter detectDelimiter(String text) {
    final lines = const LineSplitter()
        .convert(text)
        .where((l) => l.trim().isNotEmpty)
        .take(20)
        .toList();
    if (lines.isEmpty) return CsvDelimiter.comma;
    var best = CsvDelimiter.comma;
    var bestScore = -1.0;
    for (final d in CsvDelimiter.values.skip(1)) {
      final counts = [for (final l in lines) _countOutsideQuotes(l, d.char!)];
      final first = counts.first;
      if (first == 0) continue;
      final consistent = counts.where((c) => c == first).length / counts.length;
      final score = consistent * 10 + first;
      if (score > bestScore) {
        bestScore = score;
        best = d;
      }
    }
    return best;
  }

  static int _countOutsideQuotes(String line, String ch) {
    var inQuotes = false;
    var n = 0;
    for (final c in line.split('')) {
      if (c == '"') inQuotes = !inQuotes;
      if (!inQuotes && c == ch) n++;
    }
    return n;
  }
}
