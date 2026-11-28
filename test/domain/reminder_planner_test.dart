import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/models.dart';
import 'package:jarvis/domain/reminder_planner.dart';

void main() {
  final now = DateTime(2026, 11, 27, 7);
  int epoch(DateTime t) => t.millisecondsSinceEpoch;

  Occurrence occ(
    String id,
    DateTime start, {
    OccurrenceStatus status = OccurrenceStatus.aktif,
    bool allDay = false,
    ReminderOption reminder = ReminderOption.atStart,
    DateTime? snoozed,
    DateTime? end,
  }) => Occurrence(
    id: id,
    eventId: 'e-$id',
    originalStart: start,
    status: status,
    snoozedUntil: snoozed,
    details: EventSpec(
      title: 'Kegiatan $id',
      start: start,
      end: end,
      allDay: allDay,
      reminder: reminder,
      category: Category.pekerjaan,
    ),
  );

  group('desired', () {
    test('hanya kemunculan aktif berpengingat di masa depan', () {
      final list = ReminderPlanner.desired(
        [
          occ('lewat', DateTime(2026, 11, 27, 6)),
          occ(
            'selesai',
            DateTime(2026, 11, 27, 9),
            status: OccurrenceStatus.selesai,
          ),
          occ(
            'batal',
            DateTime(2026, 11, 27, 9),
            status: OccurrenceStatus.dibatalkan,
          ),
          occ(
            'tanpa',
            DateTime(2026, 11, 27, 9),
            reminder: ReminderOption.none,
          ),
          occ('ok', DateTime(2026, 11, 27, 9)),
        ],
        now: now,
        epochOf: epoch,
      );
      expect(list.map((d) => d.occurrenceId), ['ok']);
    });

    test('pengingat sebelum kegiatan dan urut waktu pemicu', () {
      final list = ReminderPlanner.desired(
        [
          occ('b', DateTime(2026, 11, 27, 10)),
          occ(
            'a',
            DateTime(2026, 11, 27, 10, 30),
            reminder: ReminderOption.before1h,
          ),
        ],
        now: now,
        epochOf: epoch,
      );
      expect(list.map((d) => d.occurrenceId), ['a', 'b']);
      expect(list.first.fireAtLocal, DateTime(2026, 11, 27, 9, 30));
    });

    test('pemicu yang sudah lewat walau kegiatannya nanti tidak dipasang', () {
      final list = ReminderPlanner.desired(
        [
          occ(
            'x',
            DateTime(2026, 11, 27, 7, 30),
            reminder: ReminderOption.before1h,
          ),
        ],
        now: now,
        epochOf: epoch,
      );
      expect(list, isEmpty);
    });

    test('seharian tidak berbunyi kecuali ditunda ke jam tertentu', () {
      final list = ReminderPlanner.desired(
        [
          occ('cuti', DateTime(2026, 11, 28), allDay: true),
          occ(
            'libur',
            DateTime(2026, 11, 28),
            allDay: true,
            snoozed: DateTime(2026, 11, 28, 8),
          ),
        ],
        now: now,
        epochOf: epoch,
      );
      expect(list.map((d) => d.occurrenceId), ['libur']);
    });

    test('tunda mengganti waktu pemicu, jam kegiatan tetap', () {
      final list = ReminderPlanner.desired(
        [
          occ(
            't',
            DateTime(2026, 11, 27, 8),
            snoozed: DateTime(2026, 11, 27, 8, 10),
          ),
        ],
        now: now,
        epochOf: epoch,
      );
      expect(list.single.fireAtLocal, DateTime(2026, 11, 27, 8, 10));
      expect(list.single.body, startsWith('Ditunda · 08.00'));
    });

    test('jendela 30 hari dan batas jumlah', () {
      final items = [
        for (var d = 0; d < 60; d++) occ('d$d', DateTime(2026, 11, 28 + d, 9)),
      ];
      final windowed = ReminderPlanner.desired(items, now: now, epochOf: epoch);
      // 28 Nov s.d. 26 Des pukul 09.00 berada dalam 30 hari dari 27 Nov 07.00.
      expect(windowed.length, 29);
      final capped = ReminderPlanner.desired(
        items,
        now: now,
        epochOf: epoch,
        maxCount: 5,
      );
      expect(capped.map((d) => d.occurrenceId), ['d0', 'd1', 'd2', 'd3', 'd4']);
    });

    test('isi notifikasi tidak memuat catatan pribadi', () {
      final o = occ(
        'n',
        DateTime(2026, 11, 27, 8),
        end: DateTime(2026, 11, 27, 10),
      );
      expect(describeReminderBody(o), '08.00–10.00 · Pekerjaan');
    });
  });

  group('diff', () {
    DesiredReminder want(String id, int ms) => DesiredReminder(
      occurrenceId: id,
      fireAtMs: ms,
      fireAtLocal: DateTime.fromMillisecondsSinceEpoch(ms),
      title: id,
      body: '',
    );
    String hash(DesiredReminder d) => '${d.fireAtMs}';
    final nowMs = now.millisecondsSinceEpoch;

    test('baru mendapat ID stabil mulai 1000, yang sama tidak disentuh', () {
      final first = ReminderPlanner.diff(
        desired: [want('a', nowMs + 1000), want('b', nowMs + 2000)],
        existing: const [],
        nowMs: nowMs,
        hashOf: hash,
        isStillActive: (_) => true,
      );
      expect(first.schedule.map((p) => p.notificationId), [1000, 1001]);

      final again = ReminderPlanner.diff(
        desired: [want('a', nowMs + 1000), want('b', nowMs + 2000)],
        existing: [
          for (final p in first.schedule)
            ScheduledReminder(
              occurrenceId: p.reminder.occurrenceId,
              notificationId: p.notificationId,
              fireAtMs: p.reminder.fireAtMs,
              contentHash: p.contentHash,
            ),
        ],
        nowMs: nowMs,
        hashOf: hash,
        isStillActive: (_) => true,
      );
      expect(again.isEmpty, isTrue, reason: 'idempoten');
    });

    test('isi berubah memakai ID yang sama; ID bebas dipakai ulang', () {
      final diff = ReminderPlanner.diff(
        desired: [want('a', nowMs + 5000), want('c', nowMs + 6000)],
        existing: [
          ScheduledReminder(
            occurrenceId: 'a',
            notificationId: 1000,
            fireAtMs: nowMs + 1000,
            contentHash: '${nowMs + 1000}',
          ),
          ScheduledReminder(
            occurrenceId: 'b',
            notificationId: 1001,
            fireAtMs: nowMs + 2000,
            contentHash: '${nowMs + 2000}',
          ),
        ],
        nowMs: nowMs,
        hashOf: hash,
        isStillActive: (_) => true,
      );
      expect(diff.cancel.single.occurrenceId, 'b');
      final a = diff.schedule.firstWhere((p) => p.reminder.occurrenceId == 'a');
      expect(a.notificationId, 1000);
      expect(a.replaces, isTrue);
      final c = diff.schedule.firstWhere((p) => p.reminder.occurrenceId == 'c');
      expect(c.notificationId, 1001);
    });

    test('sudah berbunyi: aktif dibiarkan tampil, selesai dibersihkan', () {
      final diff = ReminderPlanner.diff(
        desired: const [],
        existing: [
          ScheduledReminder(
            occurrenceId: 'masih',
            notificationId: 1000,
            fireAtMs: nowMs - 1000,
            contentHash: '',
          ),
          ScheduledReminder(
            occurrenceId: 'beres',
            notificationId: 1001,
            fireAtMs: nowMs - 1000,
            contentHash: '',
          ),
        ],
        nowMs: nowMs,
        hashOf: hash,
        isStillActive: (id) => id == 'masih',
      );
      expect(diff.fired.single.occurrenceId, 'masih');
      expect(diff.forget, isEmpty);
      expect(diff.cancel.single.occurrenceId, 'beres');
    });

    test('catatan yang berbunyi lebih dari 2 hari dilupakan', () {
      final diff = ReminderPlanner.diff(
        desired: const [],
        existing: [
          ScheduledReminder(
            occurrenceId: 'lama',
            notificationId: 1000,
            fireAtMs: nowMs - const Duration(days: 3).inMilliseconds,
            contentHash: '',
          ),
        ],
        nowMs: nowMs,
        hashOf: hash,
        isStillActive: (_) => true,
      );
      expect(diff.forget.single.occurrenceId, 'lama');
      expect(diff.cancel, isEmpty);
    });
  });
}
