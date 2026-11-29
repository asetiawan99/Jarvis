import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/app/app.dart';
import 'package:jarvis/app/app_scope.dart';
import 'package:jarvis/app/chat_controller.dart';
import 'package:jarvis/app/local_ai_controller.dart';
import 'package:jarvis/app/reminder_service.dart';
import 'package:jarvis/data/sample_agenda_repository.dart';
import 'package:jarvis/data/settings_store.dart';
import 'package:jarvis/domain/category_catalog.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

export 'fakes.dart';

/// Jam tetap sesuai mockup: Jumat, 27 November 2026 pukul 07.00 WITA.
DateTime mockupNow() => DateTime(2026, 11, 27, 7);

/// Ukuran layar Galaxy A26: 1080 × 2340 px, densitas 2,625.
const a26PhysicalSize = Size(1080, 2340);
const a26PixelRatio = 2.625;

void useA26Screen(WidgetTester tester) {
  tester.view.physicalSize = a26PhysicalSize;
  tester.view.devicePixelRatio = a26PixelRatio;
  addTearDown(tester.view.reset);
}

Future<AppServices> createServices({
  DateTime? now,
  Map<String, Object> prefs = const {'chat_button_hint_seen': true},
  LocalAiController? localAi,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final clock = FixedClock(now ?? mockupNow());
  final repo = SampleAgendaRepository(clock);
  return AppServices(
    clock: clock,
    repository: repo,
    settings: SettingsStore(sp),
    chat: ChatController(
      clock: clock,
      repository: repo,
      processingDelay: const Duration(milliseconds: 300),
    ),
    localAi: localAi,
  );
}

/// Memasang aplikasi lengkap di layar A26.
Future<AppServices> pumpApp(
  WidgetTester tester, {
  AppServices? services,
  double textScale = 1,
}) async {
  useA26Screen(tester);
  // Katalog kategori bersifat global; mulai setiap test dari bawaan.
  CategoryCatalog.current.replaceAll(defaultCategories);
  final s = services ?? await createServices();
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData.fromView(tester.view)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: JarvisApp(services: s),
    ),
  );
  await tester.pumpAndSettle();
  return s;
}

/// Gulir sampai [finder] terlihat di daftar utama yang sedang tampil.
Future<void> scrollTo(
  WidgetTester tester,
  Finder finder, {
  double delta = 300,
}) async {
  final vertical = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  await tester.scrollUntilVisible(
    finder,
    delta,
    scrollable: vertical.hitTestable().first,
  );
  await tester.pumpAndSettle();
}

/// Ketuk tombol kembali di AppBar (tooltip bahasa Indonesia "Kembali").
Future<void> goBack(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Kembali').last);
  await tester.pumpAndSettle();
}

/// Layanan aplikasi dengan penjadwal pengingat palsu (tanpa platform).
Future<(AppServices, FakeGateway, FakeControls)> createReminderServices({
  bool notificationsEnabled = true,
  bool exact = true,
  Map<String, Object> prefs = const {'chat_button_hint_seen': true},
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final clock = FixedClock(mockupNow());
  final repo = SampleAgendaRepository(clock);
  final settings = SettingsStore(sp);
  final gateway = FakeGateway()
    ..enabled = notificationsEnabled
    ..exact = exact;
  final controls = FakeControls(gateway);
  final reminders = ReminderService(
    clock: clock,
    source: RepositorySource(repo),
    store: MemoryReminderStore(),
    gateway: gateway,
    hideOnLockScreen: () => settings.hideOnLockScreen,
  );
  await reminders.reconcile();
  final services = AppServices(
    clock: clock,
    repository: repo,
    settings: settings,
    chat: ChatController(
      clock: clock,
      repository: repo,
      processingDelay: const Duration(milliseconds: 300),
    ),
    reminders: reminders,
    controls: controls,
  );
  return (services, gateway, controls);
}
