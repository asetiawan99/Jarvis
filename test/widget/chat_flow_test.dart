import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/models.dart';

import '../helpers.dart';

void main() {
  Future<int> countTomorrow(dynamic services, String title) async {
    final list = await (services.repository).occurrencesBetween(
      DateTime(2026, 11, 28),
      DateTime(2026, 11, 29),
    ) as List<Occurrence>;
    return list.where((o) => o.title == title).length;
  }

  Future<void> openChatAndSend(WidgetTester tester, String text) async {
    await tester.tap(find.byKey(const Key('chat-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('chat-input')), text);
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    expect(find.text('Memproses…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  testWidgets('"jam 8" ditanyakan, draf baru tersimpan setelah Simpan', (
    tester,
  ) async {
    final s = await pumpApp(tester);
    await openChatAndSend(tester, 'Besok jam 8 ingatkan inspeksi SP 21');

    expect(find.text('Jam 8 pagi atau malam?'), findsOneWidget);
    expect(await countTomorrow(s, 'Inspeksi SP 21'), 0);

    await tester.tap(find.byKey(const Key('reply-Pagi (08.00)')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(find.text('Draf · Belum disimpan'), findsOneWidget);
    expect(find.text('Sabtu, 28 November 2026'), findsOneWidget);
    expect(find.textContaining('08.00 WITA · Tidak berulang'), findsOneWidget);
    expect(
      await countTomorrow(s, 'Inspeksi SP 21'),
      0,
      reason: 'tidak ada data baru sebelum konfirmasi (AC-05)',
    );

    await scrollTo(tester, find.text('Simpan'));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Tersimpan'), findsOneWidget);
    expect(
      find.textContaining('Tersimpan di agenda: Inspeksi SP 21'),
      findsOneWidget,
    );
    expect(await countTomorrow(s, 'Inspeksi SP 21'), 1);
  });

  testWidgets('keluar dengan draf belum disimpan meminta konfirmasi', (
    tester,
  ) async {
    final s = await pumpApp(tester);
    await openChatAndSend(tester, 'besok jam 9 pagi rapat tim');
    expect(find.text('Draf · Belum disimpan'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Tinggalkan draf?'), findsOneWidget);
    await tester.tap(find.text('Tetap di sini'));
    await tester.pumpAndSettle();
    expect(find.text('Jadwalmu, lewat percakapan'), findsOneWidget);

    await scrollTo(tester, find.text('Batalkan draf'));
    await tester.tap(find.text('Batalkan draf'));
    await tester.pumpAndSettle();
    expect(find.text('Dibatalkan'), findsOneWidget);
    expect(await countTomorrow(s, 'Rapat tim'), 0);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Halo, Andi'), findsOneWidget);
  });

  testWidgets('proses bisa dibatalkan', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('chat-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('chat-input')),
      'besok jam 9 pagi olahraga',
    );
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('chat-cancel')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('Proses dibatalkan.'), findsOneWidget);
    expect(find.text('Draf · Belum disimpan'), findsNothing);
  });

  testWidgets('"Agenda besok" menampilkan daftar tanpa konfirmasi', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('chat-fab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick-tomorrow')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('kegiatan pada Besok, Sabtu, 28 November 2026'),
      findsOneWidget,
    );
    expect(find.text('Shift pagi'), findsOneWidget);
  });
}
