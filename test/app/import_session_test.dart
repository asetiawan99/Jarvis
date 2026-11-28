import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/app/import_session.dart';
import 'package:jarvis/data/import/sqlite_import_preset_store.dart';
import 'package:jarvis/data/sqlite_agenda_repository.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:jarvis/domain/import/date_text.dart';
import 'package:jarvis/domain/import_models.dart';
import 'package:jarvis/domain/models.dart';

import '../domain/import_readers_test.dart' show fixture;
import '../sqlite_test_helpers.dart';

void main() {
  setUpAll(initSqliteForTests);

  late SqliteAgendaRepository repo;
  late FixedClock clock;

  setUp(() async {
    clock = FixedClock(DateTime(2026, 11, 28, 9));
    final db = await openTestDatabase();
    addTearDown(db.close);
    repo = SqliteAgendaRepository(db, clock);
  });

  Future<ImportSession> open(String name, Uint8List bytes) =>
      ImportSession.open(
        fileName: name,
        bytes: bytes,
        clock: clock,
        repository: repo,
        deviceZone: 'Asia/Makassar',
      );

  Future<List<Occurrence>> all() =>
      repo.occurrencesBetween(DateTime(2026), DateTime(2028));

  test('file ditolak dengan pesan yang jelas', () async {
    expect(
      () => open('lama.xls', fixture('lama.xls')),
      throwsA(
        isA<ImportOpenException>().having(
          (e) => e.message,
          'message',
          contains('XLS lama'),
        ),
      ),
    );
  });

  test('CSV: urutan tanggal wajib dipilih, lalu simpan atomik', () async {
    final s = await open(
      'jadwal_semicolon_bom.csv',
      fixture('jadwal_semicolon_bom.csv'),
    );
    expect(s.mode, TableMode.table);
    expect(s.pendingDecisions, contains(contains('urutan tanggal')));
    s.setTableMapping(s.tableMapping.copyWith(dateOrder: () => DateOrder.dmy));
    expect(s.pendingDecisions, isEmpty);
    await s.refreshCandidates();
    expect(s.countOf(CandidateStatus.baru), 3);
    expect(await all(), isEmpty, reason: 'belum ada yang disimpan');
    final batch = await s.commit();
    expect(batch.count, 3);
    expect(batch.fileHash, s.fileHash);
    final list = await all();
    expect(list.map((o) => o.title), [
      'Rapat K3',
      'Inspeksi SP 21',
      'Servis motor',
    ]);
  });

  test(
    'roster XLSX: nama target, kode dipetakan, bermasalah tidak ikut',
    () async {
      final s = await open('roster.xlsx', fixture('roster_mendatar.xlsx'));
      expect(s.mode, TableMode.roster);
      expect(s.pendingDecisions, contains(contains('nama target')));
      s.setRosterMapping(
        s.rosterMapping.copyWith(
          targetName: () => 'Andi',
          codes: const {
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
          },
        ),
      );
      expect(s.rosterCodesFound, containsAll(['OFF', 'OS', 'X', 'CUTI']));
      await s.refreshCandidates();
      final blocked = s.countOf(CandidateStatus.bermasalah);
      expect(blocked, 6, reason: 'OFF, OS×3, X, CUTI belum dipetakan');
      await s.commit();
      final list = await all();
      expect(list, hasLength(13 - blocked));
      final night = list.firstWhere((o) => o.title == 'Shift malam');
      expect(night.end!.difference(night.start), const Duration(hours: 8));
    },
  );

  test(
    'ICS identik dikenali; pembaruan menampilkan perubahan dan hilang',
    () async {
      final bytes = fixture('kuliah.ics');
      final first = await open('kuliah.ics', bytes);
      first.setIcsOptions(category: Category.kuliah);
      await first.refreshCandidates();
      final initial = first.chosen.length;
      expect(initial, greaterThan(10));
      final batch = await first.commit();

      // File sama persis → ditandai, tawarkan periksa sebagai pembaruan.
      final again = await open('kuliah.ics', bytes);
      expect(again.duplicateOf!.id, batch.id);
      again
        ..updateTarget = again.duplicateOf
        ..setIcsOptions(category: Category.kuliah);
      await again.refreshCandidates();
      expect(again.countOf(CandidateStatus.baru), 0);
      expect(again.chosen, isEmpty, reason: 'tidak ada yang berubah');

      // File diubah: rapat pindah jam, libur dihapus dari sumber.
      var text = utf8.decode(bytes);
      text = text
          .replaceFirst('DTSTART:20261205T020000Z', 'DTSTART:20261205T030000Z')
          .replaceFirst(
            RegExp(r'BEGIN:VEVENT\r\nUID:libur@contoh[\s\S]*?END:VEVENT\r\n'),
            '',
          );
      final updated = await open(
        'kuliah.ics',
        Uint8List.fromList(utf8.encode(text)),
      );
      expect(updated.duplicateOf, isNull);
      updated
        ..updateTarget = batch
        ..updateMode = BatchUpdateMode.replaceUnfinished
        ..setIcsOptions(category: Category.kuliah);
      await updated.refreshCandidates();
      final changed = updated.candidates.singleWhere(
        (c) => c.status == CandidateStatus.berubah,
      );
      expect(changed.sourceKey, 'rapat-utc@contoh');
      expect(changed.previous!.start, DateTime(2026, 12, 5, 10));
      expect(changed.spec.start, DateTime(2026, 12, 5, 11));
      expect(updated.missing.single.sourceKey, 'libur@contoh');
      await updated.commit();
      final list = await all();
      expect(
        list.where((o) => o.title.startsWith('Rapat daring')).single.start,
        DateTime(2026, 12, 5, 11),
      );
      expect(list.where((o) => o.title == 'Libur nasional'), isEmpty);
      expect((await repo.importBatches()), hasLength(1));
    },
  );

  test('preset tersimpan di database dan bisa dipakai lagi', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    final store = SqliteImportPresetStore(db, clock);
    final s = await open('roster.xlsx', fixture('roster_mendatar.xlsx'));
    s.setRosterMapping(
      s.rosterMapping.copyWith(
        codes: const {
          'OFF': ShiftMapping(code: 'OFF', meaning: 'Libur', allDay: true),
        },
      ),
    );
    await store.save(
      name: 'Roster kantor',
      kind: s.presetKind,
      body: s.presetBody(),
    );
    final presets = await store.list('roster');
    expect(presets.single.name, 'Roster kantor');

    final other = await open('roster.xlsx', fixture('roster_mendatar.xlsx'));
    final row = other.rosterMapping.dateRow;
    other.applyPreset(presets.single.body);
    expect(other.rosterMapping.codes['OFF']!.allDay, isTrue);
    expect(other.rosterMapping.dateRow, row, reason: 'struktur tidak ditimpa');
  });

  test('beban tahunan: 2.100 baris → 2.000 kandidat (dipotong), tersimpan '
      'tanpa kehilangan data (AC-17)', () async {
    final buf = StringBuffer()..writeln('Tanggal,Kegiatan,Jam');
    final start = DateTime(2026, 12, 1);
    for (var i = 0; i < 2100; i++) {
      final d = start.add(Duration(days: i % 366));
      buf.writeln(
        '${d.year}-${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')},Kegiatan $i,'
        '${(7 + i % 12).toString().padLeft(2, '0')}.00',
      );
    }
    final sw = Stopwatch()..start();
    final s = await open('besar.csv', Uint8List.fromList(utf8.encode('$buf')));
    final openMs = sw.elapsedMilliseconds;
    await s.refreshCandidates();
    final buildMs = sw.elapsedMilliseconds - openMs;
    expect(s.build.truncated, isTrue);
    expect(s.candidates, hasLength(2000));
    expect(s.chosen, hasLength(2000));
    final batch = await s.commit();
    final commitMs = sw.elapsedMilliseconds - openMs - buildMs;
    // ignore: avoid_print
    print(
      '2000 kandidat: buka ${openMs}ms, susun ${buildMs}ms, simpan ${commitMs}ms',
    );
    expect(batch.count, 2000);
    expect(await all(), hasLength(2000));
    expect(sw.elapsed, lessThan(const Duration(seconds: 60)));
  });
}
