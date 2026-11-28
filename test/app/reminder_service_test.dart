import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/app/reminder_service.dart';
import 'package:jarvis/data/sqlite_agenda_repository.dart';
import 'package:jarvis/data/sqlite_reminder_store.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:jarvis/domain/models.dart';
import 'package:jarvis/domain/reminder_planner.dart';

import '../fakes.dart';
import '../sqlite_test_helpers.dart';

void main() {
  setUpAll(initSqliteForTests);

  late FixedClock clock;
  late SqliteAgendaRepository repo;
  late SqliteReminderStore store;
  late FakeGateway gateway;
  late ReminderService service;
  var hide = true;

  setUp(() async {
    clock = FixedClock(DateTime(2026, 11, 27, 7));
    final db = await openTestDatabase();
    addTearDown(db.close);
    repo = SqliteAgendaRepository(db, clock);
    store = SqliteReminderStore(db);
    gateway = FakeGateway();
    hide = true;
    service = ReminderService(
      clock: clock,
      source: repo,
      store: store,
      gateway: gateway,
      hideOnLockScreen: () => hide,
      repository: repo,
    );
    addTearDown(service.dispose);
  });

  Future<Occurrence> add(
    String title,
    DateTime start, {
    ReminderOption reminder = ReminderOption.atStart,
    RepeatRule repeat = RepeatRule.none,
  }) => repo.createEvent(
    EventSpec(title: title, start: start, reminder: reminder, repeat: repeat),
  );

  test('kegiatan baru dijadwalkan; penyelarasan ulang idempoten', () async {
    final o = await add('Inspeksi SP 21', DateTime(2026, 11, 27, 8));
    await service.reconcile();
    final call = gateway.forPayload(o.id)!;
    expect(call.title, 'Inspeksi SP 21');
    expect(call.at, DateTime(2026, 11, 27, 8));
    expect(call.exact, isTrue);
    expect(call.hide, isTrue);
    expect(service.status.scheduledCount, 1);

    final calls = gateway.scheduleCalls;
    await service.reconcile();
    await service.reconcile();
    expect(gateway.scheduleCalls, calls, reason: 'tidak ada alarm ganda');
    expect(gateway.pending, hasLength(1));
  });

  test('selesai membatalkan alarm; urungkan memasang lagi', () async {
    final o = await add('A', DateTime(2026, 11, 27, 9));
    await service.reconcile();
    await repo.markDone(o.id);
    await service.reconcile();
    expect(gateway.pending, isEmpty);
    await repo.undoDone(o.id);
    await service.reconcile();
    expect(gateway.forPayload(o.id), isNotNull);
  });

  test('tunda memindah alarm occurrence itu saja (ID sama)', () async {
    final first = await add(
      'Kuliah',
      DateTime(2026, 11, 27, 10),
      repeat: RepeatRule(
        frequency: RepeatFrequency.daily,
        until: DateTime(2026, 11, 29),
      ),
    );
    await service.reconcile();
    expect(gateway.pending, hasLength(3));
    final idBefore = gateway.pending.entries
        .firstWhere((e) => e.value.payload == first.id)
        .key;
    await repo.snooze(first.id, DateTime(2026, 11, 27, 10, 30));
    await service.reconcile();
    expect(gateway.pending, hasLength(3));
    final moved = gateway.pending[idBefore]!;
    expect(moved.payload, first.id);
    expect(moved.at, DateTime(2026, 11, 27, 10, 30));
    final others = gateway.pending.values.where((c) => c.payload != first.id);
    expect(others.map((c) => c.at.hour).toSet(), {10});
    expect(others.map((c) => c.at.minute).toSet(), {0});
  });

  test('hapus rangkaian membatalkan semua alarmnya', () async {
    final first = await add(
      'Rutin',
      DateTime(2026, 11, 27, 9),
      repeat: RepeatRule(
        frequency: RepeatFrequency.daily,
        until: DateTime(2026, 11, 30),
      ),
    );
    await service.reconcile();
    expect(gateway.pending, hasLength(4));
    await repo.deleteEvent(first.id, EditScope.wholeSeries);
    await service.reconcile();
    expect(gateway.pending, isEmpty);
  });

  test('notifikasi yang sudah tampil dibiarkan bila kegiatan masih aktif, '
      'dibersihkan setelah ditandai selesai', () async {
    final o = await add('A', DateTime(2026, 11, 27, 8));
    await service.reconcile();
    clock.set(DateTime(2026, 11, 27, 8, 1));
    gateway.fireDue(clock.now());
    await service.reconcile();
    expect(gateway.shown, hasLength(1), reason: 'tetap tampil');
    await repo.markDone(o.id);
    await service.reconcile();
    expect(gateway.shown, isEmpty, reason: 'ditutup setelah selesai');
    expect(gateway.pending, isEmpty);
  });

  test('izin notifikasi ditolak: data tetap, status terhambat', () async {
    gateway.enabled = false;
    await add('A', DateTime(2026, 11, 27, 9));
    await service.reconcile();
    expect(service.status.blocked, isTrue);
    expect(
      (await repo.occurrencesBetween(DateTime(2026), DateTime(2027))).length,
      1,
    );
  });

  test('alarm presisi tidak tersedia: dipasang tidak presisi', () async {
    gateway.exact = false;
    final o = await add('A', DateTime(2026, 11, 27, 9));
    await service.reconcile();
    expect(gateway.forPayload(o.id)!.exact, isFalse);
    expect(service.status.exactAllowed, isFalse);
    gateway.exact = true;
    await service.reconcile();
    expect(gateway.forPayload(o.id)!.exact, isTrue, reason: 'dipasang ulang');
  });

  test('ganti setelan layar kunci memasang ulang notifikasi', () async {
    final o = await add('A', DateTime(2026, 11, 27, 9));
    await service.reconcile();
    hide = false;
    await service.reconcile();
    expect(gateway.forPayload(o.id)!.hide, isFalse);
  });

  test('perubahan zona dicatat dan bisa ditutup', () async {
    await service.reconcile();
    expect(service.status.zoneChangedFrom, isNull);
    gateway.zone = 'Asia/Jakarta';
    await service.reconcile();
    expect(service.status.zoneChangedFrom, 'Asia/Makassar');
    expect(service.status.zoneId, 'Asia/Jakarta');
    await service.dismissZoneNotice();
    await service.reconcile();
    expect(service.status.zoneChangedFrom, isNull);
  });

  test('banyak pengingat terlewat diringkas menjadi satu notifikasi', () async {
    for (var h = 8; h <= 11; h++) {
      await add('K$h', DateTime(2026, 11, 27, h));
    }
    await service.reconcile();
    // HP mati sampai pukul 13.00; setelah menyala semua alarm lama berbunyi.
    clock.set(DateTime(2026, 11, 27, 13));
    gateway.fireDue(clock.now());
    expect(gateway.shown, hasLength(4));
    await service.reconcile();
    expect(gateway.shown.keys, [ReminderPlanner.missedSummaryId]);
    expect(gateway.shown.values.single, '4 pengingat terlewat');
  });

  test('perubahan data memicu penyelarasan otomatis (debounce)', () async {
    final o = await add('A', DateTime(2026, 11, 27, 9));
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(gateway.forPayload(o.id), isNotNull);
  });

  test('cancelAll membersihkan semua alarm dan catatan', () async {
    await add('A', DateTime(2026, 11, 27, 9));
    await add('B', DateTime(2026, 11, 27, 10));
    await service.reconcile();
    await service.cancelAll();
    expect(gateway.pending, isEmpty);
    expect(await store.loadScheduled(), isEmpty);
  });
}
