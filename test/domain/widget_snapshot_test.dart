import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/models.dart';
import 'package:jarvis/domain/widget_snapshot.dart';

Occurrence occ(
  String title,
  DateTime start, {
  DateTime? end,
  bool allDay = false,
  OccurrenceStatus status = OccurrenceStatus.aktif,
  Category category = Category.pribadi,
}) => Occurrence(
  id: title,
  eventId: title,
  originalStart: start,
  details: EventSpec(
    title: title,
    start: start,
    end: end,
    allDay: allDay,
    category: category,
  ),
  status: status,
);

void main() {
  final now = DateTime(2026, 12, 1, 10);

  test('hanya yang belum lewat, urut, seharian dulu, batas hari', () {
    final items = widgetItems([
      occ('Lewat', DateTime(2026, 12, 1, 8), end: DateTime(2026, 12, 1, 9)),
      occ(
        'Sedang berlangsung',
        DateTime(2026, 12, 1, 9, 30),
        end: DateTime(2026, 12, 1, 11),
      ),
      occ('Rapat', DateTime(2026, 12, 1, 13), category: Category.pekerjaan),
      occ('Libur', DateTime(2026, 12, 2), allDay: true),
      occ('Besok pagi', DateTime(2026, 12, 2, 7)),
      occ(
        'Selesai',
        DateTime(2026, 12, 1, 15),
        status: OccurrenceStatus.selesai,
      ),
      occ('Kemarin seharian', DateTime(2026, 11, 30), allDay: true),
      occ('Hari ini seharian', DateTime(2026, 12, 1), allDay: true),
      occ('Jauh', DateTime(2026, 12, 20, 8)),
    ], now);
    expect(items.map((i) => i['title']), [
      'Hari ini seharian',
      'Sedang berlangsung',
      'Rapat',
      'Libur',
      'Besok pagi',
    ]);
    expect(items[2]['category'], 'pekerjaan');
    expect(items[2]['categoryLabel'], 'Pekerjaan');
    expect(items[0]['allDay'], isTrue);
    expect(items[1]['end'], DateTime(2026, 12, 1, 11).millisecondsSinceEpoch);
  });

  test('JSON berisi versi dan dibatasi jumlahnya', () {
    final many = [
      for (var i = 0; i < 40; i++) occ('K$i', now.add(Duration(hours: i + 1))),
    ];
    final j = jsonDecode(widgetJson(many, now)) as Map<String, Object?>;
    expect(j['version'], 2);
    expect((j['items']! as List).length, 24);
  });

  test('warna kategori dari tampilan ikut ditulis', () {
    final items = widgetItems(
      [occ('Rakor', now.add(const Duration(hours: 1)))],
      now,
      colorOf: (c) => 0xFF112233,
    );
    expect(items.single['color'], 0xFF112233);
  });
}
