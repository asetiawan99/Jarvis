import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:jarvis/app/import_session.dart';
import 'package:jarvis/data/import/image_prep.dart';
import 'package:jarvis/data/sqlite_agenda_repository.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:jarvis/domain/import/date_text.dart';
import 'package:jarvis/domain/import/document_ports.dart';
import 'package:jarvis/domain/import/layout_table.dart';
import 'package:jarvis/domain/import_models.dart';

import '../sqlite_test_helpers.dart';
import '../support/calendar_words.dart';

TextBox w(String t, double x, int row) =>
    TextBox(t, x, 20.0 * row, x + t.length * 5.0, 20.0 * row + 10);

List<TextBox> tableWords() => [
  w('Tanggal', 10, 0),
  w('Kegiatan', 120, 0),
  w('Jam', 300, 0),
  w('01/12/2026', 10, 1),
  w('Rapat', 120, 1),
  w('K3', 152, 1),
  w('09.00', 300, 1),
  w('03/12/2026', 10, 2),
  w('Inspeksi', 120, 2),
  w('08.00', 300, 2),
];

class FakePdf implements PdfReaderPort {
  FakePdf(this.pages, {this.password = false, this.render});

  final List<PdfPageContent> pages;
  final bool password;

  /// Gambar halaman selebar [width] piksel; null = byte palsu.
  final Uint8List Function(int width)? render;
  bool closed = false;

  @override
  Future<PdfDocumentHandle> open(Uint8List bytes, {int maxPages = 50}) async {
    if (password) {
      throw const PdfOpenException('PDF dilindungi kata sandi.');
    }
    return _Doc(this);
  }
}

class _Doc implements PdfDocumentHandle {
  _Doc(this.owner);

  final FakePdf owner;

  @override
  List<PdfPageContent> get pages => owner.pages;

  @override
  int get totalPages => owner.pages.length;

  @override
  Future<Uint8List> renderPng(int pageNumber, {int width = 1600}) async =>
      owner.render?.call(width) ?? Uint8List.fromList([pageNumber]);

  @override
  Future<void> close() async => owner.closed = true;
}

class FakeOcr implements OcrEngine {
  FakeOcr(this.words);

  final List<TextBox> words;
  int calls = 0;

  @override
  Future<List<TextBox>> recognize(Uint8List png) async {
    calls++;
    return words;
  }
}

void main() {
  setUpAll(initSqliteForTests);

  late SqliteAgendaRepository repo;
  final clock = FixedClock(DateTime(2026, 11, 28, 9));
  final pdfBytes = Uint8List.fromList(utf8.encode('%PDF-1.7 contoh'));

  setUp(() async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    repo = SqliteAgendaRepository(db, clock);
  });

  test(
    'PDF teks: tiap halaman jadi tabel, gabungan, dan bisa diimpor',
    () async {
      final pdf = FakePdf([
        PdfPageContent(number: 1, words: tableWords(), width: 600, height: 800),
        PdfPageContent(number: 2, words: tableWords(), width: 600, height: 800),
      ]);
      final s = await ImportSession.open(
        fileName: 'jadwal.pdf',
        bytes: pdfBytes,
        clock: clock,
        repository: repo,
        tools: ImportTools(pdf: pdf),
      );
      expect(s.format, ImportFormat.pdfText);
      expect(s.isPdf, isTrue);
      expect(s.sheets.map((x) => x.name), ['Hal 1', 'Hal 2', 'Hal 1–2']);
      expect(s.mode, TableMode.table);
      s.selectSheet(0);
      expect(s.pendingDecisions, contains(contains('urutan tanggal')));
      s.setTableMapping(
        s.tableMapping.copyWith(dateOrder: () => DateOrder.dmy),
      );
      await s.refreshCandidates();
      expect(s.chosen.map((c) => c.spec.title), ['Rapat K3', 'Inspeksi']);
      expect(s.chosen.first.spec.start, DateTime(2026, 12, 1, 9));
      expect(s.chosen.first.sourceLocation, startsWith('Hal 1!'));
      expect((await s.sourcePng())!.single, 1);
      final batch = await s.commit();
      expect(batch.format, ImportFormat.pdfText);
      s.dispose();
      expect(pdf.closed, isTrue, reason: 'dokumen ditutup');
    },
  );

  test(
    'PDF scan: OCR per halaman, hasil wajib ditinjau (tidak tercentang)',
    () async {
      final pdf = FakePdf([
        const PdfPageContent(number: 1, words: [], width: 600, height: 800),
      ]);
      final ocr = FakeOcr(tableWords());
      final s = await ImportSession.open(
        fileName: 'scan.pdf',
        bytes: pdfBytes,
        clock: clock,
        repository: repo,
        tools: ImportTools(pdf: pdf, ocr: ocr),
      );
      expect(s.format, ImportFormat.pdfScan);
      expect(s.sheetNeedsOcr, isTrue);
      await s.ocrCurrentSheet();
      expect(ocr.calls, 1);
      expect(s.sheetNeedsOcr, isFalse);
      expect(s.ocrSheets, {0});
      s.setTableMapping(
        s.tableMapping.copyWith(dateOrder: () => DateOrder.dmy),
      );
      await s.refreshCandidates();
      expect(s.candidates, hasLength(2));
      expect(s.candidates.every((c) => c.needsReview), isTrue);
      expect(s.chosen, isEmpty, reason: 'pengguna yang mencentang');
      s.toggle(s.candidates.first.sourceKey, true);
      expect(s.chosen, hasLength(1));
      // Diperbaiki lewat formulir: tidak lagi butuh tinjauan.
      await s.applyEdit(
        s.candidates.last.sourceKey,
        s.candidates.last.spec.copyWith(title: 'Inspeksi SP 21'),
      );
      final fixed = s.candidates.last;
      expect(fixed.needsReview, isFalse);
      expect(s.chosen.map((c) => c.spec.title), contains('Inspeksi SP 21'));
      s.dispose();
    },
  );

  test(
    'PDF kalender bulanan: mode Kalender, libur dari warna, mulai tanggal',
    () async {
      final b = CalendarWordsBuilder(year: 2026, month: 12)..build();
      b
        ..cell(1, ['CLASSMEETING'])
        ..cell(5, ['FINALISASI', 'RKA 2027'])
        ..cell(26, ['LIBUR YAYASAN'])
        ..sideHeading('RAPAT EVENT')
        ..sideLine('17: Bagi Rapor');
      const pageW = 900.0;
      const pageH = 650.0;
      // Kotak 26 Des (Sabtu, baris ke-4) berwarna merah.
      final col = b.colOf(26);
      final row = b.rowOf(26);
      Uint8List render(int width) {
        final k = width / pageW;
        final image = img.Image(width: width, height: (pageH * k).round());
        img.fill(image, color: img.ColorRgb8(250, 250, 250));
        final x0 =
            CalendarWordsBuilder.left + col * CalendarWordsBuilder.colWidth;
        final y0 =
            CalendarWordsBuilder.rowTop0 + row * CalendarWordsBuilder.rowHeight;
        img.fillRect(
          image,
          x1: (x0 * k).round(),
          y1: (y0 * k).round(),
          x2: ((x0 + CalendarWordsBuilder.colWidth) * k).round(),
          y2: ((y0 + CalendarWordsBuilder.rowHeight) * k).round(),
          color: img.ColorRgb8(255, 50, 50),
        );
        return Uint8List.fromList(img.encodePng(image));
      }

      final s = await ImportSession.open(
        fileName: 'kaldik.pdf',
        bytes: pdfBytes,
        clock: clock,
        repository: repo,
        tools: ImportTools(
          pdf: FakePdf([
            PdfPageContent(
              number: 1,
              words: b.words,
              width: pageW,
              height: pageH,
            ),
          ], render: render),
        ),
      );
      expect(s.hasCalendar, isTrue);
      expect(s.mode, TableMode.calendar);
      expect(s.calendarPages.single.month, 12);
      expect(s.holidayCount, 1);
      expect(s.pendingDecisions, isEmpty);
      // Jam: 28 Nov 2026 → semua kegiatan Desember ikut.
      await s.refreshCandidates();
      expect(s.candidates.map((c) => c.spec.title), [
        'CLASSMEETING',
        'FINALISASI RKA 2027',
        'RAPAT EVENT: Bagi Rapor',
        'LIBUR YAYASAN',
      ]);
      expect(s.chosen, hasLength(3), reason: 'daftar samping tidak dicentang');
      expect(s.candidates.last.spec.note, 'Kotak merah di kalender');

      s.setCalendarMapping(
        s.calendarMapping.copyWith(from: DateTime(2026, 12, 2)),
      );
      await s.refreshCandidates();
      expect(s.candidates, hasLength(3));
      expect(s.sourceDetail, startsWith('Kalender bulanan Hal 1'));
      final batch = await s.commit();
      expect(batch.count, 2);
      s.dispose();
    },
  );

  test('PDF berpassword ditolak dengan pesan', () async {
    expect(
      () => ImportSession.open(
        fileName: 'rahasia.pdf',
        bytes: pdfBytes,
        clock: clock,
        repository: repo,
        tools: ImportTools(pdf: FakePdf(const [], password: true)),
      ),
      throwsA(
        isA<ImportOpenException>().having(
          (e) => e.message,
          'message',
          contains('kata sandi'),
        ),
      ),
    );
  });

  test('foto: OCR → tabel; tanpa teks ditolak dengan saran', () async {
    final png = Uint8List.fromList([1, 2, 3]);
    final s = await ImportSession.openImage(
      fileName: 'foto.jpg',
      original: png,
      png: png,
      clock: clock,
      repository: repo,
      tools: ImportTools(ocr: FakeOcr(tableWords())),
    );
    expect(s.isImage, isTrue);
    expect(s.format, ImportFormat.image);
    s.setTableMapping(s.tableMapping.copyWith(dateOrder: () => DateOrder.dmy));
    await s.refreshCandidates();
    expect(s.candidates.every((c) => c.needsReview), isTrue);
    expect(await s.sourcePng(), png);

    expect(
      () => ImportSession.openImage(
        fileName: 'gelap.jpg',
        original: png,
        png: png,
        clock: clock,
        repository: repo,
        tools: ImportTools(ocr: FakeOcr(const [])),
      ),
      throwsA(
        isA<ImportOpenException>().having(
          (e) => e.message,
          'message',
          contains('Tidak ada teks'),
        ),
      ),
    );
  });

  test('foto diputar lalu dipotong sesuai kotak, keluar PNG', () async {
    // 200×100, separuh kiri hitam, separuh kanan putih.
    final src = img.Image(width: 200, height: 100);
    img.fill(src, color: img.ColorRgb8(255, 255, 255));
    img.fillRect(
      src,
      x1: 0,
      y1: 0,
      x2: 99,
      y2: 99,
      color: img.ColorRgb8(0, 0, 0),
    );
    final bytes = Uint8List.fromList(img.encodePng(src));

    final rotated = img.decodePng(
      await prepareImageForOcr(bytes, quarterTurns: 1),
    )!;
    expect((rotated.width, rotated.height), (100, 200));
    // Searah jarum jam: bagian kiri (hitam) pindah ke atas.
    expect(rotated.getPixel(50, 10).r, 0);
    expect(rotated.getPixel(50, 190).r, 255);

    final cropped = img.decodePng(
      await prepareImageForOcr(bytes, crop: const CropRect(0.5, 0, 1, 1)),
    )!;
    expect((cropped.width, cropped.height), (100, 100));
    expect(cropped.getPixel(10, 10).r, 255, reason: 'hanya bagian putih');

    expect(
      () => prepareImageForOcr(Uint8List.fromList([9, 9, 9])),
      throwsA(isA<Object>()),
    );
  });
}
