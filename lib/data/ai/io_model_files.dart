import 'dart:io';
import 'dart:isolate';

import 'package:cryptography/dart.dart';

import '../../domain/ai/local_ai_ports.dart';

/// File model di folder internal aplikasi (bukan di APK, tidak ikut
/// cadangan Android karena `allowBackup=false`).
class IoModelFiles implements ModelFiles {
  IoModelFiles({required this._baseDir, this._freeBytesOf, this._nativeSha256});

  final Future<Directory> Function() _baseDir;
  final Future<int?> Function(String path)? _freeBytesOf;

  /// Hash cepat dari platform (Android MessageDigest); null = pakai Dart.
  final Future<String?> Function(String path)? _nativeSha256;

  Future<Directory> _dir() async {
    final d = Directory('${(await _baseDir()).path}/models');
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  @override
  Future<String> pathFor(String fileName) async =>
      '${(await _dir()).path}/$fileName';

  @override
  Future<String> tempPathFor(String fileName) async =>
      '${(await _dir()).path}/$fileName.part';

  @override
  Future<int?> freeBytes() async {
    final f = _freeBytesOf;
    if (f == null) return null;
    try {
      return await f((await _dir()).path);
    } on Object {
      return null;
    }
  }

  @override
  Future<FileInfo?> stat(String path) async {
    final s = await FileStat.stat(path);
    if (s.type != FileSystemEntityType.file) return null;
    return (size: s.size, modified: s.modified);
  }

  @override
  Future<void> delete(String path) async {
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }

  @override
  Future<void> rename(String from, String to) async {
    await File(from).rename(to);
  }

  @override
  Future<void> writeStream(
    String path,
    Stream<List<int>> data,
    void Function(int written) onProgress,
  ) async {
    final sink = File(path).openWrite();
    var n = 0;
    try {
      await for (final chunk in data) {
        sink.add(chunk);
        n += chunk.length;
        onProgress(n);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  @override
  Future<String> sha256Of(String path) async {
    final native = _nativeSha256;
    if (native != null) {
      final h = await native(path);
      if (h != null) return h.toLowerCase();
    }
    return Isolate.run(() => _dartSha256(path));
  }
}

Future<String> _dartSha256(String path) async {
  final sink = const DartSha256().newHashSink();
  await for (final chunk in File(path).openRead()) {
    sink.add(chunk);
  }
  sink.close();
  final hash = await sink.hash();
  return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}
