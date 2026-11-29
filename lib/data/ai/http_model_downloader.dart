import 'dart:async';
import 'dart:io';

import '../../domain/ai/local_ai_ports.dart';

/// Pengunduh file model lewat HTTPS dengan dukungan lanjut (Range),
/// pembatalan, dan batas waktu macet. Hanya dipanggil dari tombol Unduh.
class HttpModelDownloader implements ModelDownloader {
  HttpModelDownloader({
    this.stallTimeout = const Duration(seconds: 45),
    HttpClient Function()? clientFactory,
  }) : _clientFactory = clientFactory ?? HttpClient.new;

  /// Tidak ada byte baru selama ini = koneksi dianggap putus.
  final Duration stallTimeout;
  final HttpClient Function() _clientFactory;

  @override
  Future<void> download(
    Uri url,
    String path, {
    required int offset,
    required int total,
    required void Function(int received) onProgress,
    required CancelToken cancel,
  }) async {
    if (cancel.isCancelled) throw const DownloadCancelled();
    final client = _clientFactory()
      ..connectionTimeout = const Duration(seconds: 30)
      ..userAgent = 'PengingatPribadi-model-download';
    IOSink? sink;
    StreamSubscription<List<int>>? sub;
    try {
      final request = await client.getUrl(url);
      if (offset > 0) {
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$offset-');
      }
      unawaited(
        cancel.whenCancelled.then((_) {
          request.abort(const DownloadCancelled());
          unawaited(sub?.cancel());
        }),
      );
      final response = await request.close();
      var received = offset;
      final file = File(path);
      if (response.statusCode == HttpStatus.requestedRangeNotSatisfiable &&
          offset >= total) {
        await response.drain<void>();
        onProgress(offset);
        return;
      }
      if (response.statusCode == HttpStatus.partialContent && offset > 0) {
        sink = file.openWrite(mode: FileMode.append);
      } else if (response.statusCode == HttpStatus.ok) {
        // Server tidak mendukung Range: mulai ulang dari awal.
        received = 0;
        sink = file.openWrite();
      } else {
        await response.drain<void>().catchError((Object _) {});
        throw DownloadFailed('server menjawab HTTP ${response.statusCode}');
      }
      onProgress(received);
      final done = Completer<void>();
      sub = response
          .timeout(
            stallTimeout,
            onTimeout: (s) {
              s.addError(const DownloadFailed('koneksi macet'));
              s.close();
            },
          )
          .listen(
            (chunk) {
              sink!.add(chunk);
              received += chunk.length;
              onProgress(received);
            },
            onError: (Object e) {
              if (!done.isCompleted) done.completeError(e);
            },
            onDone: () {
              if (!done.isCompleted) done.complete();
            },
            cancelOnError: true,
          );
      if (cancel.isCancelled) await sub.cancel();
      await Future.any([done.future, cancel.whenCancelled]);
      if (cancel.isCancelled) throw const DownloadCancelled();
      await sink.flush();
      if (received < total) {
        throw const DownloadFailed('koneksi terputus sebelum selesai');
      }
    } on DownloadCancelled {
      rethrow;
    } on DownloadFailed {
      if (cancel.isCancelled) throw const DownloadCancelled();
      rethrow;
    } on Object catch (e) {
      if (cancel.isCancelled) throw const DownloadCancelled();
      throw DownloadFailed(
        e is SocketException || e is HttpException || e is TimeoutException
            ? 'koneksi terputus'
            : '$e',
      );
    } finally {
      await sub?.cancel();
      await sink?.close().catchError((Object _) {});
      client.close(force: true);
    }
  }
}
