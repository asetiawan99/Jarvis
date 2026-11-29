import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/models.dart';
import '../domain/widget_snapshot.dart';
import '../presentation/theme/tokens.dart';

/// Menulis isi widget "Berikutnya" ke file internal aplikasi lalu meminta
/// Android memperbarui widget. Bisa dipanggil dari tugas latar: bila kanal
/// tidak tersedia, widget tetap membaca file pada pembaruan berikutnya.
class HomeWidgetSink implements AgendaWidgetSink {
  const HomeWidgetSink();

  static const fileName = 'widget_agenda.json';
  static const _channel = MethodChannel('com.antech.ritme/device');

  @override
  Future<void> publish(List<Occurrence> occurrences, DateTime now) async {
    final dir = await getApplicationSupportDirectory();
    final file = File('${dir.path}/$fileName');
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(
      widgetJson(
        occurrences,
        now,
        // Warna teks kategori (ARGB, gelap agar terbaca di latar widget).
        colorOf: (c) => CategoryStyle.of(c).foreground.toARGB32(),
      ),
      flush: true,
    );
    await tmp.rename(file.path);
    try {
      await _channel.invokeMethod<void>('updateAgendaWidget');
    } on MissingPluginException {
      // Tugas latar tanpa activity.
    } on PlatformException {
      // Widget belum dipasang atau sistem menolak; tidak fatal.
    }
  }
}
