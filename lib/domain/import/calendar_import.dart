import '../import_models.dart';
import '../models.dart';
import 'month_calendar.dart';
import 'table_import.dart';

/// Pilihan pengguna untuk kalender bulanan.
class CalendarMapping {
  const CalendarMapping({
    required this.from,
    this.category = Category.pribadi,
    this.startMinutes,
    this.reminder = ReminderOption.atStart,
  });

  /// Kegiatan sebelum tanggal ini tidak diimpor (default: hari ini).
  final DateTime from;
  final Category category;

  /// Null = kegiatan seharian (tanpa notifikasi, PRD §8); berisi menit
  /// sejak tengah malam = kegiatan berjam dengan [reminder].
  final int? startMinutes;
  final ReminderOption reminder;

  CalendarMapping copyWith({
    DateTime? from,
    Category? category,
    int? Function()? startMinutes,
    ReminderOption? reminder,
  }) => CalendarMapping(
    from: from ?? this.from,
    category: category ?? this.category,
    startMinutes: startMinutes == null ? this.startMinutes : startMinutes(),
    reminder: reminder ?? this.reminder,
  );
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Satu kandidat per tanggal. Kegiatan yang melebar beberapa hari dibuat
/// per hari agar tampil di agenda setiap harinya (kegiatan seharian di
/// aplikasi ini satu tanggal).
CandidateBuild buildCalendarCandidates(
  List<MonthCalendarPage> pages,
  CalendarMapping m, {
  Map<DateTime, CellColor> colors = const {},
  String zoneLabel = '',
}) {
  final out = <ImportCandidate>[];
  final perDay = <String, int>{};
  var skipped = 0;
  var truncated = false;
  final from = DateTime(m.from.year, m.from.month, m.from.day);
  for (final page in pages) {
    final spans = spanByColor(page, colors);
    for (final e in page.entries) {
      final dates = spans[e] ?? e.dates;
      final extended = dates.length > e.dates.length;
      for (var i = 0; i < dates.length; i++) {
        final d = dates[i];
        if (d.isBefore(from)) {
          skipped++;
          continue;
        }
        if (out.length >= ImportLimits.maxCandidates) {
          truncated = true;
          break;
        }
        final kind = e.fromList ? 'kal-daftar' : 'kal';
        final slot = '$kind|${_ymd(d)}';
        final n = perDay[slot] = (perDay[slot] ?? -1) + 1;

        final time = e.time;
        DateTime start;
        DateTime? end;
        var allDay = false;
        if (time != null) {
          start = DateTime(d.year, d.month, d.day, time.$1.$1, time.$1.$2);
          final t2 = time.$2;
          if (t2 != null) {
            end = DateTime(d.year, d.month, d.day, t2.$1, t2.$2);
            if (!end.isAfter(start)) {
              end = DateTime(d.year, d.month, d.day + 1, t2.$1, t2.$2);
            }
          }
        } else if (m.startMinutes != null) {
          start = DateTime(
            d.year,
            d.month,
            d.day,
            m.startMinutes! ~/ 60,
            m.startMinutes! % 60,
          );
        } else {
          start = DateTime(d.year, d.month, d.day);
          allDay = true;
        }
        final holiday =
            colors[DateTime(d.year, d.month, d.day)] == CellColor.red;
        final notes = [
          if (holiday) 'Kotak merah di kalender (biasanya libur).',
          if (dates.length > 1)
            'Hari ${i + 1} dari ${dates.length} '
                '(${calendarDateLabel(dates.first)}–'
                '${calendarDateLabel(dates.last)}).',
          if (extended)
            'Rentang mengikuti warna kotak.'
          else if (e.spanGuessed)
            'Rentang ditebak dari lebar tulisan.',
          if (e.fromList)
            'Dari daftar di samping kalender; centang bila memang perlu.',
          if (time != null) 'Jam dari tulisan di kotak.',
        ];
        out.add(
          ImportCandidate(
            sourceLocation: e.location,
            sourceKey: '$slot|$n',
            code: '',
            spec: EventSpec(
              title: e.title,
              category: m.category,
              note: holiday ? 'Kotak merah di kalender' : '',
              start: start,
              end: end,
              allDay: allDay,
              reminder: allDay ? ReminderOption.none : m.reminder,
              zoneLabel: zoneLabel,
            ),
            note: notes.isEmpty ? null : notes.join(' '),
            needsReview: e.fromList,
          ),
        );
      }
    }
  }
  return CandidateBuild(
    candidates: out,
    skippedRows: skipped,
    truncated: truncated,
  );
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Rentang kegiatan diperluas ke kotak bersebelahan di baris yang sama
/// yang warnanya sama dan tidak berisi kegiatan sendiri (mis. kotak kuning
/// 25–29 dengan tulisan yang hanya melebar dari 26).
Map<CalendarEntry, List<DateTime>> spanByColor(
  MonthCalendarPage page,
  Map<DateTime, CellColor> colors,
) {
  if (colors.isEmpty) return const {};
  final top = {for (final c in page.cells) _day(c.date): c.top};
  final occupied = <DateTime>{
    for (final e in page.entries)
      if (!e.fromList) ...e.dates.map(_day),
  };
  final out = <CalendarEntry, List<DateTime>>{};
  for (final e in page.entries) {
    // Hanya tulisan yang memang melebar (spanduk); kotak tunggal tidak.
    if (e.fromList || e.dates.length < 2) continue;
    final first = _day(e.dates.first);
    final color = colors[first];
    if (color == null || e.dates.any((d) => colors[_day(d)] != color)) {
      continue;
    }
    final row = top[first];
    bool free(DateTime d) =>
        colors[d] == color && top[d] == row && !occupied.contains(d);
    final dates = [...e.dates.map(_day)];
    var d = DateTime(first.year, first.month, first.day - 1);
    while (free(d)) {
      dates.insert(0, d);
      occupied.add(d);
      d = DateTime(d.year, d.month, d.day - 1);
    }
    d = DateTime(dates.last.year, dates.last.month, dates.last.day + 1);
    while (free(d)) {
      dates.add(d);
      occupied.add(d);
      d = DateTime(d.year, d.month, d.day + 1);
    }
    if (dates.length > e.dates.length) out[e] = dates;
  }
  return out;
}
