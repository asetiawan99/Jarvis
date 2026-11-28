import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:pdfrx/pdfrx.dart';

import '../../domain/import/document_ports.dart';
import '../../domain/import/layout_table.dart';

/// Pembaca PDF lokal memakai PDFium (pdfrx). Tidak ada unggahan; file
/// berpassword ditolak (PRD §13).
class PdfrxReader implements PdfReaderPort {
  const PdfrxReader();

  @override
  Future<PdfDocumentHandle> open(Uint8List bytes, {int maxPages = 50}) async {
    final PdfDocument doc;
    try {
      doc = await PdfDocument.openData(
        bytes,
        // Tidak pernah meminta kata sandi: PDF terenkripsi ditolak.
        passwordProvider: null,
        firstAttemptByEmptyPassword: true,
      );
    } on PdfPasswordException {
      throw const PdfOpenException(
        'PDF dilindungi kata sandi. Buka di aplikasi PDF, simpan tanpa kata '
        'sandi, lalu impor lagi.',
      );
    } on Object {
      throw const PdfOpenException('PDF rusak atau tidak bisa dibuka.');
    }
    final pages = <PdfPageContent>[];
    for (final page in doc.pages.take(maxPages)) {
      final raw = await page.loadText();
      final words = raw == null
          ? const <TextBox>[]
          : wordsFromChars(raw.fullText, [
              for (final r in raw.charRects)
                (left: r.left, top: r.top, right: r.right, bottom: r.bottom),
            ], pageHeight: page.height);
      pages.add(
        PdfPageContent(
          number: page.pageNumber,
          words: words,
          width: page.width,
          height: page.height,
        ),
      );
    }
    return _Handle(doc, pages);
  }
}

class _Handle implements PdfDocumentHandle {
  _Handle(this._doc, this.pages);

  final PdfDocument _doc;

  @override
  final List<PdfPageContent> pages;

  @override
  int get totalPages => _doc.pages.length;

  @override
  Future<Uint8List> renderPng(int pageNumber, {int width = 1600}) async {
    final page = _doc.pages[pageNumber - 1];
    final scale = width / page.width;
    final w = (page.width * scale).round();
    final h = (page.height * scale).round();
    final image = await page.render(
      fullWidth: w.toDouble(),
      fullHeight: h.toDouble(),
      width: w,
      height: h,
      backgroundColor: 0xffffffff,
    );
    if (image == null) throw const PdfOpenException('Halaman gagal digambar.');
    try {
      final converted = img.Image.fromBytes(
        width: image.width,
        height: image.height,
        bytes: image.pixels.buffer,
        order: img.ChannelOrder.bgra,
        numChannels: 4,
      );
      return img.encodePng(converted);
    } finally {
      image.dispose();
    }
  }

  @override
  Future<void> close() => _doc.dispose();
}
