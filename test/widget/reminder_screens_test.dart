import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/reminder_planner.dart';

import '../helpers.dart';

Future<void> openReadinessFromSettings(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('dock-Pengaturan')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('settings-readiness')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('izin ditolak: banner terhambat di Beranda membuka Kesiapan', (
    tester,
  ) async {
    final (services, _, _) = await createReminderServices(
      notificationsEnabled: false,
    );
    await pumpApp(tester, services: services);
    expect(find.byKey(const Key('banner-blocked')), findsOneWidget);
    await tester.tap(find.byKey(const Key('banner-blocked')));
    await tester.pumpAndSettle();
    expect(find.text('Kesiapan pengingat'), findsWidgets);
    expect(find.text('Ditolak'), findsOneWidget);
  });

  testWidgets('Kesiapan: izinkan notifikasi lalu status berubah', (
    tester,
  ) async {
    final (services, _, controls) = await createReminderServices(
      notificationsEnabled: false,
      exact: false,
    );
    await pumpApp(tester, services: services);
    await openReadinessFromSettings(tester);

    expect(find.text('Ditolak'), findsOneWidget);
    expect(find.text('Tidak aktif'), findsOneWidget);

    await tester.tap(find.text('Izinkan notifikasi'));
    await tester.pumpAndSettle();
    expect(controls.notificationRequests, 1);
    expect(find.text('Diizinkan'), findsOneWidget);

    await scrollTo(tester, find.text('Buka pengaturan alarm'));
    await tester.tap(find.text('Buka pengaturan alarm'));
    await tester.pumpAndSettle();
    expect(controls.exactRequests, 1);
    await scrollTo(tester, find.text('Aktif'), delta: -200);
    expect(find.text('Aktif'), findsOneWidget);

    await scrollTo(tester, find.text('Kecualikan dari optimasi'));
    expect(find.text('Dioptimalkan'), findsOneWidget);
    await tester.tap(find.text('Kecualikan dari optimasi'));
    await tester.pumpAndSettle();
    expect(find.text('Dikecualikan'), findsOneWidget);
  });

  testWidgets('Kesiapan: tombol uji suara mengirim notifikasi uji', (
    tester,
  ) async {
    final (services, gateway, _) = await createReminderServices();
    await pumpApp(tester, services: services);
    await openReadinessFromSettings(tester);

    final button = find.byKey(const Key('ready-test-sound'));
    await scrollTo(tester, button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(
      gateway.shown[ReminderPlanner.testNotificationId],
      'Uji suara pengingat',
    );
    expect(find.textContaining('Notifikasi uji dikirim'), findsOneWidget);
  });

  testWidgets('Kesiapan: izin layar alarm penuh dan uji alarm', (tester) async {
    final (services, _, controls) = await createReminderServices();
    await pumpApp(tester, services: services);
    await openReadinessFromSettings(tester);
    await scrollTo(tester, find.text('Izinkan layar penuh'));
    expect(find.text('Belum diizinkan'), findsOneWidget);
    await tester.tap(find.text('Izinkan layar penuh'));
    await tester.pumpAndSettle();
    expect(controls.fullScreen, isTrue);

    final test = find.byKey(const Key('ready-test-alarm'));
    await scrollTo(tester, test);
    await tester.tap(test);
    await tester.pumpAndSettle();
    expect(controls.testAlarms, 1);
    expect(find.textContaining('Alarm uji berbunyi'), findsOneWidget);
  });

  testWidgets('Pengaturan menampilkan status kesiapan yang faktual', (
    tester,
  ) async {
    final (services, _, _) = await createReminderServices(exact: false);
    await pumpApp(tester, services: services);
    await tester.tap(find.byKey(const Key('dock-Pengaturan')));
    await tester.pumpAndSettle();
    expect(find.text('Kurang presisi'), findsOneWidget);
    // Tanpa layanan cadangan (data memori), menu cadangan tidak aktif.
    await scrollTo(tester, find.byKey(const Key('settings-backup')));
    expect(find.text('Tidak tersedia'), findsOneWidget);
  });

  testWidgets('pengingat pertama: penjelasan izin tampil sekali', (
    tester,
  ) async {
    final (services, _, controls) = await createReminderServices(
      notificationsEnabled: false,
    );
    await pumpApp(tester, services: services);

    Future<void> saveNew(String title) async {
      await scrollTo(tester, find.byKey(const Key('home-add')));
      await tester.tap(find.byKey(const Key('home-add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('form-title')), title);
      // Lepas fokus agar daftar tidak menggulir balik ke kolom judul.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await scrollTo(tester, find.byKey(const Key('form-save')));
      await tester.tap(find.byKey(const Key('form-save')));
      await tester.pumpAndSettle();
      // Dialog bentrok/konfirmasi (bila ada) disetujui.
      for (var i = 0; i < 3; i++) {
        final ok = find.byKey(const Key('confirm-ok'));
        if (ok.evaluate().isEmpty) break;
        await tester.tap(ok);
        await tester.pumpAndSettle();
      }
    }

    await saveNew('Rapat K3');
    expect(find.text('Izinkan notifikasi?'), findsOneWidget);
    await tester.tap(find.text('Izinkan'));
    await tester.pumpAndSettle();
    expect(controls.notificationRequests, 1);

    await saveNew('Rapat K3 lanjutan');
    expect(find.text('Izinkan notifikasi?'), findsNothing);
    expect(services.settings.notificationRationaleShown, isTrue);
  });
}
