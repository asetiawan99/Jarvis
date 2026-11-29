import '../import_models.dart';
import '../models.dart';
import 'date_text.dart';
import 'sheet.dart';

/// Hasil penyusunan kandidat dari tabel, beserta keputusan yang masih
/// wajib diambil pengguna sebelum boleh disimpan (PRD §13).
class CandidateBuild {
  const CandidateBuild({
    required this.candidates,
    this.needsDateOrder = false,
    this.needsYear = false,
    this.unknownCodes = const {},
    this.skippedRows = 0,
    this.truncated = false,
  });

  final List<ImportCandidate> candidates;

  /// Ada tanggal seperti 01/02 yang urutannya belum dipilih.
  final bool needsDateOrder;

  /// Ada tanggal tanpa tahun dan tahun belum dipilih.
  final bool needsYear;

  /// Kode roster yang belum dipetakan.
  final Set<String> unknownCodes;

  /// Baris kosong/tidak relevan yang dilewati.
  final int skippedRows;

  /// Kandidat dipotong karena melewati batas 2.000.
  final bool truncated;
}

/// Pemetaan tabel "satu kegiatan per baris" (PRD §13).
class TableMapping {
  const TableMapping({
    this.headerRow = 0,
    this.titleColumn,
    this.dateColumn,
    this.startColumn,
    this.endColumn,
    this.categoryColumn,
    this.noteColumn,
    this.dateOrder,
    this.assumedYear,
    this.defaultCategory = Category.pribadi,
    this.reminder = ReminderOption.atStart,
  });

  /// Baris judul kolom; data dimulai di baris berikutnya.
  final int headerRow;
  final int? titleColumn;
  final int? dateColumn;

  /// Jam mulai, atau rentang "07.00-15.00".
  final int? startColumn;
  final int? endColumn;
  final int? categoryColumn;
  final int? noteColumn;

  /// Null = belum dipilih pengguna.
  final DateOrder? dateOrder;
  final int? assumedYear;
  final Category defaultCategory;
  final ReminderOption reminder;

  bool get isComplete => titleColumn != null && dateColumn != null;

  TableMapping copyWith({
    int? headerRow,
    int? Function()? titleColumn,
    int? Function()? dateColumn,
    int? Function()? startColumn,
    int? Function()? endColumn,
    int? Function()? categoryColumn,
    int? Function()? noteColumn,
    DateOrder? Function()? dateOrder,
    int? Function()? assumedYear,
    Category? defaultCategory,
    ReminderOption? reminder,
  }) => TableMapping(
    headerRow: headerRow ?? this.headerRow,
    titleColumn: titleColumn != null ? titleColumn() : this.titleColumn,
    dateColumn: dateColumn != null ? dateColumn() : this.dateColumn,
    startColumn: startColumn != null ? startColumn() : this.startColumn,
    endColumn: endColumn != null ? endColumn() : this.endColumn,
    categoryColumn: categoryColumn != null
        ? categoryColumn()
        : this.categoryColumn,
    noteColumn: noteColumn != null ? noteColumn() : this.noteColumn,
    dateOrder: dateOrder != null ? dateOrder() : this.dateOrder,
    assumedYear: assumedYear != null ? assumedYear() : this.assumedYear,
    defaultCategory: defaultCategory ?? this.defaultCategory,
    reminder: reminder ?? this.reminder,
  );

  Map<String, Object?> toJson() => {
    'headerRow': headerRow,
    'title': titleColumn,
    'date': dateColumn,
    'start': startColumn,
    'end': endColumn,
    'category': categoryColumn,
    'note': noteColumn,
    'dateOrder': dateOrder?.name,
    'defaultCategory': defaultCategory.name,
    'reminder': reminder.name,
  };

  factory TableMapping.fromJson(Map<String, Object?> j) => TableMapping(
    headerRow: (j['headerRow'] as int?) ?? 0,
    titleColumn: j['title'] as int?,
    dateColumn: j['date'] as int?,
    startColumn: j['start'] as int?,
    endColumn: j['end'] as int?,
    categoryColumn: j['category'] as int?,
    noteColumn: j['note'] as int?,
    dateOrder: j['dateOrder'] == null
        ? null
        : DateOrder.values.byName(j['dateOrder']! as String),
    defaultCategory: Category.values.byName(
      (j['defaultCategory'] as String?) ?? Category.pribadi.name,
    ),
    reminder: ReminderOption.values.byName(
      (j['reminder'] as String?) ?? ReminderOption.atStart.name,
    ),
  );
}

const _titleWords = [
  'judul',
  'kegiatan',
  'acara',
  'agenda',
  'mata kuliah',
  'matkul',
  'title',
  'subject',
  'summary',
  'event',
  'nama kegiatan',
];
const _dateWords = ['tanggal', 'tgl', 'date', 'hari/tanggal'];
const _startWords = ['mulai', 'jam mulai', 'start', 'waktu', 'jam', 'time'];
const _endWords = ['selesai', 'akhir', 'jam selesai', 'end', 'sampai'];
const _categoryWords = ['kategori', 'category', 'jenis'];
const _noteWords = [
  'catatan',
  'keterangan',
  'note',
  'notes',
  'description',
  'lokasi',
  'ruang',
  'tempat',
  'location',
];

int? _findColumn(List<CellValue> header, List<String> words, Set<int> used) {
  for (final exact in [true, false]) {
    for (var c = 0; c < header.length; c++) {
      if (used.contains(c)) continue;
      final h = header[c].display.trim().toLowerCase();
      if (h.isEmpty) continue;
      for (final w in words) {
        if (exact ? h == w : h.contains(w)) return c;
      }
    }
  }
  return null;
}

/// Menebak baris header dan kolom dari nama kolom yang umum.
TableMapping guessTableMapping(SourceSheet sheet) {
  var headerRow = 0;
  for (var r = 0; r < sheet.rowCount && r < 15; r++) {
    final texts = sheet.rows[r].whereType<TextCell>().where((c) => !c.isEmpty);
    if (texts.length >= 2) {
      headerRow = r;
      break;
    }
  }
  final header = headerRow < sheet.rowCount
      ? sheet.rows[headerRow]
      : const <CellValue>[];
  final used = <int>{};
  int? take(List<String> words) {
    final c = _findColumn(header, words, used);
    if (c != null) used.add(c);
    return c;
  }

  final date = take(_dateWords);
  final title = take(_titleWords);
  final end = take(_endWords);
  final start = take(_startWords);
  return TableMapping(
    headerRow: headerRow,
    titleColumn: title,
    dateColumn: date,
    startColumn: start,
    endColumn: end,
    categoryColumn: take(_categoryWords),
    noteColumn: take(_noteWords),
  );
}

Category? _categoryOf(String text) {
  final t = text.toLowerCase();
  if (t.contains('kuliah') || t.contains('kampus') || t.contains('kelas')) {
    return Category.kuliah;
  }
  if (t.contains('kerja') || t.contains('kantor') || t.contains('shift')) {
    return Category.pekerjaan;
  }
  if (t.contains('pribadi') || t.contains('personal')) return Category.pribadi;
  return null;
}

/// Menyusun kandidat dari tabel satu-kegiatan-per-baris.
CandidateBuild buildTableCandidates(
  SourceSheet sheet,
  TableMapping m, {
  required String zoneLabel,
  int maxCandidates = ImportLimits.maxCandidates,
}) {
  final candidates = <ImportCandidate>[];
  var needsOrder = false;
  var needsYear = false;
  var skipped = 0;
  var truncated = false;
  if (!m.isComplete) {
    return const CandidateBuild(candidates: []);
  }
  for (var r = m.headerRow + 1; r < sheet.rowCount; r++) {
    final row = sheet.rows[r];
    if (row.every((c) => c.isEmpty)) {
      skipped++;
      continue;
    }
    if (candidates.length >= maxCandidates) {
      truncated = true;
      break;
    }
    final location = sheet.locationOf(r, m.titleColumn!);
    final key = '${sheet.name}|baris ${r + 1}';
    final title = sheet.cell(r, m.titleColumn!).display.trim();
    final dateCell = sheet.cell(r, m.dateColumn!);
    final parsed = dateOfCell(
      dateCell,
      order: m.dateOrder ?? DateOrder.dmy,
      serialDates: true,
    );
    final problems = <String>[];
    if (title.isEmpty) problems.add('Judul kosong.');
    if (parsed == null || !parsed.isValid) {
      problems.add(
        dateCell.isEmpty
            ? 'Tanggal kosong.'
            : 'Tanggal "${dateCell.display}" tidak dikenali.',
      );
    } else {
      if (parsed.ambiguousOrder && m.dateOrder == null) {
        needsOrder = true;
        problems.add(
          'Tanggal "${dateCell.display}" ambigu (hari/bulan). '
          'Pilih urutan tanggal.',
        );
      }
      if (parsed.missingYear && m.assumedYear == null) {
        needsYear = true;
        problems.add('Tanggal "${dateCell.display}" tanpa tahun. Pilih tahun.');
      }
    }
    final date = parsed?.resolve(assumedYear: m.assumedYear);
    if (parsed != null && parsed.isValid && date == null && problems.isEmpty) {
      problems.add('Tanggal "${dateCell.display}" tidak ada di kalender.');
    }

    // Jam: dari kolom mulai (boleh rentang), kolom akhir, atau sel tanggal.
    (int, int)? start;
    (int, int)? end;
    if (m.startColumn != null) {
      final sc = sheet.cell(r, m.startColumn!);
      if (sc is TextCell) {
        final range = parseTimeRange(sc.text);
        start = range?.$1;
        end = range?.$2;
        if (range == null && !sc.isEmpty) {
          problems.add('Jam "${sc.text}" tidak dikenali.');
        }
      } else {
        start = timeOfCell(sc);
      }
    }
    if (m.endColumn != null) {
      final ec = sheet.cell(r, m.endColumn!);
      final t = timeOfCell(ec);
      if (t == null && !ec.isEmpty) {
        problems.add('Jam akhir "${ec.display}" tidak dikenali.');
      }
      end = t ?? end;
    }
    if (start == null && parsed?.hour != null) {
      start = (parsed!.hour!, parsed.minute ?? 0);
    }

    final categoryText = m.categoryColumn == null
        ? ''
        : sheet.cell(r, m.categoryColumn!).display;
    final note = m.noteColumn == null
        ? ''
        : sheet.cell(r, m.noteColumn!).display.trim();
    final d = date ?? DateTime(m.assumedYear ?? 2000);
    final allDay = start == null;
    final startDt = allDay
        ? DateTime(d.year, d.month, d.day)
        : DateTime(d.year, d.month, d.day, start.$1, start.$2);
    DateTime? endDt;
    if (!allDay && end != null) {
      endDt = DateTime(d.year, d.month, d.day, end.$1, end.$2);
      // Jam akhir ≤ jam mulai: berakhir esok hari (shift malam).
      if (!endDt.isAfter(startDt)) {
        endDt = DateTime(d.year, d.month, d.day + 1, end.$1, end.$2);
      }
    }
    final spec = EventSpec(
      title: title.isEmpty ? '(tanpa judul)' : title,
      category: _categoryOf(categoryText) ?? m.defaultCategory,
      note: note,
      start: startDt,
      end: endDt,
      allDay: allDay,
      reminder: allDay ? ReminderOption.none : m.reminder,
      zoneLabel: zoneLabel,
    );
    candidates.add(
      ImportCandidate(
        sourceLocation: location,
        sourceKey: key,
        code: '',
        spec: spec,
        status: problems.isEmpty
            ? CandidateStatus.baru
            : CandidateStatus.bermasalah,
        problem: problems.isEmpty ? null : problems.join(' '),
        note: allDay ? 'Tanpa jam: disimpan sebagai kegiatan seharian.' : null,
      ),
    );
  }
  return CandidateBuild(
    candidates: candidates,
    needsDateOrder: needsOrder,
    needsYear: needsYear,
    skippedRows: skipped,
    truncated: truncated,
  );
}
