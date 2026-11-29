import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/ai/local_ai_ports.dart';
import '../domain/ai/model_catalog.dart';

/// Status pemasangan satu model di katalog.
enum InstallStatus {
  /// Katalog belum terverifikasi: unduhan dinonaktifkan.
  unavailable,
  notInstalled,
  downloading,
  verifying,
  installed,
  failed,
}

class ModelEntry {
  const ModelEntry({
    required this.status,
    this.received = 0,
    this.message,
    this.partialBytes = 0,
  });

  final InstallStatus status;

  /// Byte yang sudah diterima selama mengunduh.
  final int received;

  /// Pesan untuk pengguna (gagal, dibatalkan, rusak).
  final String? message;

  /// Sisa unduhan terputus yang bisa dilanjutkan "Coba lagi".
  final int partialBytes;

  ModelEntry copyWith({
    InstallStatus? status,
    int? received,
    String? message,
    bool clearMessage = false,
    int? partialBytes,
  }) => ModelEntry(
    status: status ?? this.status,
    received: received ?? this.received,
    message: clearMessage ? null : (message ?? this.message),
    partialBytes: partialBytes ?? this.partialBytes,
  );
}

/// Keadaan runtime untuk model aktif.
enum RuntimeStatus {
  /// Tidak ada model aktif: chat memakai pemahaman pola dan formulir.
  none,

  /// Ada model aktif, belum dimuat (dimuat saat chat membutuhkannya).
  notLoaded,
  loading,
  ready,
  failed,
}

/// Model aktif tidak bisa dipakai (tidak ada, gagal dimuat).
class ModelUnavailable implements Exception {
  const ModelUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Pengelola AI lokal (Pengaturan → AI Lokal): unduh, verifikasi, aktifkan,
/// ganti, hapus, dan inferensi. Paling banyak satu model dimuat; agenda,
/// alarm, dan riwayat chat tidak pernah disentuh.
class LocalAiController extends ChangeNotifier {
  LocalAiController({
    required this.files,
    required this.downloader,
    required this.runtime,
    required this.prefs,
    this.catalog = modelCatalog,
    this.spaceMargin = 64 * 1000 * 1000,
    this.inferenceTimeout = const Duration(seconds: 20),
    this.maxAutoRetries = 5,
    this.retryDelay = const Duration(seconds: 3),
  });

  /// Lanjut otomatis setelah koneksi tersendat (bila ada kemajuan).
  final int maxAutoRetries;
  final Duration retryDelay;

  final ModelFiles files;
  final ModelDownloader downloader;
  final ModelRuntime runtime;
  final AiPrefs prefs;
  final List<ModelSpec> catalog;

  /// Cadangan ruang kosong di luar ukuran file (byte).
  final int spaceMargin;

  /// Batas waktu satu permintaan chat (PRD §12: tawarkan formulir).
  final Duration inferenceTimeout;

  final Map<String, ModelEntry> _entries = {};
  final Map<String, CancelToken> _downloads = {};

  String? _activeId;
  String? _loadedId;
  RuntimeStatus _runtime = RuntimeStatus.none;
  String? _runtimeMessage;
  bool _switching = false;
  CancelToken? _inference;
  Completer<void>? _inferenceDone;

  ModelEntry entry(String id) =>
      _entries[id] ??
      ModelEntry(
        status: (_catalogById(id)?.verified ?? false)
            ? InstallStatus.notInstalled
            : InstallStatus.unavailable,
      );

  String? get activeId => _activeId;
  ModelSpec? get activeModel => _catalogById(_activeId);
  String? get loadedId => _loadedId;
  RuntimeStatus get runtimeStatus => _runtime;
  String? get runtimeMessage => _runtimeMessage;

  /// Sedang memuat atau mengganti model.
  bool get switching => _switching;

  /// Chat sedang menunggu jawaban model (bukan pemanasan).
  bool get inferring => _inference != null && !_warming;

  bool _warming = false;

  /// Impor file model dari HP sedang berjalan.
  bool importing = false;
  int importReceived = 0;
  String? importMessage;
  bool importFailed = false;

  /// Ada unduhan berjalan (satu per satu agar ruang dan jaringan terkendali).
  bool get downloading => _downloads.isNotEmpty;

  /// Chat boleh mencoba model (bila gagal tetap ada pola/formulir).
  bool get modelUsable =>
      _activeId != null &&
      _runtime != RuntimeStatus.failed &&
      !_switching &&
      entry(_activeId!).status == InstallStatus.installed;

  ModelSpec? _catalogById(String? id) {
    for (final m in catalog) {
      if (m.id == id) return m;
    }
    return null;
  }

  void _set(String id, ModelEntry e) {
    _entries[id] = e;
    notifyListeners();
  }

  // ----------------------------------------------------------------- awal

  /// Membaca file di perangkat dan pilihan model aktif (setelah dibuka ulang).
  Future<void> init() async {
    for (final m in catalog) {
      if (!m.verified) {
        _entries[m.id] = const ModelEntry(status: InstallStatus.unavailable);
        continue;
      }
      final info = await files.stat(await files.pathFor(m.fileName));
      final part = await files.stat(await files.tempPathFor(m.fileName));
      if (info != null && info.size == m.sizeBytes) {
        _entries[m.id] = const ModelEntry(status: InstallStatus.installed);
      } else {
        _entries[m.id] = ModelEntry(
          status: InstallStatus.notInstalled,
          partialBytes: part?.size ?? 0,
        );
      }
    }
    final saved = prefs.activeModelId;
    if (saved != null) {
      if (entry(saved).status == InstallStatus.installed) {
        _activeId = saved;
        _runtime = RuntimeStatus.notLoaded;
      } else {
        await prefs.setActiveModelId(null);
        _runtimeMessage =
            'Model aktif sebelumnya tidak ditemukan. Chat memakai pemahaman '
            'pola dan formulir.';
      }
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- unduh

  /// Hanya atas tindakan pengguna. Melanjutkan sisa unduhan yang terputus.
  Future<void> download(String id) async {
    final m = _catalogById(id);
    if (m == null || !m.verified || _downloads.containsKey(id)) return;
    if (downloading) return;
    final status = entry(id).status;
    if (status == InstallStatus.installed ||
        status == InstallStatus.verifying) {
      return;
    }
    final temp = await files.tempPathFor(m.fileName);
    final target = await files.pathFor(m.fileName);
    var partial = (await files.stat(temp))?.size ?? 0;
    if (partial > m.sizeBytes) {
      await files.delete(temp);
      partial = 0;
    }

    final need = m.sizeBytes - partial + spaceMargin;
    final free = await files.freeBytes();
    if (free != null && free < need) {
      _set(
        id,
        ModelEntry(
          status: InstallStatus.failed,
          partialBytes: partial,
          message:
              'Ruang kosong tidak cukup: perlu ${formatBytes(need)}, '
              'tersedia ${formatBytes(free)}. Kosongkan penyimpanan atau '
              'hapus model lain, lalu coba lagi.',
        ),
      );
      return;
    }

    final token = CancelToken();
    _downloads[id] = token;
    _set(id, ModelEntry(status: InstallStatus.downloading, received: partial));
    var lastNotified = partial;
    var autoRetries = 0;
    while (true) {
      final from = partial;
      try {
        await downloader.download(
          m.downloadUrl,
          temp,
          offset: from,
          total: m.sizeBytes,
          cancel: token,
          onProgress: (received) {
            // Kabari layar tiap ±1 MB agar tidak membanjiri rebuild.
            if (received - lastNotified >= 1000000 ||
                received >= m.sizeBytes ||
                received < lastNotified) {
              lastNotified = received;
              _set(id, entry(id).copyWith(received: received));
            }
          },
        );
        break;
      } on Object catch (e) {
        if (e is DownloadCancelled || token.isCancelled) {
          _downloads.remove(id);
          await files.delete(temp);
          _set(
            id,
            const ModelEntry(
              status: InstallStatus.notInstalled,
              message: 'Unduhan dibatalkan. File sementara sudah dihapus.',
            ),
          );
          return;
        }
        final kept = (await files.stat(temp))?.size ?? 0;
        // Koneksi tersendat tapi masih ada kemajuan: lanjut otomatis.
        // Tanpa kemajuan (offline) langsung berhenti dan tawarkan Coba lagi.
        if (kept > from && autoRetries < maxAutoRetries) {
          autoRetries++;
          partial = kept;
          _set(
            id,
            ModelEntry(
              status: InstallStatus.downloading,
              received: kept,
              message:
                  'Koneksi tersendat; melanjutkan otomatis '
                  '($autoRetries/$maxAutoRetries)…',
            ),
          );
          await Future.any([
            Future<void>.delayed(retryDelay * autoRetries),
            token.whenCancelled,
          ]);
          continue;
        }
        _downloads.remove(id);
        _set(
          id,
          ModelEntry(
            status: InstallStatus.failed,
            partialBytes: kept,
            message:
                'Unduhan terhenti: ${e is DownloadFailed ? e.message : 'koneksi '
                          'terputus'}. "Coba lagi" melanjutkan dari '
                '${formatBytes(kept)}.',
          ),
        );
        return;
      }
    }
    _downloads.remove(id);

    // Verifikasi ukuran dan SHA-256 sebelum ditandai siap.
    _set(id, const ModelEntry(status: InstallStatus.verifying));
    final info = await files.stat(temp);
    if (info == null || info.size != m.sizeBytes) {
      await files.delete(temp);
      _set(
        id,
        ModelEntry(
          status: InstallStatus.failed,
          message:
              'Ukuran file tidak sesuai (${formatBytes(info?.size ?? 0)} dari '
              '${formatBytes(m.sizeBytes)}). File dihapus; unduh ulang.',
        ),
      );
      return;
    }
    final String hash;
    try {
      hash = await files.sha256Of(temp);
    } on Object catch (e) {
      _set(
        id,
        ModelEntry(
          status: InstallStatus.failed,
          partialBytes: info.size,
          message: 'File tidak bisa dibaca untuk verifikasi: $e',
        ),
      );
      return;
    }
    if (hash != m.sha256) {
      await files.delete(temp);
      _set(
        id,
        const ModelEntry(
          status: InstallStatus.failed,
          message:
              'File rusak: checksum SHA-256 tidak cocok. File dihapus; '
              'unduh ulang.',
        ),
      );
      return;
    }
    await files.delete(target);
    await files.rename(temp, target);
    final finalInfo = await files.stat(target);
    if (finalInfo != null) {
      await prefs.setVerifiedMarker(id, fileMarker(finalInfo));
    }
    _set(id, const ModelEntry(status: InstallStatus.installed));
  }

  /// Menghentikan unduhan; file sementara dihapus.
  void cancelDownload(String id) => _downloads[id]?.cancel();

  /// Mengulang unduhan yang gagal (melanjutkan sisa file sementara).
  Future<void> retry(String id) => download(id);

  // ---------------------------------------------------------------- impor

  /// Impor file GGUF dari HP (pemilih file). File hanya diterima bila
  /// ukuran dan SHA-256-nya sama dengan salah satu model di katalog.
  /// Mengembalikan id model, atau null bila ditolak.
  Future<String?> importFile({
    required String name,
    required int? size,
    required Stream<List<int>> data,
  }) async {
    if (importing || downloading || _switching) return null;
    final bySize = [
      for (final m in catalog)
        if (m.verified && (size == null || m.sizeBytes == size)) m,
    ];
    void fail(String msg) {
      importing = false;
      importFailed = true;
      importMessage = msg;
      notifyListeners();
    }

    importing = true;
    importFailed = false;
    importReceived = 0;
    importMessage = 'Menyalin $name…';
    notifyListeners();
    if (bySize.isEmpty) {
      final sz = size == null ? 'ukuran tidak diketahui' : formatBytes(size);
      fail(
        'File "$name" ($sz) tidak cocok dengan model di katalog. Hanya file '
        'GGUF dari katalog yang bisa dipasang.',
      );
      return null;
    }
    final need = (size ?? bySize.first.sizeBytes) + spaceMargin;
    final free = await files.freeBytes();
    if (free != null && free < need) {
      fail(
        'Ruang kosong tidak cukup: perlu ${formatBytes(need)}, tersedia '
        '${formatBytes(free)}.',
      );
      return null;
    }
    final temp = await files.tempPathFor('impor.gguf');
    try {
      var last = 0;
      await files.writeStream(temp, data, (n) {
        if (n - last >= 1000000) {
          last = n;
          importReceived = n;
          notifyListeners();
        }
      });
    } on Object catch (e) {
      await files.delete(temp);
      fail('File tidak bisa disalin: $e');
      return null;
    }
    final info = await files.stat(temp);
    final matches = [
      for (final m in bySize)
        if (m.sizeBytes == info?.size) m,
    ];
    if (matches.isEmpty) {
      await files.delete(temp);
      fail('Ukuran file tidak cocok dengan model mana pun di katalog.');
      return null;
    }
    importMessage = 'Memeriksa checksum…';
    notifyListeners();
    final hash = await files.sha256Of(temp);
    ModelSpec? m;
    for (final c in matches) {
      if (c.sha256 == hash) m = c;
    }
    if (m == null) {
      await files.delete(temp);
      fail(
        'Checksum SHA-256 tidak cocok dengan katalog. File mungkin rusak '
        'atau versi lain; tidak dipasang.',
      );
      return null;
    }
    final target = await files.pathFor(m.fileName);
    if (_loadedId == m.id) await _unload();
    await files.delete(target);
    await files.rename(temp, target);
    final fin = await files.stat(target);
    if (fin != null) await prefs.setVerifiedMarker(m.id, fileMarker(fin));
    importing = false;
    importMessage = '${m.name} terpasang dari file.';
    _entries[m.id] = const ModelEntry(status: InstallStatus.installed);
    notifyListeners();
    return m.id;
  }

  // ------------------------------------------------------------ verifikasi

  /// File terpasang utuh: ukuran sama, dan SHA-256 dicek ulang bila file
  /// berubah sejak terakhir diverifikasi.
  Future<bool> _verifyInstalled(ModelSpec m) async {
    final path = await files.pathFor(m.fileName);
    final info = await files.stat(path);
    if (info == null || info.size != m.sizeBytes) return false;
    if (prefs.verifiedMarker(m.id) == fileMarker(info)) return true;
    final hash = await files.sha256Of(path);
    if (hash != m.sha256) return false;
    await prefs.setVerifiedMarker(m.id, fileMarker(info));
    return true;
  }

  // ------------------------------------------------------------ aktifkan

  /// Mengganti model aktif: verifikasi file, lepas model lama, muat model
  /// baru. Pilihan disimpan hanya bila berhasil dimuat; bila gagal, model
  /// sebelumnya dipulihkan. Mengembalikan true bila berhasil.
  Future<bool> activate(String id) async {
    final m = _catalogById(id);
    if (m == null || _switching) return false;
    if (entry(id).status != InstallStatus.installed) return false;
    if (_loadedId == id && _runtime == RuntimeStatus.ready) {
      _activeId = id;
      await prefs.setActiveModelId(id);
      notifyListeners();
      return true;
    }
    _switching = true;
    _runtimeMessage = null;
    notifyListeners();
    try {
      await _stopInference();
      if (!await _verifyInstalled(m)) {
        _set(
          id,
          const ModelEntry(
            status: InstallStatus.failed,
            message:
                'File model tidak utuh (ukuran/checksum berubah). Hapus lalu '
                'unduh ulang.',
          ),
        );
        _runtimeMessage = 'Model tidak diganti; file baru gagal diverifikasi.';
        return false;
      }
      final previous = _loadedId ?? _activeId;
      _runtime = RuntimeStatus.loading;
      notifyListeners();
      await _unload();
      try {
        await runtime.load(await files.pathFor(m.fileName));
        _loadedId = id;
        _activeId = id;
        _runtime = RuntimeStatus.ready;
        await prefs.setActiveModelId(id);
        unawaited(_warmUp());
        return true;
      } on Object catch (e) {
        final failure = '${m.name} gagal dimuat: ${_short(e)}';
        final prev = _catalogById(previous);
        if (prev != null && prev.id != id) {
          try {
            await runtime.load(await files.pathFor(prev.fileName));
            _loadedId = prev.id;
            _activeId = prev.id;
            _runtime = RuntimeStatus.ready;
            _runtimeMessage = '$failure. Kembali ke ${prev.name}.';
            return false;
          } on Object catch (e2) {
            _activeId = prev.id;
            _runtime = RuntimeStatus.failed;
            _runtimeMessage =
                '$failure. ${prev.name} juga gagal dimuat ulang '
                '(${_short(e2)}). Chat memakai pemahaman pola dan formulir.';
            return false;
          }
        }
        _runtime = _activeId == null
            ? RuntimeStatus.none
            : RuntimeStatus.failed;
        _runtimeMessage = '$failure. Chat memakai pemahaman pola dan formulir.';
        return false;
      }
    } finally {
      _switching = false;
      notifyListeners();
    }
  }

  /// Menonaktifkan model tanpa menghapus file.
  Future<void> deactivate() async {
    if (_switching) return;
    await _stopInference();
    await _unload();
    _activeId = null;
    _runtime = RuntimeStatus.none;
    _runtimeMessage = null;
    await prefs.setActiveModelId(null);
    notifyListeners();
  }

  // ---------------------------------------------------------------- hapus

  /// Menghapus file model (dan sisa unduhan). Bila model aktif, model
  /// dilepas dulu; agenda dan riwayat chat tidak tersentuh.
  Future<void> delete(String id) async {
    final m = _catalogById(id);
    if (m == null || _switching) return;
    final dl = _downloads[id];
    if (dl != null) {
      dl.cancel();
      // Penanganan pembatalan di [download] menghapus file sementara.
      return;
    }
    if (_loadedId == id || _activeId == id) {
      await _stopInference();
      if (_loadedId == id) await _unload();
      if (_activeId == id) {
        _activeId = null;
        _runtime = RuntimeStatus.none;
        _runtimeMessage =
            '${m.name} dihapus. Chat memakai pemahaman pola dan formulir.';
        await prefs.setActiveModelId(null);
      }
    }
    await files.delete(await files.pathFor(m.fileName));
    await files.delete(await files.tempPathFor(m.fileName));
    await prefs.setVerifiedMarker(id, null);
    _set(id, const ModelEntry(status: InstallStatus.notInstalled));
  }

  Future<void> _unload() async {
    if (_loadedId == null) return;
    try {
      await runtime.unload();
    } finally {
      _loadedId = null;
    }
  }

  // ------------------------------------------------------------ inferensi

  /// Satu permintaan JSON ke model aktif. Model dimuat bila belum.
  /// Melempar [ModelUnavailable], [TimeoutException], [InferenceCancelled].
  Future<String> runJson({
    required String system,
    required String user,
    required Map<String, Object?> schema,
  }) async {
    if (!modelUsable) {
      throw const ModelUnavailable('Belum ada model lokal yang siap.');
    }
    // Pemanasan memberi jalan untuk permintaan pengguna.
    if (_warming) await _stopInference();
    if (_inference != null) {
      throw const ModelUnavailable('Model sedang memproses permintaan lain.');
    }
    final token = CancelToken();
    _inference = token;
    _inferenceDone = Completer<void>();
    notifyListeners();
    try {
      await _ensureLoaded();
      if (token.isCancelled) throw const InferenceCancelled();
      final result = runtime.generateJson(
        system: system,
        user: user,
        schema: schema,
        cancel: token,
      );
      return await result.timeout(
        inferenceTimeout,
        onTimeout: () {
          token.cancel();
          throw TimeoutException('Model lokal terlalu lama.');
        },
      );
    } finally {
      _inference = null;
      _inferenceDone?.complete();
      _inferenceDone = null;
      notifyListeners();
    }
  }

  /// Memuat model aktif lebih awal (saat layar chat dibuka) lalu
  /// memanaskannya, agar pesan pertama tidak menunggu muat + pemanasan.
  Future<void> prepare() async {
    if (!modelUsable || _inference != null) return;
    if (_loadedId == _activeId && _runtime == RuntimeStatus.ready) return;
    try {
      await _ensureLoaded();
      await _warmUp();
    } on Object {
      // Status gagal sudah dicatat; chat tetap memakai pola/formulir.
    }
  }

  /// Satu generasi kecil setelah model dimuat: membaca bobot dari
  /// penyimpanan ke memori dan menyiapkan graf, sehingga jawaban pertama
  /// lebih cepat. Dibatalkan otomatis bila pengguna mengirim pesan.
  Future<void> _warmUp() async {
    if (_inference != null || _loadedId == null) return;
    final token = CancelToken();
    _inference = token;
    _warming = true;
    _inferenceDone = Completer<void>();
    try {
      await runtime.generateJson(
        system: 'Balas JSON.',
        user: 'besok jam 7 pagi rapat',
        schema: const {
          'type': 'object',
          'properties': {
            'ok': {'type': 'boolean'},
          },
          'required': ['ok'],
        },
        cancel: token,
        maxTokens: 8,
      );
    } on Object {
      // Pemanasan boleh gagal/dibatalkan.
    } finally {
      _warming = false;
      _inference = null;
      _inferenceDone?.complete();
      _inferenceDone = null;
    }
  }

  /// Membatalkan permintaan yang sedang berjalan (tombol Batal di chat).
  void cancelInference() => _inference?.cancel();

  Future<void> _stopInference() async {
    final done = _inferenceDone;
    _inference?.cancel();
    if (done != null) await done.future;
  }

  Future<void> _ensureLoaded() async {
    final id = _activeId;
    final m = _catalogById(id);
    if (m == null) throw const ModelUnavailable('Belum ada model aktif.');
    if (_loadedId == id && _runtime == RuntimeStatus.ready) return;
    _runtime = RuntimeStatus.loading;
    notifyListeners();
    try {
      await _unload();
      await runtime.load(await files.pathFor(m.fileName));
      _loadedId = id;
      _runtime = RuntimeStatus.ready;
      _runtimeMessage = null;
    } on Object catch (e) {
      _runtime = RuntimeStatus.failed;
      _runtimeMessage =
          '${m.name} gagal dimuat: ${_short(e)}. Chat memakai pemahaman pola '
          'dan formulir.';
      throw ModelUnavailable(_runtimeMessage!);
    } finally {
      notifyListeners();
    }
  }

  static String _short(Object e) {
    final s = e.toString();
    return s.length > 160 ? '${s.substring(0, 160)}…' : s;
  }

  @override
  void dispose() {
    for (final t in _downloads.values) {
      t.cancel();
    }
    _inference?.cancel();
    unawaited(runtime.unload().catchError((Object _) {}));
    super.dispose();
  }
}
