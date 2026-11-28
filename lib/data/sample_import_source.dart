import '../domain/clock.dart';
import '../domain/import_models.dart';
import '../domain/roster.dart';

/// File roster CONTOH untuk mensimulasikan alur impor Tahap A.
/// Tidak ada file yang benar-benar dibaca; parser nyata dibangun di Tahap C.
class SampleRosterFile {
  SampleRosterFile(this._clock);

  final Clock _clock;

  static const String fileName = 'jadwal_shift_contoh.xlsx';
  static const ImportFormat format = ImportFormat.xlsx;
  static const List<String> names = ['Andi', 'Budi', 'Citra'];

  /// Pemetaan kode awal. Pengguna yang menentukan arti dan jam (PRD §13).
  static const Map<String, ShiftMapping> defaultMappings = {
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
    'OS': ShiftMapping(
      code: 'OS',
      meaning: 'Office shift',
      startHour: 8,
      endHour: 17,
    ),
    'OFF': ShiftMapping(code: 'OFF', meaning: 'Libur', allDay: true),
    'CUTI': ShiftMapping(code: 'CUTI', meaning: 'Cuti', allDay: true),
  };

  static const _patterns = {
    'Andi': [
      'S',
      'S',
      'M',
      'M',
      'OFF',
      'OS',
      'OS',
      'X',
      'S',
      'S',
      'M',
      'OFF',
      'CUTI',
      'OS',
    ],
    'Budi': [
      'M',
      'M',
      'OFF',
      'S',
      'S',
      'S',
      'OFF',
      'OS',
      'OS',
      'M',
      'M',
      'OFF',
      'S',
      'S',
    ],
    'Citra': [
      'OS',
      'OS',
      'OS',
      'OFF',
      'OFF',
      'S',
      'S',
      'M',
      'M',
      'OFF',
      'OS',
      'OS',
      'OS',
      'OFF',
    ],
  };

  /// Sheet di file contoh. Sheet kedua sengaja kosong.
  List<String> get sheets => ['Roster 14 hari', 'Catatan'];

  DateTime get firstDate {
    final now = _clock.now();
    return DateTime(now.year, now.month, now.day + 1);
  }

  /// Sel roster mendatar untuk nama tertentu (tanggal di header kolom).
  List<RosterCell> cellsFor(String name, String sheet) {
    if (sheet != sheets.first) return const [];
    final codes = _patterns[name] ?? const [];
    final row = names.indexOf(name) + 3;
    final start = firstDate;
    return [
      for (var i = 0; i < codes.length; i++)
        RosterCell(
          date: DateTime(start.year, start.month, start.day + i),
          code: codes[i],
          location: '${sheets.first}!${String.fromCharCode(67 + i)}$row',
        ),
    ];
  }

  DateTime get lastDate =>
      dateOnly(DateTime(firstDate.year, firstDate.month, firstDate.day + 13));
}
