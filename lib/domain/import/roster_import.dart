import '../import_models.dart';
import '../models.dart';
import 'date_text.dart';
import 'sheet.dart';
import 'table_import.dart';

/// Pemetaan roster mendatar: tanggal di header kolom, satu orang per baris
/// (PRD §13). Nama target wajib dipilih; nama orang lain tidak diimpor.
class RosterMapping {
  const RosterMapping({
    this.dateRow = 0,
    this.nameColumn = 0,
    this.firstDateColumn = 1,
    this.targetName,
    this.codes = const {},
    this.dateOrder,
    this.assumedYear,
    this.assumedMonth,
    this.reminder = ReminderOption.before1h,
  });

  /// Baris berisi tanggal (atau nomor hari 1–31).
  final int dateRow;
  final int nameColumn;
  final int firstDateColumn;
  final String? targetName;

  /// Arti setiap kode, ditentukan pengguna. Kunci huruf besar.
  final Map<String, ShiftMapping> codes;
  final DateOrder? dateOrder;
  final int? assumedYear;

  /// Untuk header berupa nomor hari saja (1, 2, 3, …).
  final int? assumedMonth;
  final ReminderOption reminder;

  RosterMapping copyWith({
    int? dateRow,
    int? nameColumn,
    int? firstDateColumn,
    String? Function()? targetName,
    Map<String, ShiftMapping>? codes,
    DateOrder? Function()? dateOrder,
    int? Function()? assumedYear,
    int? Function()? assumedMonth,
    ReminderOption? reminder,
  }) => RosterMapping(
    dateRow: dateRow ?? this.dateRow,
    nameColumn: nameColumn ?? this.nameColumn,
    firstDateColumn: firstDateColumn ?? this.firstDateColumn,
    targetName: targetName != null ? targetName() : this.targetName,
    codes: codes ?? this.codes,
    dateOrder: dateOrder != null ? dateOrder() : this.dateOrder,
    assumedYear: assumedYear != null ? assumedYear() : this.assumedYear,
    assumedMonth: assumedMonth != null ? assumedMonth() : this.assumedMonth,
    reminder: reminder ?? this.reminder,
  );

  Map<String, Object?> toJson() => {
    'dateRow': dateRow,
    'nameColumn': nameColumn,
    'firstDateColumn': firstDateColumn,
    'targetName': targetName,
    'dateOrder': dateOrder?.name,
    'reminder': reminder.name,
    'codes': {
      for (final e in codes.entries)
        e.key: {
          'meaning': e.value.meaning,
          'startHour': e.value.startHour,
          'startMinute': e.value.startMinute,
          'endHour': e.value.endHour,
          'endMinute': e.value.endMinute,
          'allDay': e.value.allDay,
        },
    },
  };

  factory RosterMapping.fromJson(Map<String, Object?> j) {
    final codes = <String, ShiftMapping>{};
    final raw = (j['codes'] as Map?)?.cast<String, Object?>() ?? const {};
    for (final e in raw.entries) {
      final v = (e.value! as Map).cast<String, Object?>();
      codes[e.key] = ShiftMapping(
        code: e.key,
        meaning: (v['meaning'] as String?) ?? e.key,
        startHour: v['startHour'] as int?,
        startMinute: (v['startMinute'] as int?) ?? 0,
        endHour: v['endHour'] as int?,
        endMinute: (v['endMinute'] as int?) ?? 0,
        allDay: v['allDay'] == true,
      );
    }
    return RosterMapping(
      dateRow: (j['dateRow'] as int?) ?? 0,
      nameColumn: (j['nameColumn'] as int?) ?? 0,
      firstDateColumn: (j['firstDateColumn'] as int?) ?? 1,
      targetName: j['targetName'] as String?,
      dateOrder: j['dateOrder'] == null
          ? null
          : DateOrder.values.byName(j['dateOrder']! as String),
      reminder: ReminderOption.values.byName(
        (j['reminder'] as String?) ?? ReminderOption.before1h.name,
      ),
      codes: codes,
    );
  }
}

/// Kode yang dikenali sebagai "tidak ada kegiatan" bila belum dipetakan
/// tidak dianggap masalah: sel kosong dan tanda strip.
bool _isBlankCode(String code) =>
    code.isEmpty || code == '-' || code == '–' || code == '.';

bool _isDayNumber(CellValue c) {
  final v = switch (c) {
    NumberCell(:final value) => value,
    TextCell(:final text) => double.tryParse(text.trim()),
    _ => null,
  };
  return v != null && v == v.roundToDouble() && v >= 1 && v <= 31;
}

/// Mencari baris tanggal (≥ 5 sel tanggal/nomor hari berurutan) untuk
/// menebak pemetaan roster. Null bila sheet tidak tampak seperti roster.
RosterMapping? guessRosterMapping(SourceSheet sheet) {
  for (var r = 0; r < sheet.rowCount && r < 20; r++) {
    final row = sheet.rows[r];
    var first = -1;
    var count = 0;
    for (var c = 0; c < row.length; c++) {
      final cell = row[c];
      final isDate =
          cell is DateCell ||
          (cell is TextCell && parseDateText(cell.text) != null) ||
          _isDayNumber(cell);
      if (isDate) {
        if (first < 0) first = c;
        count++;
      }
    }
    if (count >= 5 && first >= 1) {
      // Kolom nama: kolom teks paling kiri di bawah baris tanggal.
      var nameCol = 0;
      for (var c = 0; c < first; c++) {
        final hasText = sheet.rows
            .skip(r + 1)
            .any(
              (row) => c < row.length && row[c] is TextCell && !row[c].isEmpty,
            );
        if (hasText) {
          nameCol = c;
          break;
        }
      }
      return RosterMapping(
        dateRow: r,
        nameColumn: nameCol,
        firstDateColumn: first,
      );
    }
  }
  return null;
}

/// Nama-nama di kolom nama di bawah baris tanggal.
List<String> rosterNames(SourceSheet sheet, RosterMapping m) => [
  for (var r = m.dateRow + 1; r < sheet.rowCount; r++)
    if (!sheet.cell(r, m.nameColumn).isEmpty)
      sheet.cell(r, m.nameColumn).display.trim(),
];

/// Kode berbeda yang dipakai baris nama target (untuk dipetakan).
Set<String> rosterCodes(SourceSheet sheet, RosterMapping m) {
  final row = _targetRow(sheet, m);
  if (row == null) return {};
  return {
    for (var c = m.firstDateColumn; c < sheet.rows[row].length; c++)
      if (!_isBlankCode(sheet.cell(row, c).display.trim()))
        sheet.cell(row, c).display.trim().toUpperCase(),
  };
}

int? _targetRow(SourceSheet sheet, RosterMapping m) {
  final target = m.targetName?.trim().toLowerCase();
  if (target == null || target.isEmpty) return null;
  for (var r = m.dateRow + 1; r < sheet.rowCount; r++) {
    if (sheet.cell(r, m.nameColumn).display.trim().toLowerCase() == target) {
      return r;
    }
  }
  return null;
}

/// Kandidat roster untuk satu nama memakai pemetaan kode pengguna.
CandidateBuild buildRosterSheetCandidates(
  SourceSheet sheet,
  RosterMapping m, {
  required String zoneLabel,
  int maxCandidates = ImportLimits.maxCandidates,
}) {
  final row = _targetRow(sheet, m);
  if (row == null) return const CandidateBuild(candidates: []);
  final candidates = <ImportCandidate>[];
  final unknown = <String>{};
  var needsOrder = false;
  var needsYear = false;
  var truncated = false;
  final lastCol = sheet.rows[m.dateRow].length;
  for (var c = m.firstDateColumn; c < lastCol; c++) {
    final raw = sheet.cell(row, c).display.trim();
    if (_isBlankCode(raw)) continue;
    if (candidates.length >= maxCandidates) {
      truncated = true;
      break;
    }
    final code = raw.toUpperCase();
    final header = sheet.cell(m.dateRow, c);
    final location = sheet.locationOf(row, c);
    final problems = <String>[];
    DateTime? date;
    if (_isDayNumber(header) && header is! DateCell) {
      final day = double.parse(header.display).toInt();
      if (m.assumedMonth == null || m.assumedYear == null) {
        needsYear = true;
        problems.add('Header hanya nomor hari. Pilih bulan dan tahun roster.');
      } else {
        final d = DateTime(m.assumedYear!, m.assumedMonth!, day);
        date = d.month == m.assumedMonth ? d : null;
        if (date == null) problems.add('Tanggal $day tidak ada di bulan itu.');
      }
    } else {
      final p = dateOfCell(header, order: m.dateOrder ?? DateOrder.dmy);
      if (p == null || !p.isValid) {
        problems.add('Header "${header.display}" bukan tanggal.');
      } else {
        if (p.ambiguousOrder && m.dateOrder == null) {
          needsOrder = true;
          problems.add('Tanggal "${header.display}" ambigu. Pilih urutan.');
        }
        if (p.missingYear && m.assumedYear == null) {
          needsYear = true;
          problems.add('Tanggal "${header.display}" tanpa tahun. Pilih tahun.');
        }
        date = p.resolve(assumedYear: m.assumedYear);
      }
    }
    final mapping = m.codes[code];
    if (mapping == null) {
      unknown.add(code);
      problems.add('Kode "$raw" belum dipetakan. Petakan atau kecualikan.');
    }
    final d = date ?? DateTime(m.assumedYear ?? 2000);
    final key =
        '${sheet.name}|${m.targetName!.trim().toLowerCase()}|'
        '${d.year}-${d.month}-${d.day}';
    EventSpec spec;
    if (mapping == null || mapping.allDay || mapping.startHour == null) {
      spec = EventSpec(
        title: mapping?.meaning ?? 'Kode "$raw"',
        category: Category.pekerjaan,
        start: DateTime(d.year, d.month, d.day),
        allDay: true,
        reminder: ReminderOption.none, // off/cuti tanpa pengingat
        zoneLabel: zoneLabel,
      );
    } else {
      final start = DateTime(
        d.year,
        d.month,
        d.day,
        mapping.startHour!,
        mapping.startMinute,
      );
      spec = EventSpec(
        title: mapping.meaning,
        category: Category.pekerjaan,
        start: start,
        end: mapping.endHour == null
            ? null
            : DateTime(
                d.year,
                d.month,
                d.day + (mapping.overnight ? 1 : 0), // shift malam: esok
                mapping.endHour!,
                mapping.endMinute,
              ),
        reminder: m.reminder,
        zoneLabel: zoneLabel,
      );
    }
    candidates.add(
      ImportCandidate(
        sourceLocation: location,
        sourceKey: key,
        code: raw,
        spec: spec,
        status: problems.isEmpty
            ? CandidateStatus.baru
            : CandidateStatus.bermasalah,
        problem: problems.isEmpty ? null : problems.join(' '),
      ),
    );
  }
  return CandidateBuild(
    candidates: candidates,
    needsDateOrder: needsOrder,
    needsYear: needsYear,
    unknownCodes: unknown,
    truncated: truncated,
  );
}
