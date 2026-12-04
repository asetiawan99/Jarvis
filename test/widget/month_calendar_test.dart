import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/category_catalog.dart';
import 'package:jarvis/domain/models.dart';
import 'package:jarvis/presentation/components/month_calendar.dart';
import 'package:jarvis/presentation/theme/tokens.dart';

void main() {
  setUp(() => CategoryCatalog.current.replaceAll(defaultCategories));

  Future<void> pump(
    WidgetTester tester,
    Map<DateTime, List<Category>> markers,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MonthCalendar(
              month: DateTime(2026, 12),
              selected: DateTime(2026, 12, 4),
              today: DateTime(2026, 12, 4),
              markers: markers,
              onSelected: (_) {},
              onMonthChanged: (_) {},
            ),
          ),
        ),
      ),
    );
  }

  List<Color> dotColors(WidgetTester tester) => [
    for (final c in tester.widgetList<Container>(find.byType(Container)))
      if (c.constraints?.maxWidth == 6 &&
          c.decoration is BoxDecoration &&
          (c.decoration! as BoxDecoration).shape == BoxShape.circle)
        (c.decoration! as BoxDecoration).color!,
  ];

  testWidgets('satu titik per kegiatan, warna kategorinya', (tester) async {
    await pump(tester, {
      DateTime(2026, 12, 2): [
        Category.rapatKoordinasi,
        Category.bank,
        Category.pribadi,
      ],
    });
    expect(dotColors(tester), [
      CategoryStyle.of(Category.rapatKoordinasi).dot,
      CategoryStyle.of(Category.bank).dot,
      CategoryStyle.of(Category.pribadi).dot,
    ]);
    expect(find.text('+'), findsNothing);
  });

  testWidgets('dua kegiatan kategori sama = dua titik', (tester) async {
    await pump(tester, {
      DateTime(2026, 12, 12): [Category.pribadi, Category.pribadi],
    });
    expect(dotColors(tester), hasLength(2));
  });

  testWidgets('lebih dari 3 kegiatan: 3 titik lalu "+"', (tester) async {
    await pump(tester, {
      DateTime(2026, 12, 8): [
        Category.rapatTuTps,
        Category.rapatKoordinasi,
        Category.organisasi,
        Category.bank,
        Category.kuliah,
      ],
    });
    expect(dotColors(tester), hasLength(MonthCalendar.maxDots));
    expect(find.text('+'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp(r'^Selasa, 8 Desember 2026, 5 kegiatan')),
      findsOneWidget,
    );
  });
}
