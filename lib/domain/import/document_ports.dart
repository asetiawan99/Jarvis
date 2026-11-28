import 'dart:typed_data';

import 'layout_table.dart';

/// Satu halaman PDF: teks berposisi (PDF teks) atau kosong (hasil scan).
class PdfPageContent {
  const PdfPageContent({
    required this.number,
    required this.words,
    required this.width,
    required this.height,
  });

  /// Nomor halaman (mulai 1).
  final int number;
  final List<TextBox> words;
  final double width;
  final double height;

  /// Halaman tanpa lapisan teks (gambar hasil scan) perlu OCR.
  bool get isScan => words.fold<int>(0, (n, w) => n + w.text.trim().length) < 8;
}

/// Dokumen PDF yang sedang dibuka; ditutup setelah sesi impor selesai.
abstract interface class PdfDocumentHandle {
  int get totalPages;

  /// Halaman yang dibaca (maksimal batas per sesi, mis. 50).
  List<PdfPageContent> get pages;

  /// Gambar halaman (PNG) untuk sumber berdampingan dan OCR.
  Future<Uint8List> renderPng(int pageNumber, {int width = 1600});

  Future<void> close();
}

class PdfOpenException implements Exception {
  const PdfOpenException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class PdfReaderPort {
  /// Melempar [PdfOpenException] untuk PDF berpassword/rusak.
  Future<PdfDocumentHandle> open(Uint8List bytes, {int maxPages = 50});
}

/// OCR lokal: gambar PNG → kata berposisi (piksel gambar).
abstract interface class OcrEngine {
  Future<List<TextBox>> recognize(Uint8List png);
}

class OcrException implements Exception {
  const OcrException(this.message);

  final String message;

  @override
  String toString() => message;
}
