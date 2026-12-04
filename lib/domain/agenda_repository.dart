import 'package:flutter/foundation.dart' hide Category;

import 'category_catalog.dart';
import 'import_models.dart';
import 'models.dart';

/// Kontrak penyimpanan agenda (PRD §15). Aplikasi memakai SQLite
/// (`SqliteAgendaRepository`); widget test memakai versi memori.
///
/// Repository memberi tahu pendengar setiap kali data berubah.
abstract interface class AgendaRepository implements Listenable {
  /// Penanda bahwa data berasal dari contoh di memori, bukan penyimpanan nyata.
  bool get isSampleData;

  /// Memberi tahu pendengar agar membaca ulang, misalnya setelah data diubah
  /// dari luar layar (tombol notifikasi, pemulihan cadangan).
  void reload();

  /// Menambah kemunculan kegiatan berulang sampai horizon terbaru
  /// (dipanggil saat aplikasi dibuka dan oleh tugas latar belakang).
  Future<void> extendHorizon();

  /// Occurrence dengan waktu mulai pada `[from, to)`, terurut.
  Future<List<Occurrence>> occurrencesBetween(DateTime from, DateTime to);

  Future<Occurrence?> occurrence(String id);

  Future<Event?> event(String id);

  /// Membuat kegiatan baru dan mengembalikan occurrence pertamanya.
  Future<Occurrence> createEvent(EventSpec spec, {String? batchId});

  Future<void> updateEvent(
    String occurrenceId,
    EventSpec spec,
    EditScope scope,
  );

  /// Menghapus kemunculan ini atau rangkaian yang belum selesai.
  /// Riwayat selesai dipertahankan (PRD §9).
  Future<int> deleteEvent(String occurrenceId, EditScope scope);

  Future<void> markDone(String occurrenceId);

  Future<void> undoDone(String occurrenceId);

  /// Menunda pengingat satu occurrence. Jadwal lain tidak bergeser.
  Future<void> snooze(String occurrenceId, DateTime until);

  Future<List<ImportBatch>> importBatches();

  Future<ImportBatch?> importBatch(String batchId);

  Future<List<Occurrence>> batchOccurrences(String batchId);

  /// Menyimpan kandidat terpilih sebagai satu kelompok (atomik), atau
  /// memperbarui kelompok [ImportPlan.updateBatchId] (PRD §14).
  Future<ImportBatch> commitImport(ImportPlan plan);

  /// Kelompok aktif yang dibuat dari file dengan hash sama (impor identik).
  Future<ImportBatch?> batchByHash(String fileHash);

  /// Catatan sumber kegiatan sebuah kelompok, untuk pembaruan dan diff.
  Future<List<ImportRecord>> importRecords(String batchId);

  /// Membatalkan item aktif milik kelompok; riwayat selesai dipertahankan.
  Future<int> cancelImportBatch(String batchId);

  // ------------------------------------------------------------ kategori

  /// Kategori tersimpan, urut sesuai Pengaturan.
  Future<List<CategoryInfo>> categories();

  /// Menambah atau mengubah satu kategori (kunci: id).
  Future<void> saveCategory(CategoryInfo info);

  /// Menyimpan urutan baru (id dari atas ke bawah).
  Future<void> reorderCategories(List<String> ids);

  /// Jumlah kegiatan (rangkaian) yang memakai kategori [id].
  Future<int> countInCategory(String id);

  /// Menghapus kategori setelah semua kegiatannya dipindah ke [moveTo].
  /// Mengembalikan jumlah kegiatan yang dipindah.
  Future<int> deleteCategory(String id, {required Category moveTo});
}
