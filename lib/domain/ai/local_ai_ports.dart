import 'dart:async';

/// Antarmuka platform untuk AI lokal. Implementasi nyata ada di
/// `lib/data/ai/` dan `lib/platform/`; test memakai tiruan di memori.

/// Tanda batal yang bisa dicek dan ditunggu.
class CancelToken {
  final _done = Completer<void>();

  bool get isCancelled => _done.isCompleted;

  /// Selesai saat [cancel] dipanggil.
  Future<void> get whenCancelled => _done.future;

  void cancel() {
    if (!_done.isCompleted) _done.complete();
  }
}

/// Unduhan dihentikan pengguna.
class DownloadCancelled implements Exception {
  const DownloadCancelled();
}

/// Unduhan gagal (jaringan putus, server menolak). File sementara
/// dipertahankan agar "Coba lagi" bisa melanjutkan.
class DownloadFailed implements Exception {
  const DownloadFailed(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Inferensi dibatalkan (pengguna, pergantian/penghapusan model).
class InferenceCancelled implements Exception {
  const InferenceCancelled();
}

/// Ukuran dan waktu ubah file, untuk penanda verifikasi.
typedef FileInfo = ({int size, DateTime modified});

abstract interface class ModelFiles {
  /// Lokasi file model terpasang (di penyimpanan internal aplikasi, di luar
  /// APK).
  Future<String> pathFor(String fileName);

  /// Lokasi file sementara selama unduhan.
  Future<String> tempPathFor(String fileName);

  /// Ruang kosong (byte) di folder model; null bila tidak diketahui.
  Future<int?> freeBytes();

  Future<FileInfo?> stat(String path);

  Future<void> delete(String path);

  Future<void> rename(String from, String to);

  /// SHA-256 isi file (hex huruf kecil). Dijalankan di luar UI isolate.
  Future<String> sha256Of(String path);

  /// Menyalin [data] ke [path] (impor file model dari pemilih file).
  Future<void> writeStream(
    String path,
    Stream<List<int>> data,
    void Function(int written) onProgress,
  );
}

abstract interface class ModelDownloader {
  /// Mengunduh [url] ke [path], melanjutkan dari byte [offset] bila server
  /// mendukung Range (bila tidak, mulai ulang dari awal). [onProgress]
  /// menerima jumlah byte yang sudah ada di [path].
  ///
  /// Melempar [DownloadCancelled] saat [cancel] dibatalkan dan
  /// [DownloadFailed] untuk kegagalan jaringan/server.
  Future<void> download(
    Uri url,
    String path, {
    required int offset,
    required int total,
    required void Function(int received) onProgress,
    required CancelToken cancel,
  });
}

/// Mesin inferensi lokal. Paling banyak satu model dimuat.
abstract interface class ModelRuntime {
  /// Memuat model dari [path]; melempar bila gagal (file rusak, memori).
  Future<void> load(String path);

  /// Melepas model yang dimuat (aman dipanggil bila tidak ada).
  Future<void> unload();

  /// Menghasilkan JSON sesuai [schema] (dekode terbatas grammar).
  /// Melempar [InferenceCancelled] bila [cancel] dibatalkan.
  Future<String> generateJson({
    required String system,
    required String user,
    required Map<String, Object?> schema,
    required CancelToken cancel,
    int maxTokens = 160,
  });
}

/// Pilihan model aktif dan penanda verifikasi, disimpan di perangkat.
abstract interface class AiPrefs {
  String? get activeModelId;

  Future<void> setActiveModelId(String? id);

  /// Penanda "file ini sudah lolos SHA-256": ukuran dan waktu ubahnya.
  String? verifiedMarker(String modelId);

  Future<void> setVerifiedMarker(String modelId, String? marker);
}

String fileMarker(FileInfo info) =>
    '${info.size}:${info.modified.millisecondsSinceEpoch}';
