import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/models.dart';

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
}
