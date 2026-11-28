import 'models.dart';

/// Format impor rilis 1.0 (PRD §13). Parser nyata dibangun di Tahap C.
enum ImportFormat {
  xlsx('XLSX', 'Tabel Excel: pilih sheet, header, baris nama'),
  csv('CSV', 'Tinjau delimiter, encoding, format tanggal'),
  ics('ICS', 'Kalender: UID, zona, pengulangan, pengecualian'),
  pdfText('PDF teks', 'Pilih halaman; tabel bisa perlu pemetaan manual'),
  pdfScan('PDF scan', 'OCR lokal; sumber tampil di samping hasil'),
  image('JPG/JPEG/PNG', 'OCR lokal; hasil bukan jadwal final');

  const ImportFormat(this.label, this.hint);
  final String label;
  final String hint;
}

/// Batas awal yang diusulkan PRD §13 (belum divalidasi di A26).
class ImportLimits {
  static const int maxFileMb = 20;
  static const int maxPdfPages = 50;
  static const int maxCandidates = 2000;
}

enum CandidateStatus {
  baru('Baru'),
  mungkinDuplikat('Mungkin duplikat'),
  bermasalah('Bermasalah');

  const CandidateStatus(this.label);
  final String label;
}

class ImportCandidate {
  const ImportCandidate({
    required this.sourceLocation,
    required this.code,
    required this.spec,
    this.status = CandidateStatus.baru,
    this.problem,
  });

  /// Lokasi sumber, misalnya "Desember 2026!D4".
  final String sourceLocation;

  /// Kode roster asli, misalnya "S" atau "OFF".
  final String code;
  final EventSpec spec;
  final CandidateStatus status;
  final String? problem;

  /// Default: hanya kandidat baru yang ikut. Duplikat/bermasalah wajib
  /// diputuskan pengguna (PRD §14).
  bool get includedByDefault => status == CandidateStatus.baru;
}

/// Arti kode shift yang dipetakan pengguna (PRD §13).
class ShiftMapping {
  const ShiftMapping({
    required this.code,
    required this.meaning,
    this.startHour,
    this.startMinute = 0,
    this.endHour,
    this.endMinute = 0,
    this.allDay = false,
  });

  final String code;
  final String meaning;
  final int? startHour;
  final int startMinute;
  final int? endHour;
  final int endMinute;
  final bool allDay;

  /// Shift malam berakhir esok hari.
  bool get overnight =>
      !allDay &&
      startHour != null &&
      endHour != null &&
      (endHour! * 60 + endMinute) <= (startHour! * 60 + startMinute);
}

class ImportPlan {
  const ImportPlan({
    required this.batchName,
    required this.sourceName,
    required this.format,
    required this.candidates,
  });

  final String batchName;
  final String sourceName;
  final ImportFormat format;

  /// Hanya kandidat yang dipilih pengguna untuk disimpan.
  final List<ImportCandidate> candidates;
}

enum BatchStatus {
  aktif('Aktif'),
  dibatalkan('Dibatalkan');

  const BatchStatus(this.label);
  final String label;
}

class ImportBatch {
  const ImportBatch({
    required this.id,
    required this.name,
    required this.sourceName,
    required this.format,
    required this.importedAt,
    required this.rangeStart,
    required this.rangeEnd,
    required this.count,
    this.status = BatchStatus.aktif,
  });

  final String id;
  final String name;
  final String sourceName;
  final ImportFormat format;
  final DateTime importedAt;
  final DateTime rangeStart;
  final DateTime rangeEnd;
  final int count;
  final BatchStatus status;

  ImportBatch copyWith({BatchStatus? status}) => ImportBatch(
    id: id,
    name: name,
    sourceName: sourceName,
    format: format,
    importedAt: importedAt,
    rangeStart: rangeStart,
    rangeEnd: rangeEnd,
    count: count,
    status: status ?? this.status,
  );
}
