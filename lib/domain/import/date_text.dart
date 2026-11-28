import 'sheet.dart';

/// Urutan tanggal untuk teks seperti 01/02/2027 (PRD §13: yang ambigu wajib
/// diputuskan pengguna sebelum disimpan).
enum DateOrder {
  dmy('Hari/Bulan/Tahun (01/02 = 1 Februari)'),
  mdy('Bulan/Hari/Tahun (01/02 = 2 Januari)');

  const DateOrder(this.label);
  final String label;
}

/// Hasil membaca tanggal dari sel/teks.
class ParsedDate {
  const ParsedDate({
    this.year,
    this.month,
    this.day,
    this.hour,
    this.minute,
    this.ambiguousOrder = false,
  });

  /// Null bila teks tidak memuat tahun (wajib dipilih pengguna).
  final int? year;
  final int? month;
  final int? day;

  /// Jam bila sel memuat tanggal + jam.
  final int? hour;
  final int? minute;

  /// Dua angka pertama sama-sama ≤ 12 sehingga urutan hari/bulan tidak jelas.
  final bool ambiguousOrder;

  bool get isValid => month != null && day != null;
  bool get missingYear => year == null;

  DateTime? resolve({int? assumedYear}) {
    final y = year ?? assumedYear;
    if (y == null || month == null || day == null) return null;
    final d = DateTime(y, month!, day!);
    // Tolak tanggal yang "meluber" (31/02 → 3 Maret).
    if (d.month != month || d.day != day) return null;
    return d;
  }
}

const _months = {
  'jan': 1,
  'januari': 1,
  'january': 1,
  'feb': 2,
  'februari': 2,
  'february': 2,
  'peb': 2,
  'mar': 3,
  'maret': 3,
  'march': 3,
  'apr': 4,
  'april': 4,
  'mei': 5,
  'may': 5,
  'jun': 6,
  'juni': 6,
  'june': 6,
  'jul': 7,
  'juli': 7,
  'july': 7,
  'agu': 8,
  'agt': 8,
  'ags': 8,
  'agustus': 8,
  'aug': 8,
  'august': 8,
  'sep': 9,
  'sept': 9,
  'september': 9,
  'okt': 10,
  'oktober': 10,
  'oct': 10,
  'october': 10,
  'nov': 11,
  'nop': 11,
  'november': 11,
  'nopember': 11,
  'des': 12,
  'desember': 12,
  'dec': 12,
  'december': 12,
};

int _year(String s) {
  final v = int.parse(s);
  return s.length <= 2 ? 2000 + v : v;
}

/// Membaca tanggal dari teks. [order] dipakai untuk pola angka d/m/y.
/// Mengembalikan null bila tidak dikenali sebagai tanggal.
ParsedDate? parseDateText(String input, {DateOrder order = DateOrder.dmy}) {
  final s = input.trim().toLowerCase();
  if (s.isEmpty) return null;
  final time = _trailingTime(s);

  // ISO: 2026-11-28 (opsional jam).
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s);
  if (iso != null) {
    return ParsedDate(
      year: int.parse(iso[1]!),
      month: int.parse(iso[2]!),
      day: int.parse(iso[3]!),
      hour: time?.$1,
      minute: time?.$2,
    );
  }

  // Angka: 28/11/2026, 28-11-26, 28.11.2026, 28/11 (tanpa tahun).
  final num = RegExp(
    r'(?:^|[^\d])(\d{1,2})[\/\-.](\d{1,2})(?:[\/\-.](\d{4}|\d{2}))?(?![\d:])',
  ).firstMatch(s);
  if (num != null && !_looksLikeTimeOnly(s)) {
    final a = int.parse(num[1]!);
    final b = int.parse(num[2]!);
    final y = num[3] == null ? null : _year(num[3]!);
    final ambiguous = a <= 12 && b <= 12 && a != b;
    final (d, m) = order == DateOrder.dmy ? (a, b) : (b, a);
    if (m < 1 || m > 12 || d < 1 || d > 31) {
      // Urutan lain mungkin valid (mis. 13/01 hanya cocok d/m).
      final (d2, m2) = (m, d);
      if (m2 < 1 || m2 > 12 || d2 < 1 || d2 > 31) return null;
      return ParsedDate(
        year: y,
        month: m2,
        day: d2,
        hour: time?.$1,
        minute: time?.$2,
      );
    }
    return ParsedDate(
      year: y,
      month: m,
      day: d,
      hour: time?.$1,
      minute: time?.$2,
      ambiguousOrder: ambiguous,
    );
  }

  // Nama bulan: "28 Nov 2026", "Sen, 28 November", "28-Des-26".
  final named = RegExp(
    r'(\d{1,2})[\s\-]+([a-z]{3,9})\.?(?:[\s\-,]+(\d{4}|\d{2}))?(?!\d)',
  ).firstMatch(s);
  if (named != null) {
    final month = _months[named[2]!];
    if (month != null) {
      return ParsedDate(
        year: named[3] == null ? null : _year(named[3]!),
        month: month,
        day: int.parse(named[1]!),
        hour: time?.$1,
        minute: time?.$2,
      );
    }
  }
  return null;
}

bool _looksLikeTimeOnly(String s) =>
    RegExp(r'^\d{1,2}[.:]\d{2}(\s*(wib|wita|wit))?$').hasMatch(s);

(int, int)? _trailingTime(String s) {
  final m = RegExp(r'(\d{1,2})[:.](\d{2})\s*(wib|wita|wit)?$').firstMatch(s);
  if (m == null) return null;
  // Hindari menganggap "28.11" (tanggal) sebagai jam.
  final before = s.substring(0, m.start);
  if (!RegExp(r'\s$').hasMatch(before)) return null;
  final h = int.parse(m[1]!);
  final min = int.parse(m[2]!);
  if (h > 23 || min > 59) return null;
  return (h, min);
}

/// Jam dari teks: "07.00", "7:30", "0700", "07.00 WIB", "7".
(int, int)? parseTimeText(String input) {
  final s = input.trim().toLowerCase().replaceAll(
    RegExp(r'\s*(wib|wita|wit)$'),
    '',
  );
  if (s.isEmpty) return null;
  var m = RegExp(r'^(\d{1,2})[.:](\d{2})$').firstMatch(s);
  m ??= RegExp(r'^(\d{2})(\d{2})$').firstMatch(s);
  if (m != null) {
    final h = int.parse(m[1]!);
    final min = int.parse(m[2]!);
    if (h > 24 || min > 59) return null;
    return (h == 24 ? 0 : h, min);
  }
  final hOnly = RegExp(r'^(\d{1,2})$').firstMatch(s);
  if (hOnly != null) {
    final h = int.parse(hOnly[1]!);
    return h <= 23 ? (h, 0) : null;
  }
  return null;
}

/// Rentang jam: "07.00-15.00", "07:00 – 15:00", "23.00 s/d 07.00".
((int, int), (int, int)?)? parseTimeRange(String input) {
  final parts = input
      .split(RegExp(r'\s*(?:-|–|—|s/d|sd|sampai|hingga|to)\s*'))
      .where((p) => p.trim().isNotEmpty)
      .toList();
  if (parts.isEmpty || parts.length > 2) return null;
  final start = parseTimeText(parts.first);
  if (start == null) return null;
  if (parts.length == 1) return (start, null);
  final end = parseTimeText(parts[1]);
  if (end == null) return null;
  return (start, end);
}

/// Jam dari sel: DateCell berjam, angka pecahan Excel (0.2916 = 07.00),
/// atau teks.
(int, int)? timeOfCell(CellValue cell) {
  switch (cell) {
    case DateCell(:final value, :final hasTime) when hasTime:
      return (value.hour, value.minute);
    case NumberCell(:final value) when value >= 0 && value < 1:
      final minutes = (value * 24 * 60).round();
      return ((minutes ~/ 60) % 24, minutes % 60);
    case TextCell(:final text):
      return parseTimeText(text);
    default:
      return null;
  }
}

/// Tanggal dari sel: DateCell, nomor seri Excel (jika [serialDates]), atau
/// teks.
ParsedDate? dateOfCell(
  CellValue cell, {
  DateOrder order = DateOrder.dmy,
  bool serialDates = false,
}) {
  switch (cell) {
    case DateCell(:final value, :final hasDate, :final hasTime) when hasDate:
      return ParsedDate(
        year: value.year,
        month: value.month,
        day: value.day,
        hour: hasTime ? value.hour : null,
        minute: hasTime ? value.minute : null,
      );
    case NumberCell(:final value) when serialDates && value > 20000:
      final d = excelSerialToDate(value);
      return ParsedDate(year: d.year, month: d.month, day: d.day);
    case TextCell(:final text):
      return parseDateText(text, order: order);
    default:
      return null;
  }
}

/// Nomor seri tanggal Excel (sistem 1900) → DateTime lokal.
DateTime excelSerialToDate(double serial) {
  final days = serial.floor();
  final fraction = serial - days;
  final base = DateTime.utc(1899, 12, 30).add(Duration(days: days));
  final minutes = (fraction * 24 * 60).round();
  return DateTime(base.year, base.month, base.day, minutes ~/ 60, minutes % 60);
}
