import 'dart:typed_data';

import '../import_models.dart';

/// Jenis file yang dikenali dari isinya (bukan hanya dari nama).
enum DetectedKind { xlsx, csv, ics, pdf, image, unknown }

/// Hasil pemeriksaan awal file sebelum dibaca (PRD §13).
class FileCheckResult {
  const FileCheckResult.accept(this.format) : kind = null, rejection = null;

  const FileCheckResult.reject(this.rejection, {this.kind}) : format = null;

  final ImportFormat? format;
  final DetectedKind? kind;

  /// Alasan penolakan beserta saran (konversi/ekspor).
  final String? rejection;

  bool get accepted => format != null;
}

bool _startsWith(Uint8List b, List<int> sig) {
  if (b.length < sig.length) return false;
  for (var i = 0; i < sig.length; i++) {
    if (b[i] != sig[i]) return false;
  }
  return true;
}

bool _containsAscii(Uint8List b, String text, {int limit = 4096}) {
  final n = b.length < limit ? b.length : limit;
  final pattern = text.codeUnits;
  outer:
  for (var i = 0; i + pattern.length <= n; i++) {
    for (var j = 0; j < pattern.length; j++) {
      if (b[i + j] != pattern[j]) continue outer;
    }
    return true;
  }
  return false;
}

String _ext(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

/// Memeriksa ukuran, format, dan file yang tidak didukung.
/// [pdfAndImages] diaktifkan di Tahap C-2.
FileCheckResult checkImportFile(
  String fileName,
  Uint8List bytes, {
  bool pdfAndImages = false,
}) {
  final ext = _ext(fileName);
  const maxBytes = ImportLimits.maxFileMb * 1024 * 1024;
  if (bytes.length > maxBytes) {
    return const FileCheckResult.reject(
      'File lebih dari ${ImportLimits.maxFileMb} MB. Pisahkan file atau '
      'ekspor bagian yang diperlukan saja.',
    );
  }
  if (bytes.isEmpty) {
    return const FileCheckResult.reject('File kosong.');
  }

  // Dokumen Office lama (XLS) dan Office terenkripsi memakai wadah OLE.
  if (_startsWith(bytes, const [
    0xD0,
    0xCF,
    0x11,
    0xE0,
    0xA1,
    0xB1,
    0x1A,
    0xE1,
  ])) {
    final utf16 = String.fromCharCodes(
      bytes.sublist(0, bytes.length < 65536 ? bytes.length : 65536),
    );
    if (utf16.contains('E\x00n\x00c\x00r\x00y\x00p\x00t\x00e\x00d\x00P')) {
      return const FileCheckResult.reject(
        'File dilindungi kata sandi. Buka di Excel, hapus kata sandinya, '
        'lalu simpan sebagai .xlsx.',
      );
    }
    return const FileCheckResult.reject(
      'Format XLS lama belum didukung. Buka di Excel atau Google Sheets lalu '
      'simpan sebagai .xlsx atau .csv.',
    );
  }

  // ZIP: XLSX (atau XLSM yang ditolak).
  if (_startsWith(bytes, const [0x50, 0x4B, 0x03, 0x04])) {
    if (ext == 'xlsm' ||
        _containsAscii(bytes, 'vbaProject', limit: bytes.length)) {
      return const FileCheckResult.reject(
        'File berisi makro (XLSM). Makro tidak pernah dijalankan; simpan ulang '
        'sebagai .xlsx tanpa makro.',
      );
    }
    if (ext == 'xlsx' ||
        _containsAscii(bytes, 'xl/workbook.xml', limit: bytes.length)) {
      return const FileCheckResult.accept(ImportFormat.xlsx);
    }
    return const FileCheckResult.reject(
      'Arsip ZIP ini bukan file Excel (.xlsx).',
    );
  }

  if (_startsWith(bytes, const [0x25, 0x50, 0x44, 0x46])) {
    return pdfAndImages
        ? const FileCheckResult.accept(ImportFormat.pdfText)
        : const FileCheckResult.reject(
            'Dukungan PDF menyusul di Tahap C-2. Untuk sekarang ekspor '
            'jadwal ke .xlsx, .csv, atau .ics.',
            kind: DetectedKind.pdf,
          );
  }
  final isJpeg = _startsWith(bytes, const [0xFF, 0xD8, 0xFF]);
  final isPng = _startsWith(bytes, const [0x89, 0x50, 0x4E, 0x47]);
  if (isJpeg || isPng) {
    return pdfAndImages
        ? const FileCheckResult.accept(ImportFormat.image)
        : const FileCheckResult.reject(
            'Dukungan foto (JPG/PNG) menyusul di Tahap C-2.',
            kind: DetectedKind.image,
          );
  }
  if (ext == 'heic' ||
      ext == 'heif' ||
      (bytes.length > 12 && _containsAscii(bytes.sublist(4, 12), 'ftyphei'))) {
    return const FileCheckResult.reject(
      'Format HEIC belum didukung. Ubah foto ke JPG terlebih dahulu.',
    );
  }

  // Teks: ICS atau CSV.
  if (_containsAscii(bytes, 'BEGIN:VCALENDAR', limit: 2048)) {
    return const FileCheckResult.accept(ImportFormat.ics);
  }
  if (ext == 'ics') {
    return const FileCheckResult.reject(
      'File .ics ini tidak berisi kalender (BEGIN:VCALENDAR tidak ditemukan).',
    );
  }
  if (ext == 'csv' || ext == 'txt' || ext == 'tsv') {
    return const FileCheckResult.accept(ImportFormat.csv);
  }
  return const FileCheckResult.reject(
    'Format file tidak dikenali. Gunakan .xlsx, .csv, atau .ics.',
  );
}
