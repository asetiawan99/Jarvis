/// Judul ternormalisasi untuk perbandingan duplikat (PRD §14).
String normalizeTitle(String title) =>
    title.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
