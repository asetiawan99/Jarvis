/// Isi tabel mentah dari file (sheet XLSX, CSV, atau kelak tabel PDF/OCR).
/// Nilai disimpan apa adanya; formula TIDAK pernah dijalankan — yang dibaca
/// hanya nilai hasil tersimpan (cache) di file (PRD §13).
sealed class CellValue {
  const CellValue();

  /// Teks yang ditampilkan di pratinjau.
  String get display;

  bool get isEmpty => false;
}

class EmptyCell extends CellValue {
  const EmptyCell();

  @override
  String get display => '';

  @override
  bool get isEmpty => true;
}

class TextCell extends CellValue {
  const TextCell(this.text);

  final String text;

  @override
  String get display => text;

  @override
  bool get isEmpty => text.trim().isEmpty;
}

class NumberCell extends CellValue {
  const NumberCell(this.value);

  final double value;

  @override
  String get display => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}

/// Tanggal/jam dari sel yang diformat tanggal di Excel.
class DateCell extends CellValue {
  const DateCell(this.value, {this.hasDate = true, this.hasTime = false});

  final DateTime value;
  final bool hasDate;
  final bool hasTime;

  @override
  String get display {
    String two(int v) => v.toString().padLeft(2, '0');
    final d = '${two(value.day)}/${two(value.month)}/${value.year}';
    final t = '${two(value.hour)}.${two(value.minute)}';
    if (hasDate && hasTime) return '$d $t';
    return hasTime ? t : d;
  }
}

class SourceSheet {
  const SourceSheet({required this.name, required this.rows});

  final String name;

  /// Baris-baris sel (indeks 0). Baris boleh tidak sama panjang.
  final List<List<CellValue>> rows;

  int get rowCount => rows.length;

  int get columnCount => rows.fold(0, (m, r) => r.length > m ? r.length : m);

  CellValue cell(int row, int col) {
    if (row < 0 || row >= rows.length) return const EmptyCell();
    final r = rows[row];
    if (col < 0 || col >= r.length) return const EmptyCell();
    return r[col];
  }

  /// Lokasi sel untuk ditampilkan dan dilacak, mis. "Roster!D4".
  String locationOf(int row, int col) => '$name!${columnName(col)}${row + 1}';

  bool get isEmpty => rows.every((r) => r.every((c) => c.isEmpty));
}

/// 0 → A, 25 → Z, 26 → AA.
String columnName(int index) {
  var n = index + 1;
  final buf = StringBuffer();
  while (n > 0) {
    final rem = (n - 1) % 26;
    buf.write(String.fromCharCode(65 + rem));
    n = (n - 1) ~/ 26;
  }
  return buf.toString().split('').reversed.join();
}

/// "A" → 0, "AA" → 26.
int columnIndex(String letters) {
  var n = 0;
  for (final c in letters.toUpperCase().codeUnits) {
    n = n * 26 + (c - 64);
  }
  return n - 1;
}
