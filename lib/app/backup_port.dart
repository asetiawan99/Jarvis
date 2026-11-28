import 'dart:typed_data';

/// Cadangan manual terenkripsi (PRD §16). Implementasi: `BackupService`.
abstract interface class BackupPort {
  /// Membuat isi file cadangan terenkripsi dengan kata sandi.
  Future<Uint8List> create(String password);

  /// Membuka dan memeriksa file cadangan tanpa mengubah data.
  /// Melempar [BackupException] bila kata sandi salah atau file rusak.
  Future<BackupPreview> inspect(Uint8List bytes, String password);

  /// Mengganti seluruh data dengan isi cadangan. Data sekarang disimpan
  /// dulu sebagai cadangan otomatis pra-pemulihan.
  Future<void> restore(BackupPreview preview);
}

class BackupPreview {
  const BackupPreview({
    required this.createdAt,
    required this.appVersion,
    required this.eventCount,
    required this.occurrenceCount,
    required this.batchCount,
    required this.payload,
  });

  final DateTime createdAt;
  final String appVersion;
  final int eventCount;
  final int occurrenceCount;
  final int batchCount;

  /// Isi terdekripsi yang sudah tervalidasi.
  final Map<String, Object?> payload;
}

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}
