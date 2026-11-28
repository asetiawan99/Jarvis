import 'models.dart';

/// Format impor rilis 1.0 (PRD §13).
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

  /// Pembaruan kelompok: isi di sumber berbeda dari yang tersimpan.
  berubah('Berubah'),

  /// Pembaruan kelompok: sama persis dengan yang tersimpan.
  sama('Tidak berubah'),
  bermasalah('Bermasalah');

  const CandidateStatus(this.label);
  final String label;
}

class ImportCandidate {
  const ImportCandidate({
    required this.sourceLocation,
    required this.code,
    required this.spec,
    String? sourceKey,
    this.status = CandidateStatus.baru,
    this.problem,
    this.note,
    this.previous,
    this.editedLocally = false,
    this.needsReview = false,
  }) : sourceKey = sourceKey ?? sourceLocation;

  /// Lokasi sumber, misalnya "Desember 2026!D4".
  final String sourceLocation;

  /// Identitas stabil di sumber untuk deteksi duplikat/pembaruan
  /// (mis. UID ICS, atau "sheet|nama|tanggal" untuk roster) (PRD §14).
  final String sourceKey;

  /// Kode roster asli, misalnya "S" atau "OFF"; kosong untuk format lain.
  final String code;
  final EventSpec spec;
  final CandidateStatus status;
  final String? problem;

  /// Keterangan tambahan yang bukan masalah (mis. "diuraikan dari RRULE").
  final String? note;

  /// Isi lama (pembaruan kelompok) untuk menampilkan perbedaan.
  final EventSpec? previous;

  /// Kegiatan lama sudah diubah pengguna setelah diimpor; jangan ditimpa
  /// tanpa pilihan (PRD §14).
  final bool editedLocally;

  /// Hasil OCR: wajib dicocokkan dengan gambar sumber sebelum disimpan
  /// (PRD §13: OCR tidak menjamin struktur tabel benar).
  final bool needsReview;

  bool get blocked => status == CandidateStatus.bermasalah;

  /// Default: hanya yang baru, serta yang berubah dan belum diedit pengguna.
  /// Duplikat/bermasalah wajib diputuskan pengguna (PRD §14).
  bool get includedByDefault =>
      !needsReview &&
      (status == CandidateStatus.baru ||
          (status == CandidateStatus.berubah && !editedLocally));

  ImportCandidate copyWith({
    EventSpec? spec,
    CandidateStatus? status,
    String? problem,
    bool clearProblem = false,
    EventSpec? previous,
    bool? editedLocally,
    bool? needsReview,
    String? note,
  }) => ImportCandidate(
    sourceLocation: sourceLocation,
    sourceKey: sourceKey,
    code: code,
    spec: spec ?? this.spec,
    status: status ?? this.status,
    problem: clearProblem ? null : (problem ?? this.problem),
    note: note ?? this.note,
    previous: previous ?? this.previous,
    editedLocally: editedLocally ?? this.editedLocally,
    needsReview: needsReview ?? this.needsReview,
  );
}

/// Cara memperbarui kelompok impor yang sudah ada (PRD §14).
enum BatchUpdateMode {
  /// Hanya menambah kegiatan baru; yang lama tidak disentuh.
  addOnly('Tambah yang baru saja'),

  /// Ganti kegiatan belum selesai yang berubah/hilang di sumber.
  replaceUnfinished('Ganti yang belum selesai');

  const BatchUpdateMode(this.label);
  final String label;
}

/// Catatan sumber satu kegiatan hasil impor (PRD §14).
class ImportRecord {
  const ImportRecord({
    required this.batchId,
    required this.sourceKey,
    required this.location,
    required this.eventId,
    required this.spec,
    this.editedLocally = false,
    this.active = true,
  });

  final String batchId;
  final String sourceKey;
  final String location;
  final String eventId;

  /// Isi saat diimpor.
  final EventSpec spec;

  /// Diubah pengguna setelah diimpor.
  final bool editedLocally;

  /// Masih ada kemunculan aktif (belum dibatalkan semua).
  final bool active;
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
    this.fileHash,
    this.sourceDetail = '',
    this.updateBatchId,
    this.updateMode = BatchUpdateMode.addOnly,
    this.removedSourceKeys = const [],
  });

  final String batchName;
  final String sourceName;
  final ImportFormat format;

  /// Hanya kandidat yang dipilih pengguna untuk disimpan.
  final List<ImportCandidate> candidates;

  /// SHA-256 isi file; dipakai mengenali impor file identik.
  final String? fileHash;

  /// Bagian sumber, mis. "Sheet Roster · nama Andi".
  final String sourceDetail;

  /// Diisi bila memperbarui kelompok yang sudah ada.
  final String? updateBatchId;
  final BatchUpdateMode updateMode;

  /// Kunci sumber yang hilang dari file baru dan dipilih untuk dibatalkan.
  final List<String> removedSourceKeys;

  bool get isUpdate => updateBatchId != null;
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
    this.fileHash,
    this.sourceDetail = '',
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
  final String? fileHash;
  final String sourceDetail;

  ImportBatch copyWith({
    BatchStatus? status,
    int? count,
    DateTime? rangeStart,
    DateTime? rangeEnd,
    String? fileHash,
    DateTime? importedAt,
  }) => ImportBatch(
    id: id,
    name: name,
    sourceName: sourceName,
    format: format,
    importedAt: importedAt ?? this.importedAt,
    rangeStart: rangeStart ?? this.rangeStart,
    rangeEnd: rangeEnd ?? this.rangeEnd,
    count: count ?? this.count,
    status: status ?? this.status,
    fileHash: fileHash ?? this.fileHash,
    sourceDetail: sourceDetail,
  );
}
