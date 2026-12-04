import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/app/backup_port.dart';
import 'package:jarvis/data/backup_service.dart';
import 'package:jarvis/data/db/agenda_database.dart';
import 'package:jarvis/data/settings_store.dart';
import 'package:jarvis/data/sqlite_agenda_repository.dart';
import 'package:jarvis/domain/category_catalog.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:jarvis/domain/import_models.dart';
import 'package:jarvis/domain/models.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../sqlite_test_helpers.dart';

void main() {
  setUpAll(initSqliteForTests);

  final now = DateTime(2026, 11, 27, 7);
  late Database db;
  late SqliteAgendaRepository repo;
  late SettingsStore settings;
  late BackupService backup;
  var restored = 0;

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('jarvis_bak');
    addTearDown(() => dir.delete(recursive: true));
    db = await databaseFactoryFfi.openDatabase(
      '${dir.path}/agenda.db',
      options: AgendaDatabase.options(singleInstance: false),
    );
    addTearDown(db.close);
    final clock = FixedClock(now);
    repo = SqliteAgendaRepository(db, clock);
    SharedPreferences.setMockInitialValues({});
    settings = SettingsStore(await SharedPreferences.getInstance());
    restored = 0;
    backup = BackupService(
      db: db,
      clock: clock,
      settings: settings,
      afterRestore: () async => restored++,
      iterations: 1000, // cepat untuk test; aplikasi memakai 600.000
    );
  });

  Future<List<Occurrence>> all() =>
      repo.occurrencesBetween(DateTime(2026), DateTime(2028));

  Future<void> seed() async {
    final done = await repo.createEvent(
      EventSpec(title: 'Olahraga', start: DateTime(2026, 11, 27, 6)),
    );
    await repo.markDone(done.id);
    await repo.createEvent(
      EventSpec(
        title: 'Kuliah',
        category: Category.kuliah,
        start: DateTime(2026, 11, 30, 10),
        repeat: RepeatRule(
          frequency: RepeatFrequency.weekly,
          until: DateTime(2026, 12, 14),
        ),
      ),
    );
    await repo.commitImport(
      ImportPlan(
        batchName: 'Roster',
        sourceName: 'r.xlsx',
        format: ImportFormat.xlsx,
        candidates: [
          ImportCandidate(
            sourceLocation: 'A1',
            code: 'S',
            spec: EventSpec(title: 'Shift', start: DateTime(2026, 12, 1, 7)),
          ),
        ],
      ),
    );
    await settings.setDisplayName('Budi');
  }

  test('cadangan → ubah data → pulihkan mengembalikan semuanya', () async {
    await seed();
    final before = await all();
    final bytes = await backup.create('rahasia-123');

    // File terenkripsi: judul kegiatan tidak terbaca di isi file.
    final text = utf8.decode(bytes);
    expect(text, isNot(contains('Olahraga')));
    expect(text, contains('aes-256-gcm'));

    // Ubah data sesudah cadangan dibuat.
    await repo.createEvent(
      EventSpec(title: 'Baru', start: DateTime(2026, 12, 2, 9)),
    );
    await repo.deleteEvent(before.last.id, EditScope.thisOccurrence);
    await settings.setDisplayName('Citra');

    final preview = await backup.inspect(bytes, 'rahasia-123');
    expect(preview.eventCount, 3);
    expect(preview.occurrenceCount, 5);
    expect(preview.batchCount, 1);
    expect(preview.createdAt, now);

    await backup.restore(preview);
    final after = await all();
    expect(after.map((o) => o.title), before.map((o) => o.title));
    expect(after.first.isDone, isTrue, reason: 'riwayat selesai ikut');
    expect((await repo.importBatches()).single.name, 'Roster');
    expect(settings.displayName, 'Budi');
    expect(restored, 1, reason: 'alarm disusun ulang');
    expect(await (await backup.preRestoreFile()).exists(), isTrue);
  });

  test('kategori ikut dicadangkan dan dipulihkan', () async {
    await repo.saveCategory(
      const CategoryInfo(
        id: 'arisan',
        label: 'Arisan',
        color: 9,
        icon: 'payments',
        sort: 9,
      ),
    );
    final bytes = await backup.create('rahasia-123');
    await repo.deleteCategory('arisan', moveTo: Category.pribadi);
    await backup.restore(await backup.inspect(bytes, 'rahasia-123'));
    expect((await repo.categories()).last.label, 'Arisan');
  });

  test('cadangan lama tanpa kategori mempertahankan kategori di HP', () async {
    await repo.saveCategory(
      const CategoryInfo(
        id: 'arisan',
        label: 'Arisan',
        color: 9,
        icon: 'payments',
        sort: 9,
      ),
    );
    final bytes = await backup.create('rahasia-123');
    final preview = await backup.inspect(bytes, 'rahasia-123');
    final payload = Map<String, Object?>.of(preview.payload);
    final tables = Map<String, Object?>.of(
      (payload['tables']! as Map).cast<String, Object?>(),
    );
    tables.remove('categories');
    payload['tables'] = tables;
    await backup.restore(
      BackupPreview(
        createdAt: preview.createdAt,
        appVersion: preview.appVersion,
        eventCount: preview.eventCount,
        occurrenceCount: preview.occurrenceCount,
        batchCount: preview.batchCount,
        payload: payload,
      ),
    );
    expect((await repo.categories()).map((c) => c.id), contains('arisan'));
  });

  test('kata sandi salah gagal aman tanpa mengubah data', () async {
    await seed();
    final bytes = await backup.create('rahasia-123');
    await expectLater(
      backup.inspect(bytes, 'salah-sandi'),
      throwsA(
        isA<BackupException>().having(
          (e) => e.message,
          'message',
          contains('Kata sandi salah'),
        ),
      ),
    );
    expect(await all(), hasLength(5));
    expect(restored, 0);
  });

  test('file rusak atau bukan cadangan ditolak', () async {
    await seed();
    final bytes = await backup.create('rahasia-123');
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final data = base64Decode(envelope['data'] as String);
    data[10] ^= 0xFF; // satu byte rusak
    envelope['data'] = base64Encode(data);
    final tampered = Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
    await expectLater(
      backup.inspect(tampered, 'rahasia-123'),
      throwsA(isA<BackupException>()),
    );
    await expectLater(
      backup.inspect(Uint8List.fromList(utf8.encode('halo')), 'x'),
      throwsA(isA<BackupException>()),
    );
  });

  test('cadangan dari versi format lebih baru ditolak', () async {
    final bytes = await backup.create('rahasia-123');
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    envelope['version'] = BackupService.formatVersion + 1;
    await expectLater(
      backup.inspect(
        Uint8List.fromList(utf8.encode(jsonEncode(envelope))),
        'rahasia-123',
      ),
      throwsA(
        isA<BackupException>().having(
          (e) => e.message,
          'message',
          contains('lebih baru'),
        ),
      ),
    );
  });

  test('kata sandi pendek ditolak saat membuat cadangan', () async {
    await expectLater(
      backup.create('1234567'),
      throwsA(isA<BackupException>()),
    );
  });

  test('derivasi kunci produksi (600.000 iterasi) tetap wajar', () async {
    final real = BackupService(
      db: db,
      clock: FixedClock(now),
      settings: settings,
      afterRestore: () async {},
    );
    final sw = Stopwatch()..start();
    final bytes = await real.create('rahasia-123');
    final createMs = sw.elapsedMilliseconds;
    await real.inspect(bytes, 'rahasia-123');
    // ignore: avoid_print
    print(
      'PBKDF2 600k: buat ${createMs}ms, buka ${sw.elapsedMilliseconds - createMs}ms',
    );
    expect(sw.elapsed, lessThan(const Duration(seconds: 60)));
  });
}
