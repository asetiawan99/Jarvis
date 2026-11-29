/// Katalog model Qwen lokal (PRD §12). Setiap entri menunjuk satu file GGUF
/// pada revisi Hugging Face yang dikunci; ukuran dan SHA-256 diambil dari
/// metadata LFS revisi itu dan dicek ulang setelah diunduh.
///
/// Diverifikasi 29 November 2026: sumber, revisi, ukuran, SHA-256, lisensi
/// (Apache-2.0 pada model asal Qwen), dan kepala GGUF (v3, arsitektur
/// `qwen3`, file_type 15 = Q4_K_M) yang didukung runtime llama.cpp.
library;

enum ModelTier {
  ringan('Ringan'),
  menengah('Menengah'),
  lanjutan('Lanjutan');

  const ModelTier(this.label);
  final String label;
}

class ModelSpec {
  const ModelSpec({
    required this.id,
    required this.tier,
    required this.name,
    required this.quantization,
    required this.repo,
    required this.revision,
    required this.fileName,
    required this.sizeBytes,
    required this.sha256,
    required this.license,
    required this.upstream,
    this.recommended = false,
    this.experimental = false,
    this.verified = true,
    this.note = '',
  });

  /// Kunci stabil untuk pilihan model aktif yang disimpan di perangkat.
  final String id;
  final ModelTier tier;
  final String name;
  final String quantization;

  /// Repo Hugging Face penyedia file GGUF.
  final String repo;

  /// Commit repo yang dikunci (file tidak berubah walau repo diperbarui).
  final String revision;
  final String fileName;

  /// Ukuran pasti file (byte).
  final int sizeBytes;
  final String sha256;
  final String license;

  /// Model asal (pemilik bobot).
  final String upstream;

  /// Rekomendasi awal untuk Galaxy A26 RAM 8 GB.
  final bool recommended;

  /// Belum lulus uji pada perangkat target.
  final bool experimental;

  /// False = belum terverifikasi: tampil "Belum tersedia", unduhan mati.
  final bool verified;
  final String note;

  Uri get downloadUrl =>
      Uri.parse('https://huggingface.co/$repo/resolve/$revision/$fileName');

  Uri get pageUrl => Uri.parse('https://huggingface.co/$repo');
}

const modelCatalog = <ModelSpec>[
  ModelSpec(
    id: 'qwen3-0.6b-q4km',
    tier: ModelTier.ringan,
    name: 'Qwen3-0.6B',
    quantization: 'GGUF 4-bit (Q4_K_M)',
    repo: 'lmstudio-community/Qwen3-0.6B-GGUF',
    revision: '3334d820ab76652cf6e242d7c6302b10f0951f23',
    fileName: 'Qwen3-0.6B-Q4_K_M.gguf',
    sizeBytes: 484219808,
    sha256: 'cd47557a67d7e8f2891d98b5e1dbf2988544569fdf4f1bdb30e92b71aa61b548',
    license: 'Apache-2.0',
    upstream: 'Qwen/Qwen3-0.6B',
    recommended: true,
    note: 'Rekomendasi awal untuk Galaxy A26 RAM 8 GB.',
  ),
  ModelSpec(
    id: 'qwen3-1.7b-q4km',
    tier: ModelTier.menengah,
    name: 'Qwen3-1.7B',
    quantization: 'GGUF 4-bit (Q4_K_M)',
    repo: 'ggml-org/Qwen3-1.7B-GGUF',
    revision: 'daeb8e2d528a760970442092f6bf1e55c3b659eb',
    fileName: 'Qwen3-1.7B-Q4_K_M.gguf',
    sizeBytes: 1282439264,
    sha256: 'd2387ca2dbfee2ffabce7120d3770dadca0b293052bc2f0e138fdc940d9bc7b5',
    license: 'Apache-2.0',
    upstream: 'Qwen/Qwen3-1.7B',
    note: 'Lebih akurat, lebih lambat dan memakai RAM lebih banyak.',
  ),
  ModelSpec(
    id: 'qwen3-4b-instruct-2507-q4km',
    tier: ModelTier.lanjutan,
    name: 'Qwen3-4B-Instruct-2507',
    quantization: 'GGUF 4-bit (Q4_K_M)',
    repo: 'lmstudio-community/Qwen3-4B-Instruct-2507-GGUF',
    revision: '4edb920b6f14e3b9284d4502a6485103d72cde05',
    fileName: 'Qwen3-4B-Instruct-2507-Q4_K_M.gguf',
    sizeBytes: 2497280448,
    sha256: '8cdb57cbb880d313736a9bc4e3d3d2485f145b5e19cf33783746e753e82641fc',
    license: 'Apache-2.0',
    upstream: 'Qwen/Qwen3-4B-Instruct-2507',
    experimental: true,
    note: 'Eksperimental sampai lulus uji di perangkat target.',
  ),
];

ModelSpec? modelById(String? id) {
  for (final m in modelCatalog) {
    if (m.id == id) return m;
  }
  return null;
}

/// "484 MB", "1,28 GB" (basis 1000, seperti ukuran unduhan umumnya).
String formatBytes(int bytes) {
  if (bytes >= 1000000000) {
    return '${(bytes / 1e9).toStringAsFixed(2).replaceAll('.', ',')} GB';
  }
  if (bytes >= 1000000) return '${(bytes / 1e6).round()} MB';
  if (bytes >= 1000) return '${(bytes / 1e3).round()} KB';
  return '$bytes B';
}
