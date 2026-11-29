import '../../domain/clock.dart';
import '../../domain/models.dart';

/// Format tanggal/jam bahasa Indonesia tanpa dependensi tambahan.
abstract final class IdFormat {
  static const dayNames = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static String dayName(DateTime d) => dayNames[d.weekday - 1];

  static String dayShort(DateTime d) => weekdayShortNames[d.weekday - 1];

  /// 08.00
  static String time(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';

  /// Sabtu, 28 November 2026
  static String fullDate(DateTime d) =>
      '${dayName(d)}, ${d.day} ${monthNames[d.month - 1]} ${d.year}';

  /// 28 November 2026
  static String date(DateTime d) =>
      '${d.day} ${monthNames[d.month - 1]} ${d.year}';

  /// Jumat, 27 November
  static String dayMonth(DateTime d) =>
      '${dayName(d)}, ${d.day} ${monthNames[d.month - 1]}';

  /// November 2026
  static String monthYear(DateTime d) => '${monthNames[d.month - 1]} ${d.year}';

  /// 28 Nov
  static String shortDate(DateTime d) =>
      '${d.day} ${monthNames[d.month - 1].substring(0, 3)}';

  /// "28 Nov–22 Des" (tahun sama) atau "28 Nov 2026–22 Des 2027".
  static String shortRange(DateTime a, DateTime b) => a.year == b.year
      ? '${shortDate(a)}–${shortDate(b)}'
      : '${shortDate(a)} ${a.year}–${shortDate(b)} ${b.year}';

  /// "Hari ini", "Besok", "Kemarin", atau tanggal lengkap.
  static String relativeDay(DateTime d, DateTime now) {
    final diff = dateOnly(d).difference(dateOnly(now)).inDays;
    return switch (diff) {
      0 => 'Hari ini, ${fullDate(d)}',
      1 => 'Besok, ${fullDate(d)}',
      -1 => 'Kemarin, ${fullDate(d)}',
      _ => fullDate(d),
    };
  }

  /// Rentang jam kegiatan, termasuk penanda akhir esok hari.
  static String timeRange(Occurrence o) {
    if (o.allDay) return 'Tanpa jam';
    final end = o.end;
    if (end == null) return time(o.start);
    final nextDay = !isSameDay(end, o.start) ? ' (esok)' : '';
    return '${time(o.start)}–${time(end)}$nextDay';
  }
}
