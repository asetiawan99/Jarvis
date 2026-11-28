import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

/// A9: teks 200%, area sentuh 48 dp, label tombol.
void main() {
  Future<void> visitMainScreens(WidgetTester tester) async {
    // Overflow menyebabkan exception dan test gagal.
    expect(tester.takeException(), isNull);
    for (final tab in ['Agenda', 'Pengaturan', 'Beranda']) {
      await tester.tap(find.byKey(Key('dock-$tab')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'tab $tab');
    }
  }

  testWidgets('skala teks 200% tanpa overflow di layar utama', (tester) async {
    await pumpApp(tester, textScale: 2);
    await visitMainScreens(tester);
    expect(find.text('Halo, Andi'), findsOneWidget);
  });

  testWidgets('skala teks 200%: chat, detail, form, impor', (tester) async {
    await pumpApp(tester, textScale: 2);
    await tester.tap(find.byKey(const Key('chat-fab')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'chat');
    await goBack(tester);

    await tester.ensureVisible(find.text('Inspeksi SP 21'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inspeksi SP 21'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'detail');
    await goBack(tester);

    await scrollTo(tester, find.byKey(const Key('home-add')));
    await tester.tap(find.byKey(const Key('home-add')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'form');
    await goBack(tester);

    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-import')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'impor');
  });

  testWidgets('skala teks 200%: layar impor lanjutan, model, kesiapan, debug', (
    tester,
  ) async {
    await pumpApp(tester, textScale: 2);
    await tester.tap(find.byKey(const Key('dock-Pengaturan')));
    await tester.pumpAndSettle();
    for (final key in [
      'settings-readiness',
      'settings-model',
      'settings-debug',
    ]) {
      await scrollTo(tester, find.byKey(Key(key)));
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: key);
      await goBack(tester);
    }

    await scrollTo(tester, find.byKey(const Key('settings-import')));
    await tester.tap(find.byKey(const Key('settings-import')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-sample-file')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'periksa');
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
    // Tunggu snackbar "Preset dipakai" hilang agar tidak menutupi tombol.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('import-next')));
    await tester.tap(find.byKey(const Key('import-next')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'pratinjau');
    await tester.tap(find.byKey(const Key('import-commit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'hasil');
    await scrollTo(tester, find.byKey(const Key('result-open-batch')));
    await tester.tap(find.byKey(const Key('result-open-batch')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'kelompok');
  });

  testWidgets('pedoman area sentuh Android dan label di Beranda', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('pedoman area sentuh dan label di Agenda', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('kurangi animasi dihormati', (tester) async {
    useA26Screen(tester);
    final services = await createServices();
    await pumpApp(tester, services: services);
    // Tidak ada animasi berulang yang menahan pumpAndSettle.
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
