/// Sumber waktu aplikasi. Domain tidak memanggil `DateTime.now()` langsung
/// agar aturan waktu bisa diuji dengan jam tetap (PRD §8).
abstract interface class Clock {
  DateTime now();

  /// Label zona untuk ditampilkan, misalnya "WITA".
  ///
  /// Tahap A memakai singkatan zona dari sistem. ID IANA (mis. Asia/Makassar)
  /// baru dibaca di Tahap B karena memerlukan plugin platform.
  String get zoneLabel;
}

class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now();

  @override
  String get zoneLabel => DateTime.now().timeZoneName;
}

/// Jam tetap untuk pengujian dan screenshot.
class FixedClock implements Clock {
  FixedClock(this._now, {this.zoneLabel = 'WITA'});

  DateTime _now;

  @override
  final String zoneLabel;

  @override
  DateTime now() => _now;

  void set(DateTime value) => _now = value;
}

/// Tanggal kalender tanpa jam.
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Senin pada minggu yang memuat [day]. Minggu dimulai hari Senin.
DateTime startOfWeek(DateTime day) {
  final d = dateOnly(day);
  return DateTime(d.year, d.month, d.day - (d.weekday - DateTime.monday));
}

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

String _two(int v) => v.toString().padLeft(2, '0');

/// Jam lokal sebagai teks yang bisa diurutkan: `yyyy-MM-ddTHH:mm:ss`.
/// Dipakai database agar jam kegiatan tidak bergeser saat zona berubah.
String localKey(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}-${_two(t.month)}-${_two(t.day)}'
    'T${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';

/// Kebalikan [localKey]; menghasilkan DateTime lokal (bukan UTC).
DateTime parseLocalKey(String key) {
  final y = int.parse(key.substring(0, 4));
  final mo = int.parse(key.substring(5, 7));
  final d = int.parse(key.substring(8, 10));
  final h = key.length > 11 ? int.parse(key.substring(11, 13)) : 0;
  final mi = key.length > 14 ? int.parse(key.substring(14, 16)) : 0;
  final s = key.length > 17 ? int.parse(key.substring(17, 19)) : 0;
  return DateTime(y, mo, d, h, mi, s);
}
