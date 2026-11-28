import 'package:rrule/rrule.dart';

import '../import_models.dart';
import '../models.dart';
import 'ics.dart';
import 'table_import.dart';

/// Mengubah waktu ICS (UTC/TZID/mengambang) menjadi jam dinding zona
/// perangkat. Diimplementasikan di lapisan data dengan database tz.
typedef IcsTimeConverter = DateTime Function(IcsDateTime time);

/// Konverter tanpa zona: dipakai test dan bila database tz tidak tersedia.
DateTime icsWallTime(IcsDateTime t) => t.isUtc
    ? DateTime.utc(
        t.wall.year,
        t.wall.month,
        t.wall.day,
        t.wall.hour,
        t.wall.minute,
        t.wall.second,
      ).toLocal()
    : t.wall;

DateTime _floating(DateTime wall) => DateTime.utc(
  wall.year,
  wall.month,
  wall.day,
  wall.hour,
  wall.minute,
  wall.second,
);

DateTime _wall(DateTime floating) => DateTime(
  floating.year,
  floating.month,
  floating.day,
  floating.hour,
  floating.minute,
  floating.second,
);

/// RRULE yang bisa ditampung editor aplikasi (PRD §9) → [RepeatRule].
/// Null bila pola di luar dukungan editor (mis. "Senin kedua tiap bulan").
RepeatRule? _toRepeatRule(RecurrenceRule r, DateTime start, DateTime? until) {
  if (r.bySeconds.isNotEmpty ||
      r.byMinutes.isNotEmpty ||
      r.byHours.isNotEmpty ||
      r.byYearDays.isNotEmpty ||
      r.byWeeks.isNotEmpty ||
      r.bySetPositions.isNotEmpty) {
    return null;
  }
  final interval = r.interval ?? 1;
  final f = r.frequency;
  if (f == Frequency.daily &&
      r.byWeekDays.isEmpty &&
      r.byMonthDays.isEmpty &&
      r.byMonths.isEmpty) {
    return RepeatRule(
      frequency: RepeatFrequency.daily,
      interval: interval,
      until: until,
    );
  }
  if (f == Frequency.weekly &&
      r.byMonthDays.isEmpty &&
      r.byMonths.isEmpty &&
      r.byWeekDays.every((d) => d.hasNoOccurrence)) {
    return RepeatRule(
      frequency: RepeatFrequency.weekly,
      interval: interval,
      weekdays: {for (final d in r.byWeekDays) d.day},
      until: until,
    );
  }
  if (f == Frequency.monthly &&
      r.byWeekDays.isEmpty &&
      r.byMonths.isEmpty &&
      (r.byMonthDays.isEmpty ||
          (r.byMonthDays.length == 1 && r.byMonthDays.first == start.day))) {
    return RepeatRule(
      frequency: RepeatFrequency.monthly,
      interval: interval,
      until: until,
    );
  }
  if (f == Frequency.yearly &&
      r.byWeekDays.isEmpty &&
      r.byMonthDays.isEmpty &&
      (r.byMonths.isEmpty ||
          (r.byMonths.length == 1 && r.byMonths.first == start.month))) {
    return RepeatRule(
      frequency: RepeatFrequency.yearly,
      interval: interval,
      until: until,
    );
  }
  return null;
}

/// Menyusun kandidat dari kalender ICS (PRD §13):
/// - UID dan RECURRENCE-ID dipakai sebagai identitas sumber;
/// - pola berulang yang didukung editor disimpan sebagai rangkaian;
/// - pola lain, atau rangkaian dengan EXDATE/perubahan satu kemunculan,
///   diuraikan menjadi kegiatan tetap dalam rentang [rangeStart, rangeEnd)
///   dengan keterangan — EXDATE dan RECURRENCE-ID tidak dibuang diam-diam;
/// - kejadian yang dibatalkan ditandai, tidak diimpor.
CandidateBuild buildIcsCandidates(
  List<IcsEvent> events, {
  required DateTime rangeStart,
  required DateTime rangeEnd,
  required String sourceName,
  IcsTimeConverter toLocal = icsWallTime,
  Category category = Category.pribadi,
  ReminderOption reminder = ReminderOption.atStart,
  String zoneLabel = '',
  int maxCandidates = ImportLimits.maxCandidates,
}) {
  final candidates = <ImportCandidate>[];
  var skipped = 0;
  var truncated = false;
  final overrides = <String, Map<String, IcsEvent>>{};
  for (final e in events.where((e) => e.isOverride && e.uid != null)) {
    overrides.putIfAbsent(e.uid!, () => {})[e.recurrenceId!.key] = e;
  }
  final masterUids = {
    for (final e in events)
      if (!e.isOverride && e.uid != null) e.uid!,
  };

  String location(IcsEvent e) => '$sourceName baris ${e.lineNumber}';

  EventSpec specOf(IcsEvent e, DateTime start, DateTime? end, bool allDay) =>
      EventSpec(
        title: e.summary.isEmpty ? '(tanpa judul)' : e.summary,
        category: category,
        note: [
          if (e.location.isNotEmpty) 'Lokasi: ${e.location}',
          if (e.description.isNotEmpty) e.description,
        ].join('\n'),
        start: start,
        end: allDay ? null : end,
        allDay: allDay,
        reminder: allDay ? ReminderOption.none : reminder,
        zoneLabel: zoneLabel,
      );

  (DateTime, DateTime?) times(IcsEvent e) {
    final start = toLocal(e.start!);
    DateTime? end;
    if (e.end != null) {
      end = toLocal(e.end!);
    } else if (e.duration != null) {
      end = start.add(e.duration!);
    }
    if (end != null && !end.isAfter(start)) end = null;
    return (start, end);
  }

  void add(ImportCandidate c) {
    if (candidates.length >= maxCandidates) {
      truncated = true;
      return;
    }
    candidates.add(c);
  }

  for (final e in events) {
    // Perubahan satu kemunculan diproses bersama rangkaiannya.
    if (e.isOverride && e.uid != null && masterUids.contains(e.uid)) continue;
    final key = e.uid ?? 'baris ${e.lineNumber}';
    if (e.start == null) {
      add(
        ImportCandidate(
          sourceLocation: location(e),
          sourceKey: key,
          code: '',
          spec: EventSpec(title: e.summary, start: rangeStart, allDay: true),
          status: CandidateStatus.bermasalah,
          problem: 'Kejadian tanpa waktu mulai (DTSTART).',
        ),
      );
      continue;
    }
    final allDay = e.start!.dateOnly;
    final (start, end) = times(e);
    if (e.cancelled) {
      add(
        ImportCandidate(
          sourceLocation: location(e),
          sourceKey: key,
          code: '',
          spec: specOf(e, start, end, allDay),
          status: CandidateStatus.bermasalah,
          problem: 'Dibatalkan di kalender sumber; tidak diimpor.',
        ),
      );
      continue;
    }

    if (e.rrule == null) {
      final last = end ?? start;
      if (last.isBefore(rangeStart) || !start.isBefore(rangeEnd)) {
        skipped++;
        continue;
      }
      add(
        ImportCandidate(
          sourceLocation: location(e),
          sourceKey: key,
          code: '',
          spec: specOf(e, start, end, allDay),
        ),
      );
      continue;
    }

    RecurrenceRule rule;
    try {
      rule = RecurrenceRule.fromString(
        'RRULE:${e.rrule}',
        options: const RecurrenceRuleFromStringOptions.lenient(),
      );
    } on Object {
      add(
        ImportCandidate(
          sourceLocation: location(e),
          sourceKey: key,
          code: '',
          spec: specOf(e, start, end, allDay),
          status: CandidateStatus.bermasalah,
          problem: 'Pola pengulangan "${e.rrule}" tidak bisa dibaca.',
        ),
      );
      continue;
    }

    // Kemunculan di jam dinding SUMBER, lalu dikonversi ke zona perangkat.
    final srcWall = e.start!.wall;
    final instancesSrc = rule
        .getInstances(
          start: _floating(srcWall),
          before: _floating(rangeEnd.add(const Duration(days: 2))),
        )
        .take(5000)
        .map(_wall)
        .toList();
    final duration = end?.difference(start);
    final exKeys = {
      for (final x in e.exdates) ...[x.key, x.dateKey],
    };
    final ov = e.uid == null
        ? const <String, IcsEvent>{}
        : overrides[e.uid] ?? {};

    final inRange = <(IcsDateTime, DateTime)>[];
    for (final w in instancesSrc) {
      final t = IcsDateTime(
        wall: w,
        isUtc: e.start!.isUtc,
        tzid: e.start!.tzid,
        dateOnly: allDay,
      );
      final local = toLocal(t);
      final localEnd = duration == null ? local : local.add(duration);
      if (localEnd.isBefore(rangeStart) || !local.isBefore(rangeEnd)) continue;
      inRange.add((t, local));
    }
    if (inRange.isEmpty) {
      skipped++;
      continue;
    }

    final untilSrc = rule.until == null ? null : _wall(rule.until!);
    // COUNT, EXDATE, dan perubahan satu kemunculan tidak bisa ditampung
    // editor rangkaian, jadi diuraikan.
    final simple = e.exdates.isEmpty && ov.isEmpty && rule.count == null;
    final first = inRange.first.$2;
    final mapped = simple
        ? _toRepeatRule(
            rule,
            first,
            untilSrc == null
                ? null
                : toLocal(
                    IcsDateTime(
                      wall: untilSrc,
                      isUtc: rule.until!.isUtc && !allDay,
                      dateOnly: allDay,
                    ),
                  ),
          )
        : null;
    if (mapped != null) {
      // Rangkaian dimulai dari kemunculan pertama dalam rentang agar
      // kegiatan lama tidak muncul sebagai "Terlewat".
      add(
        ImportCandidate(
          sourceLocation: location(e),
          sourceKey: key,
          code: '',
          spec: specOf(
            e,
            first,
            duration == null ? null : first.add(duration),
            allDay,
          ).copyWith(repeat: mapped),
          note: first.isAfter(start)
              ? 'Rangkaian dimulai dari kemunculan pertama di rentang impor.'
              : null,
        ),
      );
      continue;
    }

    // Uraikan menjadi kegiatan tetap.
    final reason = ov.isNotEmpty || e.exdates.isNotEmpty
        ? 'pengecualian/perubahan tanggal'
        : 'pola "${e.rrule}"';
    for (final (t, local) in inRange) {
      if (exKeys.contains(t.key) || exKeys.contains(t.dateKey)) continue;
      final o = ov[t.key] ?? ov[t.dateKey];
      if (o != null && o.cancelled) continue;
      IcsEvent src = e;
      var s = local;
      var en = duration == null ? null : local.add(duration);
      if (o != null && o.start != null) {
        src = o;
        (s, en) = times(o);
      }
      add(
        ImportCandidate(
          sourceLocation: location(o ?? e),
          sourceKey: '$key|${t.key}',
          code: '',
          spec: specOf(src, s, en, allDay),
          note:
              'Diuraikan menjadi jadwal tetap karena $reason tidak didukung '
              'editor rangkaian.',
        ),
      );
    }
  }
  return CandidateBuild(
    candidates: candidates,
    skippedRows: skipped,
    truncated: truncated,
  );
}
