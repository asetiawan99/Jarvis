import 'dart:async';
import 'dart:convert';

import 'package:cryptography/dart.dart';
import 'package:jarvis/domain/ai/local_ai_ports.dart';
import 'package:jarvis/domain/ai/model_catalog.dart';

/// Tiruan file di memori untuk test AI lokal.
class FakeModelFiles implements ModelFiles {
  final Map<String, List<int>> data = {};
  final Map<String, DateTime> modified = {};
  int? free = 1 << 40;
  int hashCalls = 0;
  var _tick = 0;

  @override
  Future<String> pathFor(String fileName) async => '/models/$fileName';

  @override
  Future<String> tempPathFor(String fileName) async => '/models/$fileName.part';

  @override
  Future<int?> freeBytes() async => free;

  @override
  Future<FileInfo?> stat(String path) async {
    final d = data[path];
    if (d == null) return null;
    return (size: d.length, modified: modified[path]!);
  }

  @override
  Future<void> delete(String path) async {
    data.remove(path);
    modified.remove(path);
  }

  @override
  Future<void> rename(String from, String to) async {
    data[to] = data.remove(from)!;
    modified[to] = modified.remove(from)!;
  }

  @override
  Future<String> sha256Of(String path) async {
    hashCalls++;
    return sha256Hex(data[path]!);
  }

  @override
  Future<void> writeStream(
    String path,
    Stream<List<int>> data,
    void Function(int written) onProgress,
  ) async {
    final all = <int>[];
    await for (final c in data) {
      all.addAll(c);
      onProgress(all.length);
    }
    write(path, all);
  }

  void write(String path, List<int> bytes, {bool append = false}) {
    data[path] = [if (append) ...?data[path], ...bytes];
    modified[path] = DateTime(2026, 1, 1, 0, 0, _tick++);
  }
}

String sha256Hex(List<int> bytes) => const DartSha256()
    .hashSync(bytes)
    .bytes
    .map((b) => b.toRadixString(16).padLeft(2, '0'))
    .join();

/// Isi file contoh untuk model tiruan.
List<int> modelBytes(String id, int size) {
  final seed = utf8.encode(id);
  return [for (var i = 0; i < size; i++) seed[i % seed.length] ^ (i & 0xff)];
}

ModelSpec fakeSpec(
  String id, {
  int size = 4000,
  bool verified = true,
  String? sha,
}) => ModelSpec(
  id: id,
  tier: ModelTier.ringan,
  name: 'Model $id',
  quantization: 'GGUF 4-bit',
  repo: 'contoh/$id',
  revision: '0' * 40,
  fileName: '$id.gguf',
  sizeBytes: size,
  sha256: sha ?? sha256Hex(modelBytes(id, size)),
  license: 'Apache-2.0',
  upstream: 'contoh/$id',
  verified: verified,
);

/// Pengunduh tiruan: menulis isi model per potongan 1000 byte.
class FakeDownloader implements ModelDownloader {
  FakeDownloader(this.files, this.catalog);

  final FakeModelFiles files;
  final List<ModelSpec> catalog;

  /// Putus setelah sekian byte (sekali), seperti koneksi hilang.
  int? failAfter;

  /// Setelah putus, HP offline: percobaan berikutnya gagal tanpa byte.
  bool offlineAfterFail = false;
  bool offline = false;

  /// Isi diganti sampah (checksum tidak cocok).
  bool corrupt = false;

  /// Menunggu sampai dilepas (untuk menguji Batal).
  Completer<void>? gate;
  final offsets = <int>[];

  @override
  Future<void> download(
    Uri url,
    String path, {
    required int offset,
    required int total,
    required void Function(int received) onProgress,
    required CancelToken cancel,
  }) async {
    offsets.add(offset);
    if (offline) throw const DownloadFailed('tidak ada jaringan');
    final spec = catalog.firstWhere((m) => m.downloadUrl == url);
    final all = corrupt
        ? List<int>.filled(spec.sizeBytes, 7)
        : modelBytes(spec.id, spec.sizeBytes);
    var pos = offset;
    while (pos < total) {
      if (gate != null) {
        await Future.any([gate!.future, cancel.whenCancelled]);
      }
      if (cancel.isCancelled) throw const DownloadCancelled();
      final end = (pos + 1000).clamp(0, total);
      files.write(path, all.sublist(pos, end), append: pos > 0);
      pos = end;
      onProgress(pos);
      final f = failAfter;
      if (f != null && pos >= f) {
        failAfter = null;
        offline = offlineAfterFail;
        throw const DownloadFailed('koneksi terputus');
      }
      await Future<void>.delayed(Duration.zero);
    }
  }
}

/// Runtime tiruan: mencatat muat/lepas, bisa dibuat gagal atau lambat.
class FakeRuntime implements ModelRuntime {
  String? loaded;
  final failLoad = <String>{};
  final log = <String>[];
  String reply =
      '{"intent":"create","title":"Rapat tim","date":"besok",'
      '"time":"jam 7 pagi","category":"pekerjaan"}';

  /// Bila diisi, inferensi menunggu ini (atau pembatalan).
  Completer<void>? hold;

  @override
  Future<void> load(String path) async {
    log.add('load $path');
    if (failLoad.contains(path)) throw StateError('gagal memuat $path');
    loaded = path;
  }

  @override
  Future<void> unload() async {
    if (loaded != null) log.add('unload $loaded');
    loaded = null;
  }

  @override
  Future<String> generateJson({
    required String system,
    required String user,
    required Map<String, Object?> schema,
    required CancelToken cancel,
    int maxTokens = 160,
  }) async {
    if (loaded == null) throw StateError('belum dimuat');
    log.add('generate $user');
    final h = hold;
    if (h != null) await Future.any([h.future, cancel.whenCancelled]);
    if (cancel.isCancelled) throw const InferenceCancelled();
    return reply;
  }
}

class FakeAiPrefs implements AiPrefs {
  String? active;
  final markers = <String, String>{};

  @override
  String? get activeModelId => active;

  @override
  Future<void> setActiveModelId(String? id) async => active = id;

  @override
  String? verifiedMarker(String modelId) => markers[modelId];

  @override
  Future<void> setVerifiedMarker(String modelId, String? marker) async {
    if (marker == null) {
      markers.remove(modelId);
    } else {
      markers[modelId] = marker;
    }
  }
}
