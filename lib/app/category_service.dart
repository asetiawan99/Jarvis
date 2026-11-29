import '../domain/agenda_repository.dart';
import '../domain/category_catalog.dart';
import '../domain/models.dart';

/// Mengubah kategori di penyimpanan lalu memperbarui [CategoryCatalog]
/// yang dipakai tampilan, chat, impor, dan widget.
class CategoryService {
  CategoryService(this.repository, [CategoryCatalog? catalog])
    : catalog = catalog ?? CategoryCatalog.current;

  final AgendaRepository repository;
  final CategoryCatalog catalog;

  /// Memuat kategori tersimpan ke katalog (saat aplikasi dibuka, setelah
  /// pemulihan cadangan, dan di tugas latar).
  Future<void> load() async =>
      catalog.replaceAll(await repository.categories());

  /// ID baru dari nama: huruf kecil + garis bawah, unik terhadap yang ada.
  String newIdFor(String label) {
    var base = label
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    if (base.isEmpty) base = 'kategori';
    var id = base;
    var n = 2;
    final taken = {for (final c in catalog.items) c.id};
    while (taken.contains(id)) {
      id = '${base}_${n++}';
    }
    return id;
  }

  /// Pesan kesalahan bila [label] tidak boleh dipakai; null bila boleh.
  String? validateLabel(String label, {String? exceptId}) {
    final l = label.trim();
    if (l.isEmpty) return 'Nama kategori wajib diisi.';
    if (l.length > 40) return 'Nama kategori maksimal 40 huruf.';
    final clash = catalog.items.any(
      (c) => c.id != exceptId && c.label.toLowerCase() == l.toLowerCase(),
    );
    if (clash) return 'Sudah ada kategori bernama "$l".';
    return null;
  }

  Future<CategoryInfo> add({
    required String label,
    required int color,
    required String icon,
    List<String> keywords = const [],
    AlertType alert = AlertType.notification,
  }) async {
    final info = CategoryInfo(
      id: newIdFor(label),
      label: label.trim(),
      color: color,
      icon: icon,
      keywords: keywords,
      alert: alert,
      sort: catalog.items.isEmpty ? 0 : catalog.items.last.sort + 1,
    );
    await repository.saveCategory(info);
    await load();
    return info;
  }

  Future<void> update(CategoryInfo info) async {
    await repository.saveCategory(info.copyWith(label: info.label.trim()));
    await load();
  }

  Future<void> reorder(List<String> ids) async {
    await repository.reorderCategories(ids);
    await load();
  }

  Future<int> countInCategory(String id) => repository.countInCategory(id);

  /// Menghapus kategori dan memindahkan kegiatannya ke [moveTo]. Kategori
  /// terakhir tidak boleh dihapus.
  Future<int> delete(String id, {required Category moveTo}) async {
    if (catalog.items.length <= 1) {
      throw StateError('Minimal harus ada satu kategori.');
    }
    final moved = await repository.deleteCategory(id, moveTo: moveTo);
    await load();
    return moved;
  }
}

/// Mengurai teks kata kunci yang diketik pengguna ("bank, setor, transfer").
List<String> parseKeywords(String text) => [
  for (final k in text.split(','))
    if (k.trim().isNotEmpty) k.trim().toLowerCase(),
];
