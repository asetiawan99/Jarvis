import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/import/calendar_import.dart';
import 'package:jarvis/domain/import/layout_table.dart';
import 'package:jarvis/domain/import/month_calendar.dart';
import 'package:jarvis/domain/import_models.dart';
import 'package:jarvis/domain/models.dart';

import '../support/calendar_words.dart';

CalendarEntry entryOn(MonthCalendarPage p, int day, {bool list = false}) =>
    p.entries.firstWhere(
      (e) => e.dates.first.day == day && e.fromList == list,
      orElse: () => throw StateError('tidak ada kegiatan tanggal $day'),
    );

void main() {
  group('readMonthCalendar', () {
    test('kalender Januari: kotak, rentang, jam, dan daftar samping', () {
      final b = CalendarWordsBuilder(year: 2026, month: 1)..build();
      b
        ..cell(5, ['AWAL', 'SMT II'])
        ..span(8, 9, 'PENIMBANGAN BULANAN')
        ..cell(13, ['RAPAT 1 KOKURI:', 'KONSEP & PJ'])
        ..cell(14, ['SKL BIPEND', '08.00-10.00'])
        ..cell(16, ['ISRA’ MI’RAJ'])
        ..cell(23, ['MQ'], h: 24)
        ..cell(24, ['FSOG', 'PUNCAK'])
        ..sideHeading('LATIHAN HAFLAH & HUBBUL')
        ..sideLine('1.SENIN 12 JAN')
        ..sideLine('2.RABU 14 JAN')
        ..sideHeading('RAPAT EVENT')
        ..sideLine('6:')
        ..sideLine('Haflah')
        ..sideLine('10-11: Persiapan FDS');

      final p = readMonthCalendar(b.words, name: 'Hal 1')!;
      expect((p.year, p.month, p.yearGuessed), (2026, 1, false));
      expect(p.cells, hasLength(31));

      expect(entryOn(p, 5).title, 'AWAL SMT II');
      final span = entryOn(p, 8);
      expect(span.title, 'PENIMBANGAN BULANAN');
      expect(span.dates.map((d) => d.day), [8, 9]);
      expect(span.spanGuessed, isTrue);
      // "1" di dalam teks bukan tanggal 1.
      expect(entryOn(p, 13).title, 'RAPAT 1 KOKURI: KONSEP & PJ');
      final timed = entryOn(p, 14);
      expect(timed.title, 'SKL BIPEND');
      expect(timed.time, ((8, 0), (10, 0)));
      expect(entryOn(p, 16).title, 'ISRA’ MI’RAJ');
      // Huruf besar di kotak sebelah tidak tercampur.
      expect(entryOn(p, 23).title, 'MQ');
      expect(entryOn(p, 24).title, 'FSOG PUNCAK');
      expect(entryOn(p, 5).location, 'Hal 1!5 Jan');

      final lat = entryOn(p, 12, list: true);
      expect(lat.title, 'LATIHAN HAFLAH & HUBBUL');
      expect(entryOn(p, 14, list: true).title, 'LATIHAN HAFLAH & HUBBUL');
      expect(entryOn(p, 6, list: true).title, 'RAPAT EVENT: Haflah');
      final range = entryOn(p, 10, list: true);
      expect(range.dates.map((d) => d.day), [10, 11]);
      expect(range.title, 'RAPAT EVENT: Persiapan FDS');
    });

    test('baris ke-6 menumpang (23/30, 24/31) dan Senin di kolom pertama', () {
      final sunday = CalendarWordsBuilder(year: 2026, month: 8)..build();
      sunday
        ..cell(23, ['LOMBA'])
        ..cell(29, ['PROKER', '2027 & SKL', 'UNIT']);
      final p = readMonthCalendar(sunday.words, name: 'Hal 8')!;
      expect(p.cells.map((c) => c.date.day), contains(31));
      expect(entryOn(p, 23).title, 'LOMBA');
      // Baris terakhir kotak tidak terpotong.
      expect(entryOn(p, 29).title, 'PROKER 2027 & SKL UNIT');

      final monday = CalendarWordsBuilder(
        year: 2026,
        month: 12,
        sundayFirst: false,
      )..build();
      monday.cell(25, ['NATAL']);
      final q = readMonthCalendar(monday.words, name: 'Hal 12')!;
      expect(q.month, 12);
      expect(entryOn(q, 25).title, 'NATAL');
      expect(entryOn(q, 25).dates.single.weekday, DateTime.friday);
    });

    test('baris nama hari sejajar dengan daftar samping tetap dikenali', () {
      final b = CalendarWordsBuilder(year: 2026, month: 2)..build();
      b.cell(13, ['TARHIB']);
      // Item daftar besar setinggi baris nama hari.
      b.words.add(const TextBox('3.SENIN', 780, 112, 850, 136));
      b.words.add(const TextBox('9', 855, 112, 865, 136));
      b.words.add(const TextBox('FEB', 870, 112, 900, 136));
      final p = readMonthCalendar(b.words, name: 'Hal 2')!;
      expect(p.month, 2);
      expect(entryOn(p, 13).title, 'TARHIB');
      expect(entryOn(p, 9, list: true).title, '(tanpa judul)');
    });

    test('tahun tidak tertulis memakai tahun cadangan', () {
      final b = CalendarWordsBuilder(year: 2027, month: 3)..build();
      b.words.removeWhere((w) => w.text == '2027');
      b.cell(15, ['HADIR KEMBALI']);
      final p = readMonthCalendar(b.words, name: 'Hal 15', fallbackYear: 2027)!;
      expect(p.yearGuessed, isTrue);
      expect(entryOn(p, 15).dates.single, DateTime(2027, 3, 15));
    });

    test('tabel biasa bukan kalender', () {
      final words = [
        for (var r = 0; r < 10; r++) ...[
          TextBox('0$r/12/2026', 10, 20.0 * r, 60, 20.0 * r + 10),
          TextBox('Rapat', 120, 20.0 * r, 150, 20.0 * r + 10),
          TextBox('09.00', 300, 20.0 * r, 330, 20.0 * r + 10),
        ],
      ];
      expect(readMonthCalendar(words, name: 'Hal 1'), isNull);
    });

    test('teks rusak dari PDF dibersihkan', () {
      expect(cleanCalendarText('• ISRA�  MI�RAJ '), 'ISRA’ MI’RAJ');
    });
  });

  group('buildCalendarCandidates', () {
    MonthCalendarPage page() {
      final b = CalendarWordsBuilder(year: 2026, month: 12)..build();
      b
        ..cell(1, ['CLASSMEETING'])
        ..span(18, 19, 'DISKUSI ANAK')
        ..cell(23, ['BAGI RAPOR', '08.00-10.00'])
        ..cell(26, ['LIBUR YAYASAN'])
        ..sideHeading('RAPAT EVENT')
        ..sideLine('17: Bagi Rapor');
      return readMonthCalendar(b.words, name: 'Hal 12')!;
    }

    test('per hari, mulai tanggal, libur, daftar tidak tercentang', () {
      final build = buildCalendarCandidates(
        [page()],
        CalendarMapping(
          from: DateTime(2026, 12, 2),
          category: Category.pekerjaan,
        ),
        colors: {DateTime(2026, 12, 26): CellColor.red},
      );
      expect(build.skippedRows, 1, reason: '1 Des sebelum tanggal mulai');
      final c = build.candidates;
      expect(c.map((x) => (x.spec.start.day, x.spec.title)), [
        (17, 'RAPAT EVENT: Bagi Rapor'),
        (18, 'DISKUSI ANAK'),
        (19, 'DISKUSI ANAK'),
        (23, 'BAGI RAPOR'),
        (26, 'LIBUR YAYASAN'),
      ]);
      final diskusi = c.where((x) => x.spec.title == 'DISKUSI ANAK').toList();
      expect(diskusi.map((x) => x.spec.start.day), [18, 19]);
      expect(diskusi.first.note, contains('Hari 1 dari 2'));
      expect(diskusi.first.spec.allDay, isTrue);
      expect(diskusi.first.spec.reminder, ReminderOption.none);
      expect(diskusi.first.spec.category, Category.pekerjaan);
      expect(diskusi.first.includedByDefault, isTrue);

      final rapor = c.firstWhere((x) => x.spec.start.day == 23);
      expect(rapor.spec.allDay, isFalse);
      expect(rapor.spec.start, DateTime(2026, 12, 23, 8));
      expect(rapor.spec.end, DateTime(2026, 12, 23, 10));

      final libur = c.firstWhere((x) => x.spec.title == 'LIBUR YAYASAN');
      expect(libur.note, contains('Kotak merah'));
      expect(libur.spec.note, 'Kotak merah di kalender');

      final list = c.firstWhere((x) => x.spec.start.day == 17);
      expect(list.spec.title, 'RAPAT EVENT: Bagi Rapor');
      expect(list.needsReview, isTrue);
      expect(list.includedByDefault, isFalse);
      // Kunci sumber stabil dan unik.
      expect(c.map((x) => x.sourceKey).toSet(), hasLength(c.length));
      expect(diskusi.first.sourceKey, 'kal|2026-12-18|0');
    });

    test('rentang mengikuti warna kotak di baris yang sama', () {
      final b = CalendarWordsBuilder(year: 2026, month: 12)..build();
      b
        ..span(15, 16, 'KOKURIKULER')
        ..cell(18, ['RAPAT']);
      final p = readMonthCalendar(b.words, name: 'Hal 12')!;
      final build = buildCalendarCandidates(
        [p],
        CalendarMapping(from: DateTime(2026, 12, 1)),
        colors: {
          for (var d = 14; d <= 18; d++)
            DateTime(2026, 12, d): CellColor.yellow,
          DateTime(2026, 12, 19): CellColor.red,
        },
      );
      final kokuri = build.candidates
          .where((c) => c.spec.title == 'KOKURIKULER')
          .toList();
      // 14 kosong & kuning → ikut; 18 punya kegiatan sendiri → tidak.
      expect(kokuri.map((c) => c.spec.start.day), [14, 15, 16, 17]);
      expect(kokuri.first.note, contains('mengikuti warna kotak'));
      expect(
        build.candidates.where((c) => c.spec.title == 'RAPAT').single.spec.note,
        '',
      );
    });

    test('jam mulai pilihan pengguna untuk kegiatan tanpa jam', () {
      final build = buildCalendarCandidates(
        [page()],
        CalendarMapping(
          from: DateTime(2026, 12, 1),
          startMinutes: 7 * 60,
          reminder: ReminderOption.before30m,
        ),
      );
      final first = build.candidates.first;
      expect(first.spec.title, 'CLASSMEETING');
      expect(first.spec.allDay, isFalse);
      expect(first.spec.start, DateTime(2026, 12, 1, 7));
      expect(first.spec.reminder, ReminderOption.before30m);
      // Jam yang tertulis di kotak tetap dipakai.
      final rapor = build.candidates.firstWhere((x) => x.spec.start.day == 23);
      expect(rapor.spec.start.hour, 8);
      expect(
        build.candidates.every((x) => x.status == CandidateStatus.baru),
        isTrue,
      );
    });
  });
}
