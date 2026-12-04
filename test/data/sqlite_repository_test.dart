import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/data/db/agenda_database.dart';
import 'package:jarvis/data/sqlite_agenda_repository.dart';
import 'package:jarvis/domain/category_catalog.dart';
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

  test(
    'migrasi v1 → v3: data Tahap B utuh, tabel impor dan kategori tersedia',
    () async {
      final dir = await Directory.systemTemp.createTemp('jarvis_v1');
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}/agenda.db';
      // Database versi 1 persis seperti dibuat aplikasi Tahap B.
      final v1 = await databaseFactoryFfi.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            for (final sql in AgendaDatabase.createStatementsV1) {
              await db.execute(sql);
            }
          },
        ),
      );
      await v1.insert('import_batches', {
        'id': 'b1',
        'name': 'Lama',
        'source_name': 'lama.xlsx',
        'format': 'xlsx',
        'imported_at': '2026-11-01T08:00:00',
        'range_start': '2026-11-01T00:00:00',
        'range_end': '2026-11-02T00:00:00',
        'count': 1,
        'status': 'aktif',
      });
      // Baris persis skema v1 (tanpa kolom `alert`).
      await v1.insert('events', {
        'id': 'e1',
        'title': 'Dari Tahap B',
        'category': 'pekerjaan',
        'start_local': '2026-11-27T07:00:00',
        'repeat_freq': 'none',
        'reminder': 'atStart',
        'materialized_until': '2027-01-27T00:00:00',
        'created_at': '2026-11-27T07:00:00',
        'updated_at': '2026-11-27T07:00:00',
      });
      await v1.insert('occurrences', {
        'id': 'o1',
        'event_id': 'e1',
        'original_start': '2026-11-27T07:00:00',
        'title': 'Dari Tahap B',
        'category': 'pekerjaan',
        'start_local': '2026-11-27T07:00:00',
        'reminder': 'atStart',
        'status': 'aktif',
        'updated_at': '2026-11-27T07:00:00',
      });
      await v1.close();

      final db = await databaseFactoryFfi.openDatabase(
        path,
        options: AgendaDatabase.options(),
      );
      addTearDown(db.close);
      expect(await db.getVersion(), AgendaDatabase.schemaVersion);
      final repo = SqliteAgendaRepository(db, FixedClock(now));
      final all = await repo.occurrencesBetween(DateTime(2026), DateTime(2027));
      expect(all.single.title, 'Dari Tahap B');
      // Kategori lama tetap; kolom baru bernilai bawaan.
      expect(all.single.category, Category.pekerjaan);
      expect(all.single.details.alert, AlertType.notification);
      final cats = await repo.categories();
      expect(cats.map((c) => c.id), [for (final c in defaultCategories) c.id]);
      final old = (await repo.importBatch('b1'))!;
      expect(old.name, 'Lama');
      expect(old.fileHash, isNull);
      expect(await repo.importRecords('b1'), isEmpty);
      expect(await db.query('import_presets'), isEmpty);
    },
  );

  test('migrasi v3 → v4: "Agenda Yayan" menjadi "Agenda Yayasan"', () async {
    final dir = await Directory.systemTemp.createTemp('jarvis_v3');
    addTearDown(() => dir.delete(recursive: true));
    Future<void> seedV3(String path, String label) async {
      final v3 = await databaseFactoryFfi.openDatabase(
        path,
        options: AgendaDatabase.options(version: 3, singleInstance: false),
      );
      await v3.update(
        'categories',
        {'label': label, 'keywords': 'yayan'},
        where: 'id = ?',
        whereArgs: ['agenda_yayan'],
      );
      await v3.close();
    }

    Future<String> labelAfterUpgrade(String path) async {
      final db = await databaseFactoryFfi.openDatabase(
        path,
        options: AgendaDatabase.options(singleInstance: false),
      );
      final r = await db.query(
        'categories',
        where: 'id = ?',
        whereArgs: ['agenda_yayan'],
      );
      await db.close();
      return r.single['label']! as String;
    }

    final a = '${dir.path}/a.db';
    await seedV3(a, 'Agenda Yayan');
    expect(await labelAfterUpgrade(a), 'Agenda Yayasan');

    // Nama yang sudah diubah pengguna tidak ditimpa.
    final b = '${dir.path}/b.db';
    await seedV3(b, 'Kegiatan Pak Yayan');
    expect(await labelAfterUpgrade(b), 'Kegiatan Pak Yayan');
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
