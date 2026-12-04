import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/agenda_repository.dart';
import 'package:jarvis/domain/category_catalog.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:jarvis/domain/import_models.dart';
import 'package:jarvis/domain/models.dart';

/// Test kontrak yang sama untuk semua implementasi [AgendaRepository]
/// (memori dan SQLite) agar perilakunya identik (PRD §9, §14).
void runRepositoryContract(
  Future<AgendaRepository> Function(FixedClock clock) create,
) {
  final now = DateTime(2026, 11, 27, 7);
  late AgendaRepository repo;

  setUp(() async => repo = await create(FixedClock(now)));

  Future<List<Occurrence>> all() =>
      repo.occurrencesBetween(DateTime(2026), DateTime(2028));

  test('selesai idempoten dan bisa diurungkan', () async {
    final o = await repo.createEvent(
      EventSpec(title: 'A', start: DateTime(2026, 11, 27, 8)),
    );
    await repo.markDone(o.id);
    await repo.markDone(o.id); // ketukan ganda
    var got = await repo.occurrence(o.id);
    expect(got!.isDone, isTrue);
    expect(got.completedAt, now);
    await repo.undoDone(o.id);
    got = await repo.occurrence(o.id);
    expect(got!.isActive, isTrue);
    expect(got.completedAt, isNull);
  });

  test('tunda hanya mengubah occurrence itu', () async {
    final first = await repo.createEvent(
      EventSpec(
        title: 'Kuliah',
        start: DateTime(2026, 11, 27, 10),
        repeat: RepeatRule(
          frequency: RepeatFrequency.weekly,
          until: DateTime(2026, 12, 11),
        ),
      ),
    );
    await repo.snooze(first.id, DateTime(2026, 11, 27, 10, 30));
    final list = await all();
    expect(list, hasLength(3));
    expect(list.where((o) => o.snoozedUntil != null), hasLength(1));
    expect(list.map((o) => o.start.hour).toSet(), {10});
  });

  test('tunda ditolak untuk kegiatan selesai', () async {
    final o = await repo.createEvent(EventSpec(title: 'A', start: now));
    await repo.markDone(o.id);
    expect(() => repo.snooze(o.id, now), throwsStateError);
  });

  test('hapus seluruh rangkaian mempertahankan riwayat selesai', () async {
    final first = await repo.createEvent(
      EventSpec(
        title: 'Rutin',
        start: DateTime(2026, 11, 20, 9),
        repeat: RepeatRule(
          frequency: RepeatFrequency.weekly,
          until: DateTime(2026, 12, 18),
        ),
      ),
    );
    await repo.markDone(first.id);
    final removed = await repo.deleteEvent(first.id, EditScope.wholeSeries);
    expect(removed, 4);
    final left = await all();
    expect(left.single.isDone, isTrue);
  });

  test('ubah seluruh rangkaian tidak menimpa yang selesai', () async {
    final first = await repo.createEvent(
      EventSpec(
        title: 'Rutin',
        start: DateTime(2026, 11, 20, 9),
        repeat: RepeatRule(
          frequency: RepeatFrequency.weekly,
          until: DateTime(2026, 12, 4),
        ),
      ),
    );
    await repo.markDone(first.id);
    final second = (await all())[1];
    await repo.updateEvent(
      second.id,
      second.details.copyWith(
        title: 'Rutin baru',
        repeat: (await repo.event(second.eventId))!.spec.repeat,
      ),
      EditScope.wholeSeries,
    );
    final list = await all();
    expect(list.first.title, 'Rutin');
    expect(list.first.isDone, isTrue);
    expect(list.skip(1).every((o) => o.title == 'Rutin baru'), isTrue);
  });

  test(
    'impor atomik lalu batal kelompok tanpa menyentuh item pribadi',
    () async {
      final personal = await repo.createEvent(
        EventSpec(title: 'Pribadi', start: DateTime(2026, 12, 1, 9)),
      );
      final batch = await repo.commitImport(
        ImportPlan(
          batchName: 'Roster',
          sourceName: 'r.xlsx',
          format: ImportFormat.xlsx,
          candidates: [
            for (var d = 1; d <= 3; d++)
              ImportCandidate(
                sourceLocation: 'A$d',
                code: 'S',
                spec: EventSpec(
                  title: 'Shift pagi',
                  start: DateTime(2026, 12, d, 7),
                  end: DateTime(2026, 12, d, 15),
                ),
              ),
          ],
        ),
      );
      expect(batch.count, 3);
      expect(await all(), hasLength(4));
      final cancelled = await repo.cancelImportBatch(batch.id);
      expect(cancelled, 3);
      final left = await all();
      expect(left.single.id, personal.id);
      expect(
        (await repo.importBatch(batch.id))!.status,
        BatchStatus.dibatalkan,
      );
    },
  );

  test('impor gagal validasi tidak menyimpan apa pun', () async {
    final plan = ImportPlan(
      batchName: 'Rusak',
      sourceName: 'r.csv',
      format: ImportFormat.csv,
      candidates: [
        ImportCandidate(
          sourceLocation: 'A1',
          code: 'S',
          spec: EventSpec(title: 'ok', start: DateTime(2026, 12, 1, 7)),
        ),
        ImportCandidate(
          sourceLocation: 'A2',
          code: 'S',
          spec: EventSpec(title: ' ', start: DateTime(2026, 12, 2, 7)),
        ),
      ],
    );
    expect(() => repo.commitImport(plan), throwsArgumentError);
    expect(await all(), isEmpty);
    expect(await repo.importBatches(), isEmpty);
  });

  group('pembaruan kelompok impor', () {
    ImportCandidate shift(String key, int day, {int hour = 7}) =>
        ImportCandidate(
          sourceLocation: 'R!$key',
          sourceKey: key,
          code: 'S',
          spec: EventSpec(
            title: 'Shift pagi',
            start: DateTime(2026, 12, day, hour),
            end: DateTime(2026, 12, day, hour + 8),
          ),
        );

    Future<ImportBatch> first() => repo.commitImport(
      ImportPlan(
        batchName: 'Roster Des',
        sourceName: 'roster.xlsx',
        format: ImportFormat.xlsx,
        fileHash: 'hash-1',
        sourceDetail: 'Roster · Andi',
        candidates: [shift('d1', 1), shift('d2', 2), shift('d3', 3)],
      ),
    );

    test('hash file dan catatan sumber tersimpan', () async {
      final b = await first();
      expect((await repo.batchByHash('hash-1'))!.id, b.id);
      expect(await repo.batchByHash('lain'), isNull);
      final records = await repo.importRecords(b.id);
      expect(records.map((r) => r.sourceKey).toSet(), {'d1', 'd2', 'd3'});
      expect(records.every((r) => r.active && !r.editedLocally), isTrue);
      await repo.cancelImportBatch(b.id);
      expect(await repo.batchByHash('hash-1'), isNull);
    });

    test('mode "tambah saja" tidak menyentuh kegiatan lama', () async {
      final b = await first();
      await repo.commitImport(
        ImportPlan(
          batchName: 'Roster Des',
          sourceName: 'roster.xlsx',
          format: ImportFormat.xlsx,
          fileHash: 'hash-2',
          updateBatchId: b.id,
          candidates: [
            shift('d2', 2, hour: 8).copyWith(status: CandidateStatus.berubah),
            shift('d4', 4),
          ],
        ),
      );
      final list = await all();
      expect(list, hasLength(4));
      expect(list.firstWhere((o) => o.start.day == 2).start.hour, 7);
      expect((await repo.importBatch(b.id))!.count, 4);
    });

    test('mode "ganti" mengganti yang berubah, membatalkan yang hilang, '
        'dan mempertahankan riwayat selesai', () async {
      final b = await first();
      final before = await all();
      await repo.markDone(before.first.id); // 1 Des sudah selesai
      await repo.commitImport(
        ImportPlan(
          batchName: 'Roster Des',
          sourceName: 'roster.xlsx',
          format: ImportFormat.xlsx,
          fileHash: 'hash-2',
          updateBatchId: b.id,
          updateMode: BatchUpdateMode.replaceUnfinished,
          removedSourceKeys: const ['d3'],
          candidates: [
            shift('d1', 1, hour: 9).copyWith(status: CandidateStatus.berubah),
            shift('d2', 2, hour: 9).copyWith(status: CandidateStatus.berubah),
          ],
        ),
      );
      final list = await all();
      final done = list.where((o) => o.isDone).toList();
      expect(done.single.start, DateTime(2026, 12, 1, 7), reason: 'riwayat');
      final active = list.where((o) => o.isActive).toList();
      expect(active.map((o) => (o.start.day, o.start.hour)), [(1, 9), (2, 9)]);
      expect((await repo.batchByHash('hash-2'))!.id, b.id);
    });

    test('kegiatan impor yang diedit pengguna ditandai', () async {
      final b = await first();
      final o = (await all()).first;
      await repo.updateEvent(
        o.id,
        o.details.copyWith(title: 'Shift pagi (tukar)'),
        EditScope.thisOccurrence,
      );
      final records = await repo.importRecords(b.id);
      expect(records.where((r) => r.editedLocally), hasLength(1));
    });
  });

  group('kategori', () {
    test('bawaan 9 kategori, urutan sesuai sort', () async {
      final cats = await repo.categories();
      expect(cats.map((c) => c.label), [
        'Pribadi',
        'Kuliah',
        'Pekerjaan',
        'Rapat Event',
        'Agenda Yayasan',
        'Rapat Koordinasi',
        'Rapat TU / TPS',
        'Organisasi',
        'Bank',
      ]);
    });

    test('tambah, ubah, urutkan', () async {
      await repo.saveCategory(
        const CategoryInfo(
          id: 'arisan',
          label: 'Arisan',
          color: 9,
          icon: 'payments',
          sort: 9,
        ),
      );
      var cats = await repo.categories();
      expect(cats.last.label, 'Arisan');
      await repo.saveCategory(cats.last.copyWith(label: 'Arisan RT'));
      cats = await repo.categories();
      expect(cats.last.label, 'Arisan RT');
      await repo.reorderCategories([
        'arisan',
        for (final c in cats)
          if (c.id != 'arisan') c.id,
      ]);
      cats = await repo.categories();
      expect(cats.first.id, 'arisan');
    });

    test('hapus memindahkan kegiatan ke kategori tujuan', () async {
      final o = await repo.createEvent(
        EventSpec(
          title: 'Setor',
          start: DateTime(2026, 11, 27, 9),
          category: Category.bank,
        ),
      );
      expect(await repo.countInCategory('bank'), 1);
      final moved = await repo.deleteCategory('bank', moveTo: Category.pribadi);
      expect(moved, 1);
      expect((await repo.occurrence(o.id))!.category, Category.pribadi);
      expect((await repo.event(o.eventId))!.spec.category, Category.pribadi);
      expect((await repo.categories()).any((c) => c.id == 'bank'), isFalse);
      expect(await repo.countInCategory('bank'), 0);
    });

    test('jenis pengingat (alarm) tersimpan', () async {
      final o = await repo.createEvent(
        EventSpec(
          title: 'Rakor',
          start: DateTime(2026, 11, 27, 9),
          alert: AlertType.alarm,
        ),
      );
      expect((await repo.occurrence(o.id))!.details.alert, AlertType.alarm);
    });
  });
}
