import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/data/db/agenda_database.dart';
import 'package:jarvis/data/sqlite_agenda_repository.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:jarvis/domain/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../sqlite_test_helpers.dart';
import 'repository_contract.dart';

void main() {
  setUpAll(initSqliteForTests);

  group('kontrak repository (SQLite)', () {
    runRepositoryContract((clock) async {
      final db = await openTestDatabase();
      addTearDown(db.close);
      return SqliteAgendaRepository(db, clock);
    });
  });

  final now = DateTime(2026, 11, 27, 7);

  test('data tetap ada setelah database ditutup dan dibuka lagi', () async {
    final dir = await Directory.systemTemp.createTemp('jarvis_db');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/agenda.db';
    final clock = FixedClock(now);

    var db = await databaseFactoryFfi.openDatabase(
      path,
      options: AgendaDatabase.options(),
    );
    var repo = SqliteAgendaRepository(db, clock);
    final created = await repo.createEvent(
      EventSpec(
        title: 'Inspeksi SP 21',
        category: Category.pekerjaan,
        start: DateTime(2026, 11, 28, 8),
        end: DateTime(2026, 11, 28, 10),
        note: 'Bawa APD',
        reminder: ReminderOption.before30m,
        zoneLabel: 'WITA',
      ),
    );
    await repo.snooze(created.id, DateTime(2026, 11, 28, 7, 50));
    await db.close();

    db = await databaseFactoryFfi.openDatabase(
      path,
      options: AgendaDatabase.options(),
    );
    addTearDown(db.close);
    repo = SqliteAgendaRepository(db, clock);
    final got = (await repo.occurrence(created.id))!;
    expect(got.title, 'Inspeksi SP 21');
    expect(got.category, Category.pekerjaan);
    expect(got.end, DateTime(2026, 11, 28, 10));
    expect(got.details.note, 'Bawa APD');
    expect(got.details.reminder, ReminderOption.before30m);
    expect(got.snoozedUntil, DateTime(2026, 11, 28, 7, 50));
    expect(got.details.zoneLabel, 'WITA');
  });

  test('kegiatan tunggal jauh di depan tetap tersimpan', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    final repo = SqliteAgendaRepository(db, FixedClock(now));
    final far = DateTime(2028, 6, 1, 9);
    final o = await repo.createEvent(EventSpec(title: 'Wisuda', start: far));
    expect((await repo.occurrence(o.id))!.start, far);
  });

  test('horizon kegiatan berulang diperpanjang bergulir', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    final clock = FixedClock(now);
    final repo = SqliteAgendaRepository(db, clock);
    await repo.createEvent(
      EventSpec(
        title: 'Olahraga',
        start: DateTime(2026, 11, 27, 6),
        repeat: const RepeatRule(frequency: RepeatFrequency.daily),
      ),
    );
    Future<int> count() async =>
        (await repo.occurrencesBetween(DateTime(2026), DateTime(2030))).length;
    final before = await count();
    expect(before, SqliteAgendaRepository.horizonDays + 1);

    clock.set(DateTime(2027, 1, 26, 7)); // 60 hari kemudian
    await repo.extendHorizon();
    expect(await count(), before + 60);
    await repo.extendHorizon(); // idempoten
    expect(await count(), before + 60);
  });

  test('pengecualian satu kemunculan tetap setelah dibaca ulang', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    final repo = SqliteAgendaRepository(db, FixedClock(now));
    final first = await repo.createEvent(
      EventSpec(
        title: 'Kuliah',
        start: DateTime(2026, 11, 30, 10),
        repeat: RepeatRule(
          frequency: RepeatFrequency.weekly,
          until: DateTime(2026, 12, 14),
        ),
      ),
    );
    await repo.updateEvent(
      first.id,
      first.details.copyWith(title: 'Kuliah (ruang 2)'),
      EditScope.thisOccurrence,
    );
    final list = await repo.occurrencesBetween(DateTime(2026), DateTime(2027));
    expect(list.first.title, 'Kuliah (ruang 2)');
    expect(list.first.isException, isTrue);
    expect(list.first.isRecurring, isTrue);
    expect(list.skip(1).every((o) => o.title == 'Kuliah'), isTrue);
  });

  test('skema migrasi: database lama dibuka tanpa kehilangan data', () async {
    final dir = await Directory.systemTemp.createTemp('jarvis_mig');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/agenda.db';
    var db = await databaseFactoryFfi.openDatabase(
      path,
      options: AgendaDatabase.options(),
    );
    final repo = SqliteAgendaRepository(db, FixedClock(now));
    await repo.createEvent(EventSpec(title: 'A', start: now));
    await db.close();

    db = await databaseFactoryFfi.openDatabase(
      path,
      options: AgendaDatabase.options(),
    );
    addTearDown(db.close);
    expect(await db.getVersion(), AgendaDatabase.schemaVersion);
    final rows = await db.query('events');
    expect(rows.single['title'], 'A');
  });

  test('database dari versi aplikasi lebih baru ditolak', () async {
    final dir = await Directory.systemTemp.createTemp('jarvis_down');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/agenda.db';
    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: AgendaDatabase.options(
        version: AgendaDatabase.schemaVersion + 1,
      ),
    );
    await db.close();
    expect(
      () => databaseFactoryFfi.openDatabase(
        path,
        options: AgendaDatabase.options(),
      ),
      throwsA(anything),
    );
  });
}
