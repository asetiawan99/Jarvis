import 'import_models.dart';
import 'models.dart';

/// Satu sel roster mendatar: tanggal di header kolom, nama di baris.
class RosterCell {
  const RosterCell({
    required this.date,
    required this.code,
    required this.location,
  });

  final DateTime date;
  final String code;
  final String location;
}

String normalizeTitle(String title) =>
    title.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

/// Mengubah sel roster satu nama menjadi kandidat kegiatan memakai pemetaan
/// kode dari pengguna (PRD §13). Kode tak dikenal menjadi "Bermasalah".
List<ImportCandidate> buildRosterCandidates({
  required List<RosterCell> cells,
  required Map<String, ShiftMapping> mappings,
  required List<Occurrence> existing,
  required String zoneLabel,
  ReminderOption reminder = ReminderOption.before1h,
}) {
  final result = <ImportCandidate>[];
  for (final cell in cells) {
    final mapping = mappings[cell.code.toUpperCase()];
    final d = cell.date;
    if (mapping == null) {
      result.add(
        ImportCandidate(
          sourceLocation: cell.location,
          code: cell.code,
          spec: EventSpec(
            title: 'Kode "${cell.code}"',
            start: DateTime(d.year, d.month, d.day),
            allDay: true,
            reminder: ReminderOption.none,
            zoneLabel: zoneLabel,
          ),
          status: CandidateStatus.bermasalah,
          problem:
              'Kode "${cell.code}" belum dipetakan. Petakan atau kecualikan.',
        ),
      );
      continue;
    }
    final EventSpec spec;
    if (mapping.allDay || mapping.startHour == null) {
      spec = EventSpec(
        title: mapping.meaning,
        category: Category.pekerjaan,
        start: DateTime(d.year, d.month, d.day),
        allDay: true,
        reminder: ReminderOption.none, // off/cuti tanpa pengingat
        zoneLabel: zoneLabel,
      );
    } else {
      final start = DateTime(
        d.year,
        d.month,
        d.day,
        mapping.startHour!,
        mapping.startMinute,
      );
      final end = mapping.endHour == null
          ? null
          : DateTime(
              d.year,
              d.month,
              d.day + (mapping.overnight ? 1 : 0), // shift malam: akhir esok
              mapping.endHour!,
              mapping.endMinute,
            );
      spec = EventSpec(
        title: mapping.meaning,
        category: Category.pekerjaan,
        start: start,
        end: end,
        reminder: reminder,
        zoneLabel: zoneLabel,
      );
    }
    final duplicate = existing.any(
      (o) =>
          normalizeTitle(o.title) == normalizeTitle(spec.title) &&
          o.allDay == spec.allDay &&
          (spec.allDay
              ? o.start.year == spec.start.year &&
                    o.start.month == spec.start.month &&
                    o.start.day == spec.start.day
              : o.start == spec.start),
    );
    result.add(
      ImportCandidate(
        sourceLocation: cell.location,
        code: cell.code,
        spec: spec,
        status: duplicate
            ? CandidateStatus.mungkinDuplikat
            : CandidateStatus.baru,
        problem: duplicate
            ? 'Sudah ada kegiatan dengan judul dan waktu yang sama.'
            : null,
      ),
    );
  }
  return result;
}
