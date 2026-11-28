import '../clock.dart';
import '../import_models.dart';
import '../models.dart';
import '../roster.dart' show normalizeTitle;

bool sameSpec(EventSpec a, EventSpec b) =>
    normalizeTitle(a.title) == normalizeTitle(b.title) &&
    a.allDay == b.allDay &&
    (a.allDay
        ? isSameDay(a.start, b.start)
        : a.start == b.start && a.end == b.end) &&
    a.repeat == b.repeat;

/// Hasil klasifikasi kandidat terhadap data yang sudah ada (PRD §14).
class Classification {
  const Classification({required this.candidates, required this.missing});

  final List<ImportCandidate> candidates;

  /// Catatan kelompok lama yang tidak ada lagi di file baru.
  final List<ImportRecord> missing;
}

/// Menandai duplikat, perubahan, dan kegiatan yang hilang dari sumber.
///
/// - Persamaan judul saja tidak cukup: duplikat bila judul ternormalisasi
///   DAN waktunya sama dengan kegiatan aktif yang sudah ada.
/// - Saat memperbarui kelompok ([previous] diisi), kunci sumber yang sama
///   dibandingkan isinya: sama → "Tidak berubah", beda → "Berubah" beserta
///   isi lama untuk ditampilkan. Kegiatan yang sudah diedit pengguna
///   ditandai agar tidak ditimpa tanpa pilihan.
/// - Duplikat samar tidak pernah digabung otomatis.
Classification classifyCandidates(
  List<ImportCandidate> candidates, {
  required List<Occurrence> existing,
  List<ImportRecord> previous = const [],
}) {
  final byKey = {for (final r in previous) r.sourceKey: r};
  final previousEventIds = {for (final r in previous) r.eventId};
  final active = existing.where((o) => o.isActive).toList();
  final result = <ImportCandidate>[];
  final seenKeys = <String>{};
  for (final c in candidates) {
    seenKeys.add(c.sourceKey);
    if (c.blocked) {
      result.add(c);
      continue;
    }
    final prev = byKey[c.sourceKey];
    if (prev != null && prev.active) {
      if (sameSpec(prev.spec, c.spec) && !prev.editedLocally) {
        result.add(c.copyWith(status: CandidateStatus.sama));
      } else if (sameSpec(prev.spec, c.spec)) {
        result.add(
          c.copyWith(
            status: CandidateStatus.sama,
            editedLocally: true,
            problem:
                'Sudah Anda ubah setelah diimpor; versi Anda dipertahankan.',
          ),
        );
      } else {
        result.add(
          c.copyWith(
            status: CandidateStatus.berubah,
            previous: prev.spec,
            editedLocally: prev.editedLocally,
            problem: prev.editedLocally
                ? 'Kegiatan ini sudah Anda ubah setelah diimpor. Centang bila '
                      'ingin menggantinya dengan versi file.'
                : null,
          ),
        );
      }
      continue;
    }
    final dup = active.any(
      (o) =>
          !previousEventIds.contains(o.eventId) &&
          normalizeTitle(o.title) == normalizeTitle(c.spec.title) &&
          o.allDay == c.spec.allDay &&
          (c.spec.allDay
              ? isSameDay(o.start, c.spec.start)
              : o.start == c.spec.start),
    );
    result.add(
      dup
          ? c.copyWith(
              status: CandidateStatus.mungkinDuplikat,
              problem: 'Sudah ada kegiatan dengan judul dan waktu yang sama.',
            )
          : c,
    );
  }
  final missing = [
    for (final r in previous)
      if (r.active && !seenKeys.contains(r.sourceKey)) r,
  ];
  return Classification(candidates: result, missing: missing);
}
