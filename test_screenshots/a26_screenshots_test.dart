// Menghasilkan screenshot 12 layar pada ukuran Galaxy A26 (1080 × 2340 px).
//
// Jalankan:
//   flutter test test_screenshots --update-goldens
//
// Hasil: docs/screenshots/*.png. Ini render widget test (bukan HP/emulator),
// dengan jam tetap Jumat 27 November 2026 07.00 dan DATA CONTOH di memori.
// Layar Kesiapan memakai penjadwal palsu (bukan status izin HP sungguhan).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/app/simulation.dart';

import '../test/helpers.dart';

Future<void> _loadFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? 'C:/flutter';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$dir/$name').readAsBytes());

  final roboto = FontLoader('Roboto');
  for (final f in [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
    'roboto-black.ttf',
  ]) {
    roboto.addFont(read(f));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(read('materialicons-regular.otf'));
  await icons.load();
}

Future<void> shot(WidgetTester tester, String name) async {
  await tester.pumpAndSettle();
  await expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('../docs/screenshots/$name.png'),
  );
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('01 Beranda', (tester) async {
    await pumpApp(tester);
    await shot(tester, '01-beranda');
  });

  testWidgets('02 Chat dengan klarifikasi dan draf', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('chat-fab')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('chat-input')),
      'Besok jam 8 ingatkan inspeksi SP 21',
    );
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await shot(tester, '02a-chat-klarifikasi');
    await tester.tap(find.byKey(const Key('reply-Pagi (08.00)')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await shot(tester, '02b-chat-draf');
  });

  testWidgets('03 Agenda', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await shot(tester, '03-agenda');
  });

  testWidgets('04 Detail', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Inspeksi SP 21'));
    await shot(tester, '04-detail');
  });

  testWidgets('05 Tambah kegiatan', (tester) async {
    await pumpApp(tester);
    await scrollTo(tester, find.byKey(const Key('home-add')));
    await tester.tap(find.byKey(const Key('home-add')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('form-title')), 'Servis motor');
    FocusManager.instance.primaryFocus?.unfocus();
    await shot(tester, '05-form');
  });

  testWidgets('06 Pengaturan', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Pengaturan')));
    await shot(tester, '06-pengaturan');
  });

  testWidgets('07-10 Impor', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-import')));
    await shot(tester, '07-impor-pilih');

    await tester.tap(find.byKey(const Key('import-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-sample-file')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('import-name')));
    await tester.tap(find.byKey(const Key('import-name')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Andi').last);
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('import-preset-use')));
    await tester.tap(find.byKey(const Key('import-preset-use')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('preset-contoh')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await scrollTo(tester, find.byKey(const Key('import-code-X')), delta: -300);
    await shot(tester, '08a-impor-pemetaan');

    await scrollTo(tester, find.byKey(const Key('import-next')));
    await tester.tap(find.byKey(const Key('import-next')));
    await tester.pumpAndSettle();
    await shot(tester, '08-impor-periksa');

    await tester.tap(find.byKey(const Key('import-commit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await shot(tester, '09-impor-hasil');

    await tester.tap(find.byKey(const Key('result-open-batch')));
    await shot(tester, '10-kelompok-impor');
  });

  testWidgets('11 Model lokal', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Pengaturan')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('settings-model')));
    await tester.tap(find.byKey(const Key('settings-model')));
    await shot(tester, '11-model-lokal');
  });

  testWidgets('12 Kesiapan pengingat', (tester) async {
    // Status dari penjadwal palsu: notifikasi diizinkan, alarm presisi belum.
    final (services, _, _) = await createReminderServices(exact: false);
    await pumpApp(tester, services: services);
    await tester.tap(find.byKey(const Key('dock-Pengaturan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings-readiness')));
    await shot(tester, '12-kesiapan-pengingat');
  });

  testWidgets('Beranda teks 200%', (tester) async {
    await pumpApp(tester, textScale: 2);
    await shot(tester, '13-beranda-teks-200');
  });

  testWidgets('Beranda keadaan kosong (simulasi)', (tester) async {
    final s = await pumpApp(tester);
    s.simulation.setMode(SimScreen.beranda, ScreenMode.empty);
    await shot(tester, '14-beranda-kosong');
  });

  testWidgets('Tombol chat dipindah ke kiri', (tester) async {
    final services = await createServices(
      prefs: {
        'chat_button_hint_seen': true,
        'chat_button_side': 'left',
        'chat_button_fraction': 0.55,
      },
    );
    await pumpApp(tester, services: services);
    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await shot(tester, '15-agenda-tombol-chat-kiri');
  });
}
