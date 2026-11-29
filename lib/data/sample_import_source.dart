import '../domain/clock.dart';
import '../domain/import/sheet.dart';
import '../domain/import_models.dart';

/// File roster CONTOH di dalam aplikasi untuk mencoba alur impor tanpa
/// file sungguhan. Isinya disusun sebagai tabel dan melewati pembaca roster
/// yang sama dengan file XLSX (Tahap C).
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

  DateTime get lastDate =>
      dateOnly(DateTime(firstDate.year, firstDate.month, firstDate.day + 13));

  /// Isi file contoh sebagai tabel: baris 2 = tanggal, kolom A = nama.
  List<SourceSheet> toSheets() {
    final start = firstDate;
    final header = <CellValue>[
      const TextCell('Nama'),
      for (var i = 0; i < 14; i++)
        DateCell(DateTime(start.year, start.month, start.day + i)),
    ];
    return [
      SourceSheet(
        name: sheets.first,
        rows: [
          [const TextCell('JADWAL SHIFT (CONTOH)')],
          header,
          for (final name in names)
            [
              TextCell(name),
              for (final code in _patterns[name]!) TextCell(code),
            ],
        ],
      ),
      SourceSheet(
        name: sheets[1],
        rows: const [
          [TextCell('S = pagi 07-15, M = malam 23-07, OS = kantor 08-17')],
        ],
      ),
    ];
  }
}
