import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/category_catalog.dart';
import 'package:jarvis/domain/models.dart';

void main() {
  final catalog = CategoryCatalog();

  test('kata kunci spesifik mengalahkan yang umum', () {
    expect(catalog.match('besok rapat jam 9'), Category.pekerjaan);
    expect(
      catalog.match('besok rapat koordinasi jam 9'),
      Category.rapatKoordinasi,
    );
    expect(catalog.match('bsk rakor jm 9'), Category.rapatKoordinasi);
    expect(catalog.match('rapat panitia event jumat'), Category.rapatEvent);
    expect(catalog.match('rapat TU senin pagi'), Category.rapatTuTps);
    expect(catalog.match('rapat tps'), Category.rapatTuTps);
    expect(catalog.match('agenda yayasan besok'), Category.agendaYayasan);
    expect(catalog.match('rapat pengurus yayasan'), Category.agendaYayasan);
    expect(catalog.match('setor ke bank tgl 5'), Category.bank);
    expect(catalog.match('kumpul komunitas sabtu'), Category.organisasi);
  });

  test('kata kunci pendek harus utuh', () {
    expect(catalog.match('kumpul tugas basis data'), Category.kuliah);
    expect(catalog.match('beli tuna'), isNull);
  });

  test('nama kategori yang diubah pengguna ikut dipakai', () {
    final c = CategoryCatalog([
      ...defaultCategories,
      const CategoryInfo(
        id: 'arisan',
        label: 'Arisan',
        color: 9,
        icon: 'payments',
        keywords: ['kocok'],
        sort: 9,
      ),
    ]);
    expect(c.match('arisan RT minggu'), const Category('arisan'));
    expect(c.match('kocok arisan'), const Category('arisan'));
    expect(c.byLabel('rapat tu/tps'), Category.rapatTuTps);
  });

  test('kategori tak dikenal tetap punya nama tampil', () {
    final info = catalog.infoOf(const Category('lama_sekali'));
    expect(info.label, 'Lama Sekali');
    expect(info.color, -1);
  });

  test('JSON bolak-balik', () {
    final info = defaultCategories[8];
    expect(CategoryInfo.fromJson(info.toJson()), info);
  });
}
