import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/category_catalog.dart';
import 'package:jarvis/domain/models.dart';

import '../helpers.dart';

Future<void> openCategories(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('dock-Pengaturan')));
  await tester.pumpAndSettle();
  await scrollTo(tester, find.byKey(const Key('settings-categories')));
  await tester.tap(find.byKey(const Key('settings-categories')));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => CategoryCatalog.current.replaceAll(defaultCategories));

  testWidgets('Pengaturan → Kategori menampilkan 9 kategori bawaan', (
    tester,
  ) async {
    await pumpApp(tester);
    await openCategories(tester);
    expect(find.text('Kategori'), findsWidgets);
    expect(find.text('Pribadi'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Bank'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Bank'), findsOneWidget);
  });

  testWidgets('tambah kategori: nama wajib, lalu muncul di formulir', (
    tester,
  ) async {
    final s = await pumpApp(tester);
    await openCategories(tester);
    await tester.tap(find.byKey(const Key('category-add')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('category-save')));
    await tester.pumpAndSettle();
    expect(find.text('Nama kategori wajib diisi.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('category-name')), 'Bank');
    await tester.tap(find.byKey(const Key('category-save')));
    await tester.pumpAndSettle();
    expect(find.text('Sudah ada kategori bernama "Bank".'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('category-name')), 'Arisan');
    await tester.enterText(
      find.byKey(const Key('category-keywords')),
      'kocok, iuran',
    );
    await tester.tap(find.byKey(const Key('category-color-9')));
    await tester.tap(find.byKey(const Key('category-save')));
    await tester.pumpAndSettle();

    final saved = (await s.repository.categories()).last;
    expect(saved.label, 'Arisan');
    expect(saved.id, 'arisan');
    expect(saved.color, 9);
    expect(saved.keywords, ['kocok', 'iuran']);
    expect(
      CategoryCatalog.current.match('kocok arisan minggu'),
      saved.category,
    );
  });

  testWidgets('ubah nama kategori ikut tampil di agenda', (tester) async {
    final s = await pumpApp(tester);
    await openCategories(tester);
    await tester.tap(find.byKey(const Key('category-pekerjaan')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('category-name')), 'Kantor');
    await tester.tap(find.byKey(const Key('category-save')));
    await tester.pumpAndSettle();
    expect(Category.pekerjaan.label, 'Kantor');
    expect(
      (await s.repository.categories())
          .firstWhere((c) => c.id == 'pekerjaan')
          .label,
      'Kantor',
    );
  });

  testWidgets('hapus kategori yang dipakai: kegiatan dipindah', (tester) async {
    final s = await pumpApp(tester);
    final before = await s.repository.countInCategory('pekerjaan');
    expect(before, greaterThan(0));
    await openCategories(tester);
    await tester.tap(find.byKey(const Key('category-pekerjaan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('category-delete')));
    await tester.pumpAndSettle();
    expect(find.textContaining('$before kegiatan memakai'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await tester.pumpAndSettle();
    expect(await s.repository.countInCategory('pekerjaan'), 0);
    expect(
      await s.repository.countInCategory('pribadi'),
      greaterThanOrEqualTo(before),
    );
    expect(CategoryCatalog.current.contains(Category.pekerjaan), isFalse);
    expect(find.textContaining('dipindah ke Pribadi'), findsOneWidget);
  });
}
