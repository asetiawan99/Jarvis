import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/data/settings_store.dart';

import '../helpers.dart';

void main() {
  Future<void> longPressDrag(WidgetTester tester, Offset by) async {
    final fab = find.byKey(const Key('chat-fab'));
    final gesture = await tester.startGesture(tester.getCenter(fab));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveBy(by / 2);
    await tester.pump();
    await gesture.moveBy(by / 2);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('ketuk membuka Asisten', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('chat-fab')));
    await tester.pumpAndSettle();
    expect(find.text('Jadwalmu, lewat percakapan'), findsOneWidget);
  });

  testWidgets('posisi awal kanan bawah di atas dock', (tester) async {
    await pumpApp(tester);
    final fab = tester.getRect(find.byKey(const Key('chat-fab')));
    final dock = tester.getRect(find.byKey(const Key('dock-Beranda')));
    final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
    expect(fab.right, closeTo(screen.width - 16, 1));
    expect(fab.bottom, lessThan(dock.top));
  });

  testWidgets('tahan lalu geser: menempel ke tepi kiri dan tersimpan', (
    tester,
  ) async {
    final s = await pumpApp(tester);
    await longPressDrag(tester, const Offset(-300, -300));
    final rect = tester.getRect(find.byKey(const Key('chat-fab')));
    expect(rect.left, closeTo(16, 1));
    expect(s.settings.chatSide, DockSide.left);
    expect(s.settings.chatFraction, lessThan(1));
    expect(
      find.text('Jadwalmu, lewat percakapan'),
      findsNothing,
      reason: 'menggeser tidak membuka chat',
    );

    // Tidak bisa keluar dari area aman: geser jauh ke bawah tetap di atas dock.
    await longPressDrag(tester, const Offset(0, 2000));
    final dock = tester.getRect(find.byKey(const Key('dock-Beranda')));
    expect(
      tester.getRect(find.byKey(const Key('chat-fab'))).bottom,
      lessThan(dock.top),
    );

    // Reset dari Pengaturan.
    await tester.tap(find.byKey(const Key('dock-Pengaturan')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('settings-reset-fab')));
    await tester.tap(find.byKey(const Key('settings-reset-fab')));
    await tester.pumpAndSettle();
    expect(s.settings.chatSide, DockSide.right);
    expect(s.settings.chatFraction, 1.0);
  });

  testWidgets('posisi tetap setelah aplikasi dibuka ulang', (tester) async {
    final services = await createServices(
      prefs: {
        'chat_button_hint_seen': true,
        'chat_button_side': 'left',
        'chat_button_fraction': 0.5,
      },
    );
    await pumpApp(tester, services: services);
    final rect = tester.getRect(find.byKey(const Key('chat-fab')));
    expect(rect.left, closeTo(16, 1));
  });

  testWidgets('pembaca layar punya tindakan pindah dan reset', (tester) async {
    final handle = tester.ensureSemantics();
    final s = await pumpApp(tester);
    final node = tester.getSemantics(find.byKey(const Key('chat-fab')));
    final actions = node
        .getSemanticsData()
        .customSemanticsActionIds!
        .map((id) => CustomSemanticsAction.getAction(id)!.label)
        .toList();
    expect(
      actions,
      containsAll(['Pindah ke kiri', 'Pindah ke kanan', 'Reset posisi']),
    );

    final leftId = node.getSemanticsData().customSemanticsActionIds!.firstWhere(
      (id) => CustomSemanticsAction.getAction(id)!.label == 'Pindah ke kiri',
    );
    node.owner!.performAction(node.id, SemanticsAction.customAction, leftId);
    await tester.pumpAndSettle();
    expect(s.settings.chatSide, DockSide.left);
    handle.dispose();
  });

  testWidgets('petunjuk pindah hanya tampil pertama kali', (tester) async {
    final services = await createServices(prefs: const {});
    await pumpApp(tester, services: services);
    expect(find.textContaining('Tahan lalu geser'), findsOneWidget);
    await tester.tap(find.byKey(const Key('chat-hint-dismiss')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tahan lalu geser'), findsNothing);
    expect(services.settings.chatHintSeen, isTrue);
  });
}
