import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/import/document_ports.dart';
import '../domain/import/hocr.dart';
import '../domain/import/layout_table.dart';

/// OCR lokal dengan Tesseract (Tesseract4Android lewat plugin
/// tesseract_ocr). Sepenuhnya di perangkat; tidak ada izin internet dan
/// tidak ada metrik yang dikirim (PRD §16, AC-09).
///
/// Data bahasa (`ind`, `eng`, tessdata_fast, Apache-2.0) dibawa di aset
/// aplikasi dan disalin sekali ke penyimpanan internal.
class TesseractOcrEngine implements OcrEngine {
  TesseractOcrEngine({this.languages = 'ind+eng'});

  final String languages;

  static const MethodChannel _channel = MethodChannel('tesseract_ocr');
  static const List<String> _files = ['ind.traineddata', 'eng.traineddata'];
  String? _dataDir;

  Future<String> _ensureData() async {
    final cached = _dataDir;
    if (cached != null) return cached;
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/tessdata');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    for (final f in _files) {
      final out = File('${dir.path}/$f');
      final asset = await rootBundle.load('assets/tessdata/$f');
      if (!out.existsSync() || out.lengthSync() != asset.lengthInBytes) {
        await out.writeAsBytes(asset.buffer.asUint8List(), flush: true);
      }
    }
    return _dataDir = base.path;
  }

  @override
  Future<List<TextBox>> recognize(Uint8List png) async {
    final dataDir = await _ensureData();
    final tmp = await getTemporaryDirectory();
    final file = File(
      '${tmp.path}/ocr_${DateTime.now().microsecondsSinceEpoch}'
      '_${Random().nextInt(1 << 20)}.png',
    );
    try {
      await file.writeAsBytes(png, flush: true);
      final hocr = await _channel.invokeMethod<String>('extractHocr', {
        'imagePath': file.path,
        'tessData': dataDir,
        'language': languages,
      });
      return parseHocrWords(hocr ?? '');
    } on PlatformException catch (e) {
      throw OcrException('OCR gagal: ${e.message ?? e.code}');
    } finally {
      // File sementara OCR selalu dibersihkan (PRD §16).
      if (file.existsSync()) file.deleteSync();
    }
  }
}
