import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/data/import/csv_reader.dart';
import 'package:jarvis/data/import/ics_time.dart';
import 'package:jarvis/data/import/xlsx_reader.dart';
import 'package:jarvis/domain/import/classify.dart';
import 'package:jarvis/domain/import/date_text.dart';
import 'package:jarvis/domain/import/ics.dart';
import 'package:jarvis/domain/import/ics_import.dart';
import 'package:jarvis/domain/import/roster_import.dart';
import 'package:jarvis/domain/import/table_import.dart';
import 'package:jarvis/domain/import_models.dart';
import 'package:jarvis/domain/models.dart';

import 'import_readers_test.dart' show fixture;

const shifts = {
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
  'OS': ShiftMapping(code: 'OS', meaning: 'Office', startHour: 8, endHour: 17),
  'OFF': ShiftMapping(code: 'OFF', meaning: 'Libur', allDay: true),
  'CUTI': ShiftMapping(code: 'CUTI', meaning: 'Cuti', allDay: true),
};

void main() {
  group('roster mendatar', () {
    final sheet = const XlsxReader()
        .read(fixture('roster_mendatar.xlsx'))
        .first;

    test('baris tanggal, kolom nama, dan nama ditebak', () {
      final m = guessRosterMapping(sheet)!;
      expect(m.dateRow, 1);
      expect(m.nameColumn, 0);
      expect(m.firstDateColumn, 2);
      expect(rosterNames(sheet, m), ['Andi', 'Budi', 'Citra']);
    });

    test('tanpa nama target tidak ada kandidat (nama lain tidak diimpor)', () {
      final m = guessRosterMapping(sheet)!;
      expect(
        buildRosterSheetCandidates(sheet, m, zoneLabel: '').candidates,
        isEmpty,
      );
    });

    test(
      'satu nama: shift malam esok hari, off seharian, kode tak dikenal',
      () {
        final m = guessRosterMapping(sheet)!
            .copyWith(targetName: () => 'andi', codes: shifts);
        expect(rosterCodes(sheet, m), containsAll(['S', 'M', 'X', 'CUTI']));
        final b = buildRosterSheetCandidates(sheet, m, zoneLabel: 'WITA');
        // 14 hari, satu sel "-" dilewati.
        expect(b.candidates, hasLength(13));
        expect(b.unknownCodes, {'X'});
        final night = b.candidates[2];
        expect(night.spec.title, 'Shift malam');
        expect(night.spec.start, DateTime(2026, 12, 3, 23));
        expect(night.spec.end, DateTime(2026, 12, 4, 7));
        final off = b.candidates[4];
        expect(off.spec.allDay, isTrue);
        expect(off.spec.reminder, ReminderOption.none);
        final x = b.candidates.firstWhere((c) => c.code == 'X');
        expect(x.status, CandidateStatus.bermasalah);
        expect(x.problem, contains('belum dipetakan'));
        // Huruf kecil "s" tetap dikenali sebagai S.
        expect(
          b.candidates.where((c) => c.spec.title == 'Shift pagi'),
          hasLength(4),
        );
        expect(night.sourceLocation, 'Roster Des 2026!E3');
        expect(night.sourceKey, 'Roster Des 2026|andi|2026-12-3');
      },
    );

    test('header nomor hari wajib dipilih bulan dan tahunnya', () {
      final s = const XlsxReader()
          .read(fixture('roster_nomor_hari.xlsx'))
          .first;
      final m = guessRosterMapping(s)!
          .copyWith(targetName: () => 'Andi', codes: shifts);
      final pending = buildRosterSheetCandidates(s, m, zoneLabel: '');
      expect(pending.needsYear, isTrue);
      expect(pending.candidates.every((c) => c.blocked), isTrue);
      final ok = buildRosterSheetCandidates(
        s,
        m.copyWith(assumedYear: () => 2027, assumedMonth: () => 1),
        zoneLabel: '',
      );
      expect(ok.candidates.any((c) => c.blocked), isFalse);
      expect(ok.candidates.first.spec.start, DateTime(2027, 1, 1, 7));
    });

    test('preset pemetaan bisa disimpan dan dibaca ulang', () {
      const m = RosterMapping(
        dateRow: 1,
        firstDateColumn: 2,
        targetName: 'Andi',
        codes: shifts,
      );
      final back = RosterMapping.fromJson(
        (jsonDecode(jsonEncode(m.toJson())) as Map).cast<String, Object?>(),
      );
      expect(back.codes['M']!.overnight, isTrue);
      expect(back.codes['OFF']!.allDay, isTrue);
      expect(back.firstDateColumn, 2);
    });
  });

  group('tabel satu kegiatan per baris', () {
    final sheet = const XlsxReader().read(fixture('jadwal_kuliah.xlsx')).first;

    test('kolom ditebak dari judul kolom', () {
      final m = guessTableMapping(sheet);
      expect(m.headerRow, 1);
      expect(m.dateColumn, 0);
      expect(m.titleColumn, 1);
      expect(m.startColumn, 2);
      expect(m.noteColumn, 3);
      expect(m.categoryColumn, 4);
    });

    test('rentang jam, tanggal+jam dari sel, dan baris bermasalah', () {
      final m = guessTableMapping(sheet)
          .copyWith(dateOrder: () => DateOrder.dmy);
      final b = buildTableCandidates(sheet, m, zoneLabel: '');
      expect(b.skippedRows, 1, reason: 'baris kosong dilewati');
      final c = b.candidates;
      expect(c[0].spec.title, 'Basis Data');
      expect(c[0].spec.start, DateTime(2026, 12, 1, 8));
      expect(c[0].spec.end, DateTime(2026, 12, 1, 9, 40));
      expect(c[0].spec.category, Category.kuliah);
      expect(c[0].spec.note, 'R. 201');
      expect(c[1].spec.start, DateTime(2026, 12, 2, 10));
      expect(
        c[2].spec.start,
        DateTime(2026, 12, 3, 13),
        reason: 'jam di sel tanggal',
      );
      expect(c[3].blocked, isTrue, reason: 'judul kosong');
      expect(c[4].problem, contains('tidak ada di kalender'));
      expect(c[5].spec.allDay, isTrue, reason: 'tanpa jam → seharian');
      expect(c[5].note, contains('tanpa jam'));
    });
  });

  group('CSV', () {
    test('tanggal ambigu memblokir sampai urutan dipilih', () {
      final sheet = const CsvReader()
          .read(fixture('jadwal_semicolon_bom.csv'), sheetName: 'csv')
          .sheet;
      final m = guessTableMapping(sheet);
      expect(m.endColumn, 3);
      final pending = buildTableCandidates(sheet, m, zoneLabel: '');
      expect(pending.needsDateOrder, isTrue);
      expect(pending.candidates.first.blocked, isTrue);
      final dmy = buildTableCandidates(
        sheet,
        m.copyWith(dateOrder: () => DateOrder.dmy),
        zoneLabel: '',
      );
      expect(dmy.candidates.first.spec.start, DateTime(2027, 2, 1, 9));
      expect(dmy.candidates.first.spec.note, 'Ruang rapat; lantai 2');
      expect(dmy.candidates.last.spec.end, isNull);
      final mdy = buildTableCandidates(
        sheet,
        m.copyWith(dateOrder: () => DateOrder.mdy),
        zoneLabel: '',
      );
      expect(mdy.candidates.first.spec.start, DateTime(2027, 1, 2, 9));
    });
  });

  group('ICS', () {
    final events = parseIcs(utf8.decode(fixture('kuliah.ics')));
    // Perangkat di WITA (UTC+8); file memakai Asia/Jakarta (UTC+7).
    final convert = icsConverter('Asia/Makassar');
    CandidateBuild build() => buildIcsCandidates(
      events,
      rangeStart: DateTime(2026, 11, 28),
      rangeEnd: DateTime(2027, 11, 28),
      sourceName: 'kuliah.ics',
      toLocal: convert,
      category: Category.kuliah,
    );

    test('baris terlipat, escape, VALARM diabaikan', () {
      expect(events.first.summary, 'Kuliah Basis Data');
      final rapat = events.firstWhere((e) => e.uid == 'rapat-utc@contoh');
      expect(rapat.summary, 'Rapat daring, sesi 1');
      expect(rapat.description, 'Baris pertama\nBaris kedua');
      expect(rapat.duration, const Duration(hours: 1, minutes: 30));
    });

    test('TZID dan UTC dikonversi ke zona perangkat (instant sama)', () {
      final c = build().candidates;
      final bd = c.firstWhere((x) => x.sourceKey == 'kuliah-basisdata@contoh');
      // 08.00 WIB = 09.00 WITA.
      expect(bd.spec.start, DateTime(2026, 11, 30, 9));
      expect(bd.spec.end, DateTime(2026, 11, 30, 10, 40));
      expect(bd.spec.repeat.frequency, RepeatFrequency.weekly);
      expect(bd.spec.repeat.weekdays, {DateTime.monday, DateTime.wednesday});
      expect(bd.spec.repeat.until, isNotNull);
      final rapat = c.firstWhere((x) => x.sourceKey == 'rapat-utc@contoh');
      expect(
        rapat.spec.start,
        DateTime(2026, 12, 5, 10),
      ); // 02.00Z → 10.00 WITA
      expect(rapat.spec.end, DateTime(2026, 12, 5, 11, 30));
    });

    test('EXDATE dan RECURRENCE-ID tidak dibuang diam-diam', () {
      final rpl = build().candidates
          .where((x) => x.sourceKey.startsWith('kuliah-rpl@contoh|'))
          .toList();
      // 1, 8 (EXDATE), 15 (dipindah), 22 Desember → 3 kemunculan.
      expect(rpl, hasLength(3));
      expect(rpl.map((x) => x.spec.start.day), [1, 15, 22]);
      final moved = rpl[1];
      expect(moved.spec.title, 'Kuliah RPL (ruang pindah)');
      expect(moved.spec.start, DateTime(2026, 12, 15, 14)); // 13.00 WIB
      expect(rpl.every((x) => x.note!.contains('Diuraikan')), isTrue);
    });

    test('COUNT dan BYDAY bernomor diuraikan; batal dan rusak ditandai', () {
      final c = build();
      expect(
        c.candidates.where((x) => x.sourceKey.startsWith('asistensi@contoh|')),
        hasLength(3),
      );
      final monthly = c.candidates
          .where((x) => x.sourceKey.startsWith('senin-kedua@contoh|'))
          .toList();
      expect(monthly.length, 12);
      expect(monthly.first.spec.start, DateTime(2026, 12, 14, 10));
      expect(monthly[1].spec.start, DateTime(2027, 1, 11, 10));
      final cancelled = c.candidates.firstWhere(
        (x) => x.sourceKey == 'batal@contoh',
      );
      expect(cancelled.blocked, isTrue);
      expect(cancelled.problem, contains('Dibatalkan'));
      expect(
        c.candidates
            .firstWhere((x) => x.sourceKey == 'tanpa-mulai@contoh')
            .blocked,
        isTrue,
      );
      expect(c.skippedRows, 1, reason: 'kejadian 2025 di luar rentang');
      final libur = c.candidates.firstWhere(
        (x) => x.sourceKey == 'libur@contoh',
      );
      expect(libur.spec.allDay, isTrue);
      expect(libur.spec.start, DateTime(2026, 12, 25));
    });
  });

  group('duplikat dan pembaruan', () {
    final spec = EventSpec(
      title: 'Shift Pagi',
      start: DateTime(2026, 12, 1, 7),
      end: DateTime(2026, 12, 1, 15),
    );
    ImportCandidate cand(String key, EventSpec s) =>
        ImportCandidate(sourceLocation: key, sourceKey: key, code: '', spec: s);

    test('judul sama tetapi waktu beda bukan duplikat', () {
      final existing = [
        Occurrence(
          id: 'o1',
          eventId: 'e1',
          originalStart: spec.start,
          details: spec.copyWith(title: 'shift  pagi'),
        ),
      ];
      final r = classifyCandidates([
        cand('a', spec),
        cand('b', spec.copyWith(start: DateTime(2026, 12, 1, 8))),
      ], existing: existing);
      expect(r.candidates[0].status, CandidateStatus.mungkinDuplikat);
      expect(r.candidates[0].includedByDefault, isFalse);
      expect(r.candidates[1].status, CandidateStatus.baru);
    });

    test('pembaruan: sama, berubah (dengan isi lama), diedit, dan hilang', () {
      ImportRecord rec(String key, EventSpec s, {bool edited = false}) =>
          ImportRecord(
            batchId: 'b',
            sourceKey: key,
            location: key,
            eventId: 'e-$key',
            spec: s,
            editedLocally: edited,
          );
      final later = spec.copyWith(start: DateTime(2026, 12, 1, 8));
      final r = classifyCandidates(
        [cand('same', spec), cand('changed', later), cand('edited', later)],
        existing: const [],
        previous: [
          rec('same', spec),
          rec('changed', spec),
          rec('edited', spec, edited: true),
          rec('gone', spec),
        ],
      );
      expect(r.candidates[0].status, CandidateStatus.sama);
      expect(r.candidates[1].status, CandidateStatus.berubah);
      expect(r.candidates[1].previous!.start, spec.start);
      expect(r.candidates[1].includedByDefault, isTrue);
      expect(r.candidates[2].status, CandidateStatus.berubah);
      expect(r.candidates[2].editedLocally, isTrue);
      expect(r.candidates[2].includedByDefault, isFalse);
      expect(r.missing.single.sourceKey, 'gone');
    });
  });
}
