import 'clock.dart';
import 'models.dart';

/// Menghasilkan waktu mulai setiap kemunculan dari [first] sesuai [rule]
/// sampai [horizon] (inklusif tanggal), dibatasi [max] item.
///
/// Aturan PRD §9:
/// - bulanan pada tanggal 29/30/31 melewati bulan yang tidak memiliki tanggal itu;
/// - 29 Februari tahunan hanya muncul pada tahun kabisat.
///
/// Waktu dibentuk dengan konstruktor `DateTime(y, m, d, h, min)` agar jam lokal
/// tetap sama walau ada perubahan offset.
List<DateTime> expandStarts(
  DateTime first,
  RepeatRule rule, {
  required DateTime horizon,
  int max = 500,
}) {
  final until = rule.until;
  final lastDay = dateOnly(
    until != null && until.isBefore(horizon) ? until : horizon,
  );
  bool within(DateTime d) => !dateOnly(d).isAfter(lastDay);

  final result = <DateTime>[];
  void add(DateTime d) {
    if (result.length < max && within(d) && !d.isBefore(first)) result.add(d);
  }

  DateTime at(int y, int m, int d) =>
      DateTime(y, m, d, first.hour, first.minute);

  switch (rule.frequency) {
    case RepeatFrequency.none:
      if (within(first)) result.add(first);
    case RepeatFrequency.daily:
      for (var k = 0; result.length < max; k++) {
        final d = at(first.year, first.month, first.day + k * rule.interval);
        if (!within(d)) break;
        add(d);
      }
    case RepeatFrequency.weekly:
      final days = rule.weekdays.isEmpty ? {first.weekday} : rule.weekdays;
      final weekStart = startOfWeek(first);
      for (var w = 0; result.length < max; w += rule.interval) {
        final monday = DateTime(
          weekStart.year,
          weekStart.month,
          weekStart.day + w * 7,
        );
        if (!within(monday)) break;
        for (var i = 0; i < 7; i++) {
          final d = at(monday.year, monday.month, monday.day + i);
          if (days.contains(d.weekday)) add(d);
        }
      }
    case RepeatFrequency.monthly:
      for (var k = 0; result.length < max; k++) {
        final monthIndex = first.month - 1 + k * rule.interval;
        final y = first.year + monthIndex ~/ 12;
        final m = monthIndex % 12 + 1;
        if (!within(DateTime(y, m))) break;
        if (first.day > daysInMonth(y, m)) continue; // lewati bulan ini
        add(at(y, m, first.day));
      }
    case RepeatFrequency.yearly:
      for (var k = 0; result.length < max; k++) {
        final y = first.year + k * rule.interval;
        if (!within(DateTime(y))) break;
        if (first.day > daysInMonth(y, first.month)) continue; // 29 Feb
        add(at(y, first.month, first.day));
      }
  }
  return result;
}

/// Penjelasan sebelum menyimpan bila ada bulan/tahun yang dilewati.
String? skipNotice(EventSpec spec) {
  final rule = spec.repeat;
  final day = spec.start.day;
  if (rule.frequency == RepeatFrequency.monthly && day > 28) {
    return 'Bulan yang tidak memiliki tanggal $day akan dilewati.';
  }
  if (rule.frequency == RepeatFrequency.yearly &&
      spec.start.month == DateTime.february &&
      day == 29) {
    return 'Tanggal 29 Februari hanya muncul pada tahun kabisat.';
  }
  return null;
}
