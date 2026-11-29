import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/presentation/components/floating_dock.dart';

import '../helpers.dart';

void main() {
  testWidgets(
    'Beranda menampilkan sapaan, kegiatan berikutnya, label data contoh',
    (tester) async {
      await pumpApp(tester);
      expect(find.text('Halo, Andi'), findsOneWidget);
      expect(find.text('Jumat, 27 November 2026'), findsOneWidget);
      expect(find.text('Kegiatan berikutnya'), findsOneWidget);
      expect(find.text('08.00'), findsWidgets);
      expect(find.text('Inspeksi SP 21'), findsOneWidget);
      expect(find.textContaining('Data contoh'), findsOneWidget);
      expect(
        find.text('Offline'),
        findsNothing,
        reason: 'chip Offline dihapus (keputusan pengguna 29 Nov 2026)',
      );
      expect(find.text('4 terjadwal · 1 selesai'), findsOneWidget);
    },
  );

  testWidgets('Beranda: tanpa strip 7 hari, ada Hari ini dan Besok', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text('Sen'), findsNothing, reason: 'strip tanggal dihapus');
    expect(find.text('Hari ini'), findsOneWidget);
    final toggle = find.byKey(const Key('home-tomorrow-toggle'));
    await scrollTo(tester, toggle);
    expect(find.textContaining('Besok ('), findsOneWidget);
    await scrollTo(tester, find.text('Shift pagi'));
    expect(find.text('Shift pagi'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Shift pagi'), findsNothing, reason: 'Besok dilipat');
  });

  testWidgets('dock berpindah tab dan back Android kembali ke Beranda', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.text('Impor'), findsOneWidget);
    expect(
      find.byKey(const Key('chat-fab')),
      findsNothing,
      reason: 'tombol chat hanya di Beranda',
    );

    await tester.tap(find.byKey(const Key('dock-Pengaturan')));
    await tester.pumpAndSettle();
    expect(find.text('Nama tampilan'), findsOneWidget);
    expect(
      find.byKey(const Key('chat-fab')),
      findsNothing,
      reason: 'tombol chat hanya di Beranda',
    );

    final popped = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(popped, isTrue);
    expect(find.text('Halo, Andi'), findsOneWidget);
  });

  testWidgets('dock disembunyikan di chat, detail, form, impor', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.byType(FloatingDock), findsOneWidget);

    Future<void> expectNoDockThenBack() async {
      await tester.pumpAndSettle();
      expect(find.byType(FloatingDock).hitTestable(), findsNothing);
      await goBack(tester);
      expect(find.byType(FloatingDock).hitTestable(), findsOneWidget);
    }

    await tester.tap(find.byKey(const Key('chat-fab')));
    await expectNoDockThenBack();

    await tester.tap(find.text('Inspeksi SP 21'));
    await tester.pumpAndSettle();
    expect(find.text('Detail pengingat'), findsOneWidget);
    await expectNoDockThenBack();

    await scrollTo(tester, find.byKey(const Key('home-add')));
    await tester.tap(find.byKey(const Key('home-add')));
    await tester.pumpAndSettle();
    expect(find.text('Tambah kegiatan'), findsOneWidget);
    await expectNoDockThenBack();

    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-import')));
    await expectNoDockThenBack();
  });

  testWidgets('Agenda: filter kategori dan pilih tanggal', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await tester.pumpAndSettle();
    expect(find.text('Jumat, 27 November'), findsOneWidget);
    expect(find.text('Belajar basis data'), findsOneWidget);

    final chip = find.widgetWithText(ChoiceChip, 'Pekerjaan');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('Belajar basis data'), findsNothing);
    expect(find.text('Inspeksi SP 21'), findsOneWidget);

    await tester.tap(
      find.bySemanticsLabel(RegExp(r'^Sabtu, 28 November 2026')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sabtu, 28 November'), findsOneWidget);
    expect(find.text('Shift pagi'), findsOneWidget);
  });

  testWidgets('Agenda: geser kalender kiri/kanan untuk pindah bulan', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);

    final calendar = find.byKey(const Key('month-swipe'));
    // Geser ke kiri dari tengah kotak tanggal: bulan berikutnya.
    await tester.drag(calendar, const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Desember 2026'), findsOneWidget);

    // Geser ke kanan dua kali: mundur ke Oktober.
    await tester.drag(calendar, const Offset(200, 0));
    await tester.pumpAndSettle();
    await tester.drag(calendar, const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Oktober 2026'), findsOneWidget);

    // Geseran pendek tidak mengubah bulan; ketuk tanggal tetap berfungsi.
    await tester.drag(calendar, const Offset(-20, 0));
    await tester.pumpAndSettle();
    expect(find.text('Oktober 2026'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Kamis, 15 Oktober 2026')));
    await tester.pumpAndSettle();
    expect(find.text('Kamis, 15 Oktober'), findsOneWidget);
  });

  testWidgets('Selesai dari Beranda bisa diurungkan', (tester) async {
    final s = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('next-done')));
    await tester.pumpAndSettle();
    expect(find.text('"Inspeksi SP 21" ditandai selesai.'), findsOneWidget);
    expect(find.text('2 terjadwal · 2 selesai'), findsNothing);
    expect(find.text('4 terjadwal · 2 selesai'), findsOneWidget);
    // Kegiatan berikutnya berpindah ke 19.00.
    expect(find.text('Belajar basis data'), findsOneWidget);

    await tester.tap(find.text('Urungkan'));
    await tester.pumpAndSettle();
    expect(find.text('4 terjadwal · 1 selesai'), findsOneWidget);
    final today = await s.repository.occurrencesBetween(
      DateTime(2026, 11, 27),
      DateTime(2026, 11, 28),
    );
    expect(
      today.firstWhere((o) => o.title == 'Inspeksi SP 21').isActive,
      isTrue,
    );
  });

  testWidgets('Detail: tunda 10 menit tidak menggeser jadwal', (tester) async {
    final s = await pumpApp(tester);
    await tester.tap(find.text('Inspeksi SP 21'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('detail-snooze-10')));
    await tester.tap(find.byKey(const Key('detail-snooze-10')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pengingat ditunda ke 07.10'), findsOneWidget);
    final today = await s.repository.occurrencesBetween(
      DateTime(2026, 11, 27),
      DateTime(2026, 11, 28),
    );
    final o = today.firstWhere((o) => o.title == 'Inspeksi SP 21');
    expect(o.start, DateTime(2026, 11, 27, 8));
    expect(o.snoozedUntil, DateTime(2026, 11, 27, 7, 10));
  });

  testWidgets('Detail: hapus meminta konfirmasi', (tester) async {
    final s = await pumpApp(tester);
    await tester.tap(find.text('Inspeksi SP 21'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('detail-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('detail-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Hapus kegiatan?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Detail pengingat'), findsOneWidget);

    await tester.tap(find.byKey(const Key('detail-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('detail-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Halo, Andi'), findsOneWidget);
    final today = await s.repository.occurrencesBetween(
      DateTime(2026, 11, 27),
      DateTime(2026, 11, 28),
    );
    expect(today.any((o) => o.title == 'Inspeksi SP 21'), isFalse);
  });
}
