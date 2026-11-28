import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/import_models.dart';
import 'package:jarvis/domain/models.dart';
import 'package:jarvis/domain/roster.dart';

Occurrence occ(
  String id,
  DateTime start, {
  DateTime? end,
  OccurrenceStatus status = OccurrenceStatus.aktif,
  bool allDay = false,
}) => Occurrence(
  id: id,
  eventId: id,
  originalStart: start,
  status: status,
  details: EventSpec(title: id, start: start, end: end, allDay: allDay),
);

void main() {
  final now = DateTime(2026, 11, 27, 7);

  test('validasi: judul wajib setelah trim, akhir sesudah mulai', () {
    final v = validateSpec(
      EventSpec(
        title: '   ',
        start: now,
        end: now.subtract(const Duration(hours: 1)),
      ),
    );
    expect(v.errors.keys, containsAll(['title', 'end']));
    final shift = validateSpec(
      EventSpec(
        title: 'Shift malam',
        start: DateTime(2026, 11, 27, 23),
        end: DateTime(2026, 11, 28, 7),
      ),
    );
    expect(shift.isValid, isTrue);
  });

  test('berikutnya = occurrence aktif terdekat setelah sekarang', () {
    final items = [
      occ('lalu', DateTime(2026, 11, 27, 6)),
      occ(
        'selesai',
        DateTime(2026, 11, 27, 7, 30),
        status: OccurrenceStatus.selesai,
      ),
      occ('nanti', DateTime(2026, 11, 27, 19)),
      occ('segera', DateTime(2026, 11, 27, 8)),
      occ('seharian', DateTime(2026, 11, 27), allDay: true),
    ];
    expect(nextUpcoming(items, now)!.id, 'segera');
    expect(nextUpcoming(const [], now), isNull);
  });

  test('lewat jam tidak otomatis selesai, tampil sebagai terlewat', () {
    final o = occ('lalu', DateTime(2026, 11, 27, 6));
    expect(o.isDone, isFalse);
    expect(o.isOverdue(now), isTrue);
  });

  test('ringkasan menghitung total dan selesai', () {
    final s = summarize([
      occ('a', now),
      occ('b', now, status: OccurrenceStatus.selesai),
      occ('c', now, status: OccurrenceStatus.dibatalkan),
    ]);
    expect((s.total, s.done), (2, 1));
  });

  test('bentrok: interval tumpang tindih; tanpa akhir hanya waktu sama', () {
    EventSpec s(int h, [int? endH]) => EventSpec(
      title: 'x',
      start: DateTime(2026, 11, 27, h),
      end: endH == null ? null : DateTime(2026, 11, 27, endH),
    );
    expect(overlaps(s(8, 10), s(9, 11)), isTrue);
    expect(overlaps(s(8, 10), s(10, 11)), isFalse);
    expect(overlaps(s(8), s(8)), isTrue);
    expect(overlaps(s(8), s(9)), isFalse);
    expect(overlaps(s(9), s(8, 10)), isTrue);
  });

  test('pengingat ditunda memakai waktu tunda', () {
    final o = occ('a', DateTime(2026, 11, 27, 8));
    expect(o.reminderAt, DateTime(2026, 11, 27, 8));
    final snoozed = o.copyWith(snoozedUntil: DateTime(2026, 11, 27, 8, 10));
    expect(snoozed.reminderAt, DateTime(2026, 11, 27, 8, 10));
    expect(snoozed.start, o.start, reason: 'jadwal kegiatan tidak bergeser');
  });

  group('roster', () {
    const mappings = {
      'S': ShiftMapping(
        code: 'S',
        meaning: 'Shift pagi',
        startHour: 7,
        endHour: 15,
      ),
      'M': ShiftMapping(
        code: 'M',
        meaning: 'Shift malam',
        startHour: 23,
        endHour: 7,
      ),
      'OFF': ShiftMapping(code: 'OFF', meaning: 'Libur', allDay: true),
    };

    test('shift malam berakhir esok hari, off seharian tanpa pengingat', () {
      final c = buildRosterCandidates(
        cells: [
          RosterCell(date: DateTime(2026, 12, 1), code: 'M', location: 'A1'),
          RosterCell(date: DateTime(2026, 12, 2), code: 'OFF', location: 'B1'),
          RosterCell(date: DateTime(2026, 12, 3), code: '??', location: 'C1'),
        ],
        mappings: mappings,
        existing: const [],
        zoneLabel: 'WITA',
      );
      expect(c[0].spec.end, DateTime(2026, 12, 2, 7));
      expect(c[1].spec.allDay, isTrue);
      expect(c[1].spec.reminder, ReminderOption.none);
      expect(c[2].status, CandidateStatus.bermasalah);
      expect(c[2].includedByDefault, isFalse);
    });

    test('judul dan waktu sama ditandai mungkin duplikat', () {
      final c = buildRosterCandidates(
        cells: [
          RosterCell(date: DateTime(2026, 11, 28), code: 'S', location: 'A1'),
        ],
        mappings: mappings,
        existing: [occ('Shift Pagi', DateTime(2026, 11, 28, 7))],
        zoneLabel: 'WITA',
      );
      expect(c.single.status, CandidateStatus.mungkinDuplikat);
      expect(c.single.includedByDefault, isFalse);
    });
  });
}
