import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/data/ai/http_model_downloader.dart';
import 'package:jarvis/domain/ai/local_ai_ports.dart';

/// Server HTTP lokal (loopback) untuk menguji pengunduh tanpa internet.
class _Server {
  _Server(this.body);

  final List<int> body;
  HttpServer? _server;
  bool supportRange = true;

  /// Putuskan koneksi setelah sekian byte (sekali).
  int? cutAfter;
  final ranges = <String?>[];

  Future<Uri> start() async {
    final s = _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    s.listen((req) async {
      final range = req.headers.value(HttpHeaders.rangeHeader);
      ranges.add(range);
      var start = 0;
      if (range != null && supportRange) {
        start = int.parse(RegExp(r'bytes=(\d+)-').firstMatch(range)![1]!);
        req.response.statusCode = HttpStatus.partialContent;
      }
      final part = body.sublist(start);
      req.response.contentLength = part.length;
      final cut = cutAfter;
      if (cut != null && cut < part.length) {
        cutAfter = null;
        // Header terkirim, sebagian isi, lalu koneksi diputus.
        final socket = await req.response.detachSocket();
        socket.add(part.sublist(0, cut));
        await socket.flush();
        socket.destroy();
        return;
      }
      req.response.add(part);
      await req.response.close();
    });
    return Uri.parse('http://127.0.0.1:${s.port}/model.gguf');
  }

  Future<void> stop() async => _server?.close(force: true);
}

void main() {
  late Directory dir;
  final body = List<int>.generate(300000, (i) => i * 7 & 0xff);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('dl_test');
  });
  tearDown(() async => dir.delete(recursive: true));

  Future<int> run(
    Uri url,
    String path, {
    int offset = 0,
    CancelToken? cancel,
  }) async {
    var last = -1;
    await HttpModelDownloader().download(
      url,
      path,
      offset: offset,
      total: body.length,
      onProgress: (r) => last = r,
      cancel: cancel ?? CancelToken(),
    );
    return last;
  }

  test('unduh utuh lalu lanjut dari sisa setelah koneksi putus', () async {
    final server = _Server(body)..cutAfter = 100000;
    final url = await server.start();
    addTearDown(server.stop);
    final path = '${dir.path}/m.part';

    await expectLater(run(url, path), throwsA(isA<DownloadFailed>()));
    final kept = File(path).lengthSync();
    expect(kept, greaterThanOrEqualTo(1));
    expect(kept, lessThan(body.length));

    final last = await run(url, path, offset: kept);
    expect(last, body.length);
    expect(server.ranges.last, 'bytes=$kept-');
    expect(File(path).readAsBytesSync(), body);
  });

  test('server tanpa Range: mulai ulang dari awal', () async {
    final server = _Server(body)..supportRange = false;
    final url = await server.start();
    addTearDown(server.stop);
    final path = '${dir.path}/m.part';
    File(path).writeAsBytesSync(List<int>.filled(500, 9));
    await run(url, path, offset: 500);
    expect(File(path).readAsBytesSync(), body);
  });

  test('dibatalkan: DownloadCancelled', () async {
    final server = _Server(body);
    final url = await server.start();
    addTearDown(server.stop);
    final cancel = CancelToken()..cancel();
    await expectLater(
      run(url, '${dir.path}/m.part', cancel: cancel),
      throwsA(isA<DownloadCancelled>()),
    );
  });

  test('server menolak: pesan HTTP', () async {
    final s = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => s.close(force: true));
    s.listen((req) {
      req.response.statusCode = HttpStatus.notFound;
      unawaited(req.response.close());
    });
    await expectLater(
      run(Uri.parse('http://127.0.0.1:${s.port}/x'), '${dir.path}/m.part'),
      throwsA(
        isA<DownloadFailed>().having((e) => e.message, 'm', contains('404')),
      ),
    );
  });
}
