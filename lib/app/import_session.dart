import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../data/import/calendar_colors.dart';
import '../data/import/csv_reader.dart';
import '../data/import/ics_time.dart';
import '../data/import/xlsx_reader.dart';
import '../domain/agenda_repository.dart';
import '../domain/category_catalog.dart';
import '../domain/clock.dart';
import '../domain/import/calendar_import.dart';
import '../domain/import/classify.dart';
import '../domain/import/document_ports.dart';
import '../domain/import/file_check.dart';
import '../domain/import/ics.dart';
import '../domain/import/ics_import.dart';
import '../domain/import/layout_table.dart';
import '../domain/import/month_calendar.dart';
import '../domain/import/roster_import.dart';
import '../domain/import/sheet.dart';
import '../domain/import/table_import.dart';
import '../domain/import_models.dart';
import '../domain/models.dart';

/// Cara membaca isi tabel.
enum TableMode {
  table('Tabel (satu kegiatan per baris)'),
  roster('Roster mendatar (tanggal di kolom)'),
  calendar('Kalender bulanan (kegiatan di kotak tanggal)');

  const TableMode(this.label);
  final String label;
}

/// Pembaca PDF dan OCR (platform); kosong di test yang tidak memakainya.
class ImportTools {
  const ImportTools({this.pdf, this.ocr});

  final PdfReaderPort? pdf;
  final OcrEngine? ocr;
}

class ImportOpenException implements Exception {
  const ImportOpenException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Isi file yang sudah dibaca (hasil isolate).
class _Parsed {
  const _Parsed({this.sheets = const [], this.events = const [], this.csv});

  final List<SourceSheet> sheets;
  final List<IcsEvent> events;
  final CsvReadResult? csv;
}

_Parsed _parse(
  ImportFormat format,
  Uint8List bytes,
  String name,
  TextEncodingChoice encoding,
  CsvDelimiter delimiter,
) {
  switch (format) {
    case ImportFormat.xlsx:
      return _Parsed(sheets: const XlsxReader().read(bytes));
    case ImportFormat.csv:
      final r = const CsvReader().read(
        bytes,
        sheetName: name,
        encoding: encoding,
        delimiter: delimiter,
      );
      return _Parsed(sheets: [r.sheet], csv: r);
    case ImportFormat.ics:
      final (text, _) = CsvReader.decode(bytes, TextEncodingChoice.auto);
      return _Parsed(events: parseIcs(text));
    case _:
      throw const ImportOpenException('Format ini dibaca di luar isolate.');
  }
}

/// Satu sesi impor dari pilih file sampai simpan (UI-07..UI-09).
/// Membatalkan sebelum [commit] tidak membuat kegiatan apa pun (AC-13).
class ImportSession extends ChangeNotifier {
  ImportSession._({
    required this.fileName,
    required this.format,
    required this.fileHash,
    required this.clock,
    required this.repository,
    required String deviceZone,
    this._bytes,
    this._parsed = const _Parsed(),
    this.tools = const ImportTools(),
    this._pdf,
    this._sheetPages = const {},
    Set<int> ocrSheets = const {},
    this._imagePng,
    Map<int, MonthCalendarPage> calendars = const {},
    Map<DateTime, CellColor> colors = const {},
    this._combinedIndex,
    int initialSheet = 0,
  }) : ocrSheets = {...ocrSheets},
       _calendars = {...calendars},
       _colors = {...colors},
       _toLocal = deviceZone.isEmpty ? icsWallTime : icsConverter(deviceZone) {
    final now = clock.now();
    icsRangeStart = DateTime(now.year, now.month, now.day);
    calendarMapping = CalendarMapping(from: icsRangeStart);
    batchName = _defaultBatchName();
    sheetIndex = initialSheet;
    _guess();
  }

  final String fileName;
  final ImportFormat format;
  final String fileHash;
  final Clock clock;
  final AgendaRepository repository;
  final Uint8List? _bytes;
  final IcsTimeConverter _toLocal;
  _Parsed _parsed;
  final ImportTools tools;
  final PdfDocumentHandle? _pdf;
  final Uint8List? _imagePng;

  /// Indeks sheet → nomor halaman PDF.
  final Map<int, int> _sheetPages;

  /// Sheet yang isinya hasil OCR (wajib ditinjau baris per baris).
  final Set<int> ocrSheets;

  /// Halaman kalender bulanan yang dikenali, per indeks sheet.
  final Map<int, MonthCalendarPage> _calendars;

  /// Warna latar kotak tanggal (merah = libur) dari gambar halaman.
  final Map<DateTime, CellColor> _colors;

  /// Indeks sheet gabungan semua halaman PDF teks.
  final int? _combinedIndex;

  bool get hasCalendar => _calendars.isNotEmpty;

  /// Kalender pada bagian yang dipilih: satu halaman, atau semua halaman
  /// kalender bila bagian gabungan dipilih.
  List<MonthCalendarPage> get calendarPages {
    final one = _calendars[sheetIndex];
    if (one != null) return [one];
    if (sheetIndex == _combinedIndex) {
      final keys = _calendars.keys.toList()..sort();
      return [for (final k in keys) _calendars[k]!];
    }
    return const [];
  }

  int get holidayCount =>
      _colors.values.where((c) => c == CellColor.red).length;

  late CalendarMapping calendarMapping;

  bool get isPdf => _pdf != null;
  bool get isImage => _imagePng != null;

  /// Sheet ini halaman PDF hasil scan yang belum dibaca OCR.
  bool get sheetNeedsOcr =>
      isPdf &&
      _sheetPages.containsKey(sheetIndex) &&
      !ocrSheets.contains(sheetIndex) &&
      (sheet?.isEmpty ?? false);

  bool ocrRunning = false;

  @override
  void dispose() {
    unawaited(_pdf?.close());
    super.dispose();
  }

  // ------------------------------------------------------------- pembukaan

  /// Memeriksa dan membaca file di isolate terpisah agar UI tidak membeku.
  static Future<ImportSession> open({
    required String fileName,
    required Uint8List bytes,
    required Clock clock,
    required AgendaRepository repository,
    String deviceZone = '',
    ImportTools tools = const ImportTools(),
  }) async {
    final check = checkImportFile(fileName, bytes, pdfAndImages: true);
    if (!check.accepted) throw ImportOpenException(check.rejection!);
    final format = check.format!;
    final hex = await hashOf(bytes);
    if (format == ImportFormat.pdfText) {
      return _openPdf(
        fileName: fileName,
        bytes: bytes,
        hash: hex,
        clock: clock,
        repository: repository,
        deviceZone: deviceZone,
        tools: tools,
      );
    }
    if (format == ImportFormat.image) {
      throw const ImportOpenException(
        'Foto harus disiapkan (putar/potong) sebelum dibaca.',
      );
    }
    _Parsed parsed;
    try {
      parsed = await Isolate.run(
        () => _parse(
          format,
          bytes,
          fileName,
          TextEncodingChoice.auto,
          CsvDelimiter.auto,
        ),
      );
    } on ImportOpenException {
      rethrow;
    } on XlsxReadException catch (e) {
      throw ImportOpenException(e.message);
    } on IcsParseException catch (e) {
      throw ImportOpenException(e.message);
    } on Object {
      throw const ImportOpenException(
        'File tidak bisa dibaca. Pastikan file tidak rusak.',
      );
    }
    if (format != ImportFormat.ics && parsed.sheets.every((s) => s.isEmpty)) {
      throw const ImportOpenException('File tidak berisi data.');
    }
    if (format == ImportFormat.ics && parsed.events.isEmpty) {
      throw const ImportOpenException('Kalender tidak berisi kegiatan.');
    }
    final session = ImportSession._(
      fileName: fileName,
      format: format,
      fileHash: hex,
      clock: clock,
      repository: repository,
      deviceZone: deviceZone,
      bytes: bytes,
      parsed: parsed,
    );
    session.duplicateOf = await repository.batchByHash(hex);
    session.encoding = parsed.csv?.encoding ?? TextEncodingChoice.auto;
    session.delimiter = parsed.csv?.delimiter ?? CsvDelimiter.auto;
    return session;
  }

  static Future<String> hashOf(Uint8List bytes) async {
    final hash = await Sha256().hash(bytes);
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static Future<ImportSession> _openPdf({
    required String fileName,
    required Uint8List bytes,
    required String hash,
    required Clock clock,
    required AgendaRepository repository,
    required String deviceZone,
    required ImportTools tools,
  }) async {
    final reader = tools.pdf;
    if (reader == null) {
      throw const ImportOpenException('Pembaca PDF tidak tersedia.');
    }
    final PdfDocumentHandle doc;
    try {
      doc = await reader.open(bytes, maxPages: ImportLimits.maxPdfPages);
    } on PdfOpenException catch (e) {
      throw ImportOpenException(e.message);
    }
    final sheets = <SourceSheet>[];
    final pages = <int, int>{};
    for (final p in doc.pages) {
      pages[sheets.length] = p.number;
      sheets.add(
        p.isScan
            ? SourceSheet(name: 'Hal ${p.number}', rows: const [])
            : layoutToSheet(p.words, name: 'Hal ${p.number}'),
      );
    }
    final textSheets = sheets.where((s) => !s.isEmpty).toList();
    int? combined;
    if (textSheets.length > 1) {
      combined = sheets.length;
      sheets.add(
        SourceSheet(
          name: 'Hal ${doc.pages.first.number}–${doc.pages.last.number}',
          rows: [for (final s in textSheets) ...s.rows],
        ),
      );
    }
    // Kalender bulanan (mis. kalender pendidikan) dikenali per halaman.
    final calendars = <int, MonthCalendarPage>{};
    final colors = <DateTime, CellColor>{};
    int? lastYear;
    for (var i = 0; i < doc.pages.length; i++) {
      final p = doc.pages[i];
      if (p.isScan) continue;
      final cal = readMonthCalendar(
        p.words,
        name: 'Hal ${p.number}',
        fallbackYear: lastYear,
      );
      if (cal == null) continue;
      calendars[i] = cal;
      lastYear = cal.year;
      colors.addAll(await _colorsOf(doc, p, cal));
    }
    final allScan = doc.pages.every((p) => p.isScan);
    final session = ImportSession._(
      fileName: fileName,
      format: allScan ? ImportFormat.pdfScan : ImportFormat.pdfText,
      fileHash: hash,
      clock: clock,
      repository: repository,
      deviceZone: deviceZone,
      bytes: bytes,
      parsed: _Parsed(sheets: sheets),
      tools: tools,
      pdf: doc,
      sheetPages: pages,
      calendars: calendars,
      colors: colors,
      combinedIndex: combined,
      initialSheet: calendars.length > 1 && combined != null
          ? combined
          : (calendars.keys.isEmpty ? 0 : calendars.keys.first),
    );
    session.pdfTotalPages = doc.totalPages;
    session.duplicateOf = await repository.batchByHash(hash);
    return session;
  }

  /// Warna kotak dibaca dari gambar kecil halaman; gagal = tanpa warna.
  static Future<Map<DateTime, CellColor>> _colorsOf(
    PdfDocumentHandle doc,
    PdfPageContent page,
    MonthCalendarPage cal,
  ) async {
    if (page.width <= 0) return const {};
    try {
      const width = 800;
      final png = await doc.renderPng(page.number, width: width);
      return await cellColorsFromPng(png, width / page.width, cal.cells);
    } on Object {
      return const {};
    }
  }

  static Future<Map<DateTime, CellColor>> _colorsOfPng(
    Uint8List png,
    MonthCalendarPage cal,
  ) async {
    try {
      return await cellColorsFromPng(png, 1, cal.cells);
    } on Object {
      return const {};
    }
  }

  /// Foto yang sudah disiapkan ([png]) dibaca dengan OCR lokal.
  static Future<ImportSession> openImage({
    required String fileName,
    required Uint8List original,
    required Uint8List png,
    required Clock clock,
    required AgendaRepository repository,
    required ImportTools tools,
  }) async {
    final ocr = tools.ocr;
    if (ocr == null) throw const ImportOpenException('OCR tidak tersedia.');
    final List<TextBox> words;
    try {
      words = await ocr.recognize(png);
    } on OcrException catch (e) {
      throw ImportOpenException(e.message);
    }
    if (words.isEmpty) {
      throw const ImportOpenException(
        'Tidak ada teks yang terbaca. Coba foto yang lebih terang, tegak, '
        'dan dipotong pada tabelnya saja.',
      );
    }
    final hash = await hashOf(original);
    final cal = readMonthCalendar(words, name: 'Foto');
    final session = ImportSession._(
      fileName: fileName,
      format: ImportFormat.image,
      fileHash: hash,
      clock: clock,
      repository: repository,
      deviceZone: '',
      bytes: original,
      parsed: _Parsed(sheets: [layoutToSheet(words, name: 'Foto')]),
      tools: tools,
      ocrSheets: {0},
      imagePng: png,
      calendars: {0: ?cal},
      colors: cal == null ? const {} : await _colorsOfPng(png, cal),
    );
    session.duplicateOf = await repository.batchByHash(hash);
    return session;
  }

  /// Jumlah halaman PDF asli (bisa lebih dari yang dibaca).
  int pdfTotalPages = 0;

  /// Membaca halaman scan yang dipilih dengan OCR lokal.
  Future<void> ocrCurrentSheet() async {
    final pdf = _pdf;
    final ocr = tools.ocr;
    final page = _sheetPages[sheetIndex];
    if (pdf == null || ocr == null || page == null || ocrRunning) return;
    ocrRunning = true;
    notifyListeners();
    try {
      final png = await pdf.renderPng(page, width: 2000);
      final words = await ocr.recognize(png);
      final sheets = [..._parsed.sheets];
      sheets[sheetIndex] = layoutToSheet(words, name: 'Hal $page');
      _parsed = _Parsed(sheets: sheets);
      ocrSheets.add(sheetIndex);
      final cal = readMonthCalendar(words, name: 'Hal $page');
      if (cal != null) {
        _calendars[sheetIndex] = cal;
        _colors.addAll(await _colorsOfPng(png, cal));
      }
      _guess();
    } finally {
      ocrRunning = false;
      notifyListeners();
    }
  }

  /// Gambar sumber sheet aktif untuk ditampilkan berdampingan.
  Future<Uint8List?> sourcePng() async {
    if (_imagePng != null) return _imagePng;
    final page = _sheetPages[sheetIndex];
    if (_pdf == null || page == null) return null;
    return _pdf.renderPng(page);
  }

  /// Sesi dari tabel yang sudah ada di memori (file contoh di aplikasi).
  static ImportSession fromSheets({
    required String fileName,
    required List<SourceSheet> sheets,
    required Clock clock,
    required AgendaRepository repository,
    String hash = '',
  }) => ImportSession._(
    fileName: fileName,
    format: ImportFormat.xlsx,
    fileHash: hash,
    clock: clock,
    repository: repository,
    deviceZone: '',
    parsed: _Parsed(sheets: sheets),
  );

  // ----------------------------------------------------------------- state

  /// Kelompok aktif dari file yang identik (PRD §14).
  ImportBatch? duplicateOf;

  /// Kelompok yang diperbarui; null = kelompok baru.
  ImportBatch? updateTarget;
  BatchUpdateMode updateMode = BatchUpdateMode.replaceUnfinished;

  late String batchName;

  List<SourceSheet> get sheets => _parsed.sheets;
  int sheetIndex = 0;
  SourceSheet? get sheet => sheets.isEmpty ? null : sheets[sheetIndex];

  TableMode mode = TableMode.table;
  TableMapping tableMapping = const TableMapping();
  RosterMapping rosterMapping = const RosterMapping();

  TextEncodingChoice encoding = TextEncodingChoice.auto;
  CsvDelimiter delimiter = CsvDelimiter.auto;

  List<IcsEvent> get icsEvents => _parsed.events;
  late DateTime icsRangeStart;
  Category icsCategory = Category.pribadi;
  ReminderOption icsReminder = ReminderOption.atStart;

  CandidateBuild build = const CandidateBuild(candidates: []);
  List<ImportCandidate> candidates = const [];

  /// Kegiatan kelompok lama yang tidak ada di file baru.
  List<ImportRecord> missing = const [];

  /// Kunci sumber yang dicentang untuk disimpan.
  final Set<String> selected = {};

  /// Kunci sumber hilang yang dicentang untuk dibatalkan.
  final Set<String> removeMissing = {};

  /// Perbaikan pengguna per kunci sumber.
  final Map<String, EventSpec> edits = {};

  bool refreshing = false;

  String _defaultBatchName() {
    final dot = fileName.lastIndexOf('.');
    return dot > 0 ? fileName.substring(0, dot) : fileName;
  }

  void _guess() {
    final s = sheet;
    if (s == null) return;
    if (calendarPages.isNotEmpty) {
      mode = TableMode.calendar;
      tableMapping = guessTableMapping(s);
      return;
    }
    final roster = guessRosterMapping(s);
    if (roster != null) {
      mode = TableMode.roster;
      rosterMapping = roster.copyWith(codes: rosterMapping.codes);
    } else {
      mode = TableMode.table;
    }
    tableMapping = guessTableMapping(s);
  }

  // -------------------------------------------------------------- pengubah

  Future<void> setCsvOptions({
    TextEncodingChoice? encoding,
    CsvDelimiter? delimiter,
  }) async {
    final bytes = _bytes;
    if (bytes == null || format != ImportFormat.csv) return;
    this.encoding = encoding ?? this.encoding;
    this.delimiter = delimiter ?? this.delimiter;
    final e = this.encoding;
    final d = this.delimiter;
    _parsed = await Isolate.run(() => _parse(format, bytes, fileName, e, d));
    this.encoding = _parsed.csv!.encoding;
    this.delimiter = _parsed.csv!.delimiter;
    tableMapping = guessTableMapping(sheet!);
    notifyListeners();
  }

  void selectSheet(int index) {
    sheetIndex = index;
    _guess();
    notifyListeners();
  }

  void setMode(TableMode m) {
    mode = m;
    notifyListeners();
  }

  void setTableMapping(TableMapping m) {
    tableMapping = m;
    notifyListeners();
  }

  void setRosterMapping(RosterMapping m) {
    rosterMapping = m;
    notifyListeners();
  }

  void setCalendarMapping(CalendarMapping m) {
    calendarMapping = m;
    notifyListeners();
  }

  void setIcsOptions({
    DateTime? rangeStart,
    Category? category,
    ReminderOption? reminder,
  }) {
    icsRangeStart = rangeStart ?? icsRangeStart;
    icsCategory = category ?? icsCategory;
    icsReminder = reminder ?? icsReminder;
    notifyListeners();
  }

  // -------------------------------------------------------- penyusunan

  String get zoneLabel => clock.zoneLabel;

  CandidateBuild _buildRaw() {
    switch (format) {
      case ImportFormat.ics:
        return buildIcsCandidates(
          icsEvents,
          rangeStart: icsRangeStart,
          rangeEnd: DateTime(
            icsRangeStart.year + 1,
            icsRangeStart.month,
            icsRangeStart.day,
          ),
          sourceName: fileName,
          toLocal: _toLocal,
          category: icsCategory,
          reminder: icsReminder,
          zoneLabel: zoneLabel,
        );
      case _:
        final s = sheet;
        if (s == null) return const CandidateBuild(candidates: []);
        return switch (mode) {
          TableMode.calendar => buildCalendarCandidates(
            calendarPages,
            calendarMapping,
            colors: _colors,
            zoneLabel: zoneLabel,
          ),
          TableMode.roster => buildRosterSheetCandidates(
            s,
            rosterMapping,
            zoneLabel: zoneLabel,
          ),
          TableMode.table => buildTableCandidates(
            s,
            tableMapping,
            zoneLabel: zoneLabel,
          ),
        };
    }
  }

  /// Hal yang masih wajib diputuskan sebelum pratinjau (kosong = siap).
  List<String> get pendingDecisions {
    final b = _buildRaw();
    return [
      if (format != ImportFormat.ics &&
          mode == TableMode.table &&
          !tableMapping.isComplete)
        'Pilih kolom judul dan kolom tanggal.',
      if (format != ImportFormat.ics &&
          mode == TableMode.roster &&
          (rosterMapping.targetName ?? '').isEmpty)
        'Pilih nama target (nama orang lain tidak diimpor).',
      if (b.needsDateOrder) 'Pilih urutan tanggal (hari/bulan).',
      if (b.needsYear) 'Pilih tahun (dan bulan) untuk tanggal tanpa tahun.',
      if (format != ImportFormat.ics &&
          mode == TableMode.roster &&
          (rosterMapping.targetName ?? '').isNotEmpty &&
          b.candidates.isEmpty)
        'Nama target tidak punya kode di baris tanggal ini.',
      if (format != ImportFormat.ics &&
          mode == TableMode.table &&
          tableMapping.isComplete &&
          b.candidates.isEmpty)
        'Tidak ada baris data di bawah baris judul kolom.',
      if (mode == TableMode.calendar && calendarPages.isEmpty)
        'Bagian ini bukan kalender bulanan. Pilih halaman lain atau mode '
            'Tabel.',
      if (mode == TableMode.calendar &&
          calendarPages.isNotEmpty &&
          b.candidates.isEmpty)
        'Tidak ada kegiatan sejak tanggal mulai. Ubah "Impor mulai".',
    ];
  }

  /// Kode roster nama target dan pemetaannya.
  Set<String> get rosterCodesFound =>
      sheet == null ? const {} : rosterCodes(sheet!, rosterMapping);

  /// Menyusun ulang kandidat lalu menandai duplikat/perubahan (async).
  Future<void> refreshCandidates() async {
    refreshing = true;
    notifyListeners();
    build = _buildRaw();
    final fromOcr = ocrSheets.contains(sheetIndex);
    final raw = [
      for (final c0 in build.candidates)
        if (fromOcr ? _ocrMark(c0) : c0 case final c)
          if (edits[c.sourceKey] case final spec?)
            c.copyWith(
              spec: spec,
              status: CandidateStatus.baru,
              clearProblem: true,
              needsReview: false,
            )
          else
            c,
    ];
    final starts = raw.map((c) => c.spec.start).toList()..sort();
    var existing = <Occurrence>[];
    if (starts.isNotEmpty) {
      existing = await repository.occurrencesBetween(
        DateTime(starts.first.year, starts.first.month, starts.first.day),
        DateTime(starts.last.year, starts.last.month, starts.last.day + 2),
      );
    }
    final previous = updateTarget == null
        ? const <ImportRecord>[]
        : await repository.importRecords(updateTarget!.id);
    final result = classifyCandidates(
      raw,
      existing: existing,
      previous: previous,
    );
    candidates = result.candidates;
    missing = result.missing;
    selected
      ..clear()
      ..addAll([
        for (final c in candidates)
          if (c.includedByDefault) c.sourceKey,
      ]);
    removeMissing
      ..clear()
      ..addAll([
        for (final r in missing)
          if (!r.editedLocally) r.sourceKey,
      ]);
    refreshing = false;
    notifyListeners();
  }

  static ImportCandidate _ocrMark(ImportCandidate c) => c.copyWith(
    needsReview: true,
    note: [
      'Hasil OCR: cocokkan dengan gambar sumber sebelum dicentang.',
      ?c.note,
    ].join(' '),
  );

  void toggle(String sourceKey, bool value) {
    final c = candidates.firstWhere((c) => c.sourceKey == sourceKey);
    if (c.blocked) return;
    if (value) {
      selected.add(sourceKey);
    } else {
      selected.remove(sourceKey);
    }
    notifyListeners();
  }

  void toggleMissing(String sourceKey, bool value) {
    if (value) {
      removeMissing.add(sourceKey);
    } else {
      removeMissing.remove(sourceKey);
    }
    notifyListeners();
  }

  /// Perbaikan satu baris oleh pengguna (judul, tanggal, jam, dll.).
  Future<void> applyEdit(String sourceKey, EventSpec spec) async {
    edits[sourceKey] = spec;
    await refreshCandidates();
    selected.add(sourceKey);
    notifyListeners();
  }

  /// Pengingat yang sama untuk semua kandidat berjam (pengingat massal).
  Future<void> setReminderForAll(ReminderOption reminder) async {
    tableMapping = tableMapping.copyWith(reminder: reminder);
    rosterMapping = rosterMapping.copyWith(reminder: reminder);
    icsReminder = reminder;
    calendarMapping = calendarMapping.copyWith(reminder: reminder);
    for (final k in edits.keys.toList()) {
      final s = edits[k]!;
      if (!s.allDay) edits[k] = s.copyWith(reminder: reminder);
    }
    await refreshCandidates();
  }

  int countOf(CandidateStatus s) =>
      candidates.where((c) => c.status == s).length;

  List<ImportCandidate> get chosen => [
    for (final c in candidates)
      if (selected.contains(c.sourceKey) && !c.blocked) c,
  ];

  String get sourceDetail {
    if (format == ImportFormat.ics) {
      return 'Kalender · mulai ${localKey(icsRangeStart).substring(0, 10)}';
    }
    final s = sheet?.name ?? '';
    return switch (mode) {
      TableMode.roster => 'Sheet $s · nama ${rosterMapping.targetName ?? '-'}',
      TableMode.calendar =>
        'Kalender bulanan $s · mulai '
            '${localKey(calendarMapping.from).substring(0, 10)}',
      TableMode.table => 'Sheet $s',
    };
  }

  /// Menyimpan pilihan sebagai satu kelompok atomik (AC-13).
  Future<ImportBatch> commit() {
    final plan = ImportPlan(
      batchName: batchName.trim().isEmpty ? _defaultBatchName() : batchName,
      sourceName: fileName,
      format: format,
      // Jenis pengingat mengikuti bawaan kategori (Alarm/Notifikasi).
      candidates: [
        for (final c in chosen)
          c.copyWith(
            spec: c.spec.copyWith(alert: defaultAlertFor(c.spec.category)),
          ),
      ],
      fileHash: fileHash.isEmpty ? null : fileHash,
      sourceDetail: sourceDetail,
      updateBatchId: updateTarget?.id,
      updateMode: updateMode,
      removedSourceKeys: updateTarget == null
          ? const []
          : removeMissing.toList(),
    );
    return repository.commitImport(plan);
  }

  /// Ringkasan isi pemetaan untuk disimpan sebagai preset.
  Map<String, Object?> presetBody() =>
      mode == TableMode.roster ? rosterMapping.toJson() : tableMapping.toJson();

  String get presetKind => mode == TableMode.roster ? 'roster' : 'table';

  /// Preset roster membawa arti kode, pengingat, dan urutan tanggal;
  /// struktur (baris/kolom) tetap dari sheet ini karena tiap file berbeda.
  /// Preset tabel membawa pemetaan kolom.
  void applyPreset(Map<String, Object?> body) {
    if (mode == TableMode.roster) {
      final p = RosterMapping.fromJson(body);
      rosterMapping = rosterMapping.copyWith(
        codes: {...rosterMapping.codes, ...p.codes},
        reminder: p.reminder,
        dateOrder: () => p.dateOrder ?? rosterMapping.dateOrder,
      );
    } else {
      final cols = sheet?.columnCount ?? 0;
      final p = TableMapping.fromJson(body);
      int? fit(int? c) => c != null && c < cols ? c : null;
      tableMapping = p.copyWith(
        titleColumn: () => fit(p.titleColumn),
        dateColumn: () => fit(p.dateColumn),
        startColumn: () => fit(p.startColumn),
        endColumn: () => fit(p.endColumn),
        categoryColumn: () => fit(p.categoryColumn),
        noteColumn: () => fit(p.noteColumn),
      );
    }
    notifyListeners();
  }
}
