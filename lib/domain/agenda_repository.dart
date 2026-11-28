import 'package:flutter/foundation.dart';

import 'import_models.dart';
import 'models.dart';

/// Kontrak penyimpanan agenda. Tahap A memakai data contoh di memori;
/// Tahap B menggantinya dengan SQLite tanpa mengubah layar (PRD §15).
///
/// Repository memberi tahu pendengar setiap kali data berubah.
abstract interface class AgendaRepository implements Listenable {
  /// Penanda bahwa data berasal dari contoh, bukan penyimpanan nyata.
  bool get isSampleData;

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

  /// Menyimpan kandidat terpilih sebagai satu kelompok (atomik).
  Future<ImportBatch> commitImport(ImportPlan plan);

  /// Membatalkan item aktif milik kelompok; riwayat selesai dipertahankan.
  Future<int> cancelImportBatch(String batchId);
}
