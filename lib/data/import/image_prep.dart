import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Potongan gambar sebagai pecahan 0..1 dari lebar/tinggi.
class CropRect {
  const CropRect(this.left, this.top, this.right, this.bottom);

  static const CropRect full = CropRect(0, 0, 1, 1);

  final double left;
  final double top;
  final double right;
  final double bottom;
}

class ImagePrepException implements Exception {
  const ImagePrepException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Menyiapkan foto untuk OCR (PRD §13: koreksi rotasi/crop): orientasi EXIF
/// diterapkan, diputar kelipatan 90°, dipotong, diperkecil, jadi PNG.
/// Berjalan di isolate terpisah.
Future<Uint8List> prepareImageForOcr(
  Uint8List bytes, {
  int quarterTurns = 0,
  CropRect crop = CropRect.full,
  int maxSide = 2400,
}) => Isolate.run(() {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const ImagePrepException('Gambar tidak bisa dibaca.');
  }
  var image = img.bakeOrientation(decoded);
  final turns = quarterTurns % 4;
  if (turns != 0) image = img.copyRotate(image, angle: turns * 90);
  final x = (crop.left * image.width).round().clamp(0, image.width - 1);
  final y = (crop.top * image.height).round().clamp(0, image.height - 1);
  final w = ((crop.right - crop.left) * image.width).round().clamp(
    1,
    image.width - x,
  );
  final h = ((crop.bottom - crop.top) * image.height).round().clamp(
    1,
    image.height - y,
  );
  if (x != 0 || y != 0 || w != image.width || h != image.height) {
    image = img.copyCrop(image, x: x, y: y, width: w, height: h);
  }
  final longest = math.max(image.width, image.height);
  if (longest > maxSide) {
    image = longest == image.width
        ? img.copyResize(image, width: maxSide)
        : img.copyResize(image, height: maxSide);
  }
  // Abu-abu membantu Tesseract pada foto berwarna.
  image = img.grayscale(image);
  return img.encodePng(image);
});
