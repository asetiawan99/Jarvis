import 'dart:convert';

import 'models.dart';

/// Isi widget layar utama "Berikutnya": kegiatan aktif yang belum lewat
/// dalam [days] hari ke depan, paling banyak [max]. Widget Android memilih
/// sendiri yang tampil berdasarkan jam saat itu, jadi daftar ini tetap
/// berguna walau aplikasi tidak dibuka beberapa jam.
List<Map<String, Object?>> widgetItems(
  Iterable<Occurrence> occurrences,
  DateTime now, {
  int days = 7,
  int max = 24,
  int? Function(Category)? colorOf,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final until = today.add(Duration(days: days + 1));
  final items =
      occurrences.where((o) {
        if (!o.isActive) return false;
        if (o.start.isAfter(until)) return false;
        if (o.allDay) {
          final d = DateTime(o.start.year, o.start.month, o.start.day);
          return !d.isBefore(today);
        }
        final end = o.end ?? o.start;
        return !end.isBefore(now);
      }).toList()..sort((a, b) {
        final c = a.start.compareTo(b.start);
        if (c != 0) return c;
        // Tanpa jam dulu pada tanggal yang sama.
        return (a.allDay ? 0 : 1) - (b.allDay ? 0 : 1);
      });
  return [
    for (final o in items.take(max))
      {
        'title': o.title,
        // Waktu lokal (dinding) dalam milidetik epoch perangkat.
        'start': o.start.millisecondsSinceEpoch,
        'end': o.end?.millisecondsSinceEpoch,
        'allDay': o.allDay,
        'category': o.category.name,
        'categoryLabel': o.category.label,
        'color': colorOf?.call(o.category),
      },
  ];
}

String widgetJson(
  Iterable<Occurrence> occurrences,
  DateTime now, {
  int? Function(Category)? colorOf,
}) => jsonEncode({
  'version': 2,
  'generatedAt': now.millisecondsSinceEpoch,
  'items': widgetItems(occurrences, now, colorOf: colorOf),
});

/// Tujuan isi widget (file + pemberitahuan ke Android).
abstract interface class AgendaWidgetSink {
  Future<void> publish(List<Occurrence> occurrences, DateTime now);
}
