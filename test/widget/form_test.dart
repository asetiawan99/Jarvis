import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/models.dart';

import '../helpers.dart';

void main() {
  Future<void> openForm(WidgetTester tester) async {
    await scrollTo(tester, find.byKey(const Key('home-add')));
    await tester.tap(find.byKey(const Key('home-add')));
    await tester.pumpAndSettle();
  }

  testWidgets('judul kosong ditolak', (tester) async {
    await pumpApp(tester);
    await openForm(tester);
    await scrollTo(tester, find.byKey(const Key('form-save')));
    await tester.tap(find.byKey(const Key('form-save')));
    await tester.pumpAndSettle();
    expect(find.text('Judul wajib diisi.'), findsWidgets);
    expect(find.text('Tambah kegiatan'), findsOneWidget);
  });

  testWidgets('keluar dari form yang diubah meminta konfirmasi', (
    tester,
  ) async {
    await pumpApp(tester);
    await openForm(tester);
    // Form belum diubah: back langsung keluar.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Tambah kegiatan'), findsNothing);

    await openForm(tester);
    await tester.enterText(find.byKey(const Key('form-title')), 'Servis motor');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsOneWidget);
    await tester.tap(find.text('Lanjut mengedit'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah kegiatan'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buang'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah kegiatan'), findsNothing);
  });

  testWidgets('menyimpan kegiatan baru ke agenda', (tester) async {
    final s = await pumpApp(tester);
    await openForm(tester);
    await tester.enterText(find.byKey(const Key('form-title')), 'Servis motor');
    await tester.tap(find.byKey(const Key('form-cat-pribadi')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('form-save')));
    await tester.tap(find.byKey(const Key('form-save')));
    await tester.pumpAndSettle();
    // 08.00 bentrok dengan Inspeksi SP 21 (08.00–10.00): diperingatkan,
    // tetapi tetap boleh disimpan (PRD §9).
    expect(find.text('Waktu bentrok'), findsOneWidget);
    expect(find.textContaining('Inspeksi SP 21 (08.00–10.00)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Tersimpan: Servis motor'), findsOneWidget);
    final today = await s.repository.occurrencesBetween(
      DateTime(2026, 11, 27),
      DateTime(2026, 11, 28),
    );
    final created = today.singleWhere((o) => o.title == 'Servis motor');
    expect(created.start, DateTime(2026, 11, 27, 8));
  });

  testWidgets('waktu yang sudah lewat ditawarkan ubah atau simpan terlewat', (
    tester,
  ) async {
    final services = await createServices(now: DateTime(2026, 11, 27, 22, 30));
    await pumpApp(tester, services: services);
    await openForm(tester);
    await tester.enterText(
      find.byKey(const Key('form-title')),
      'Catat pengeluaran',
    );
    // Jam default 23.00 hari ini; ganti tanggal tidak perlu: buat lewat
    // dengan memundurkan jam lewat pemilih jam sulit di test, jadi pakai
    // tanggal kemarin dari pemilih tanggal.
    await tester.tap(find.byKey(const Key('form-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('26'));
    await tester.tap(find.text('Pilih'));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('form-save')));
    await tester.tap(find.byKey(const Key('form-save')));
    await tester.pumpAndSettle();
    expect(find.text('Waktunya sudah lewat'), findsOneWidget);
    await tester.tap(find.text('Ubah waktu'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah kegiatan'), findsOneWidget);
  });

  testWidgets('jenis pengingat mengikuti kategori sampai dipilih sendiri', (
    tester,
  ) async {
    final s = await pumpApp(tester);
    await openForm(tester);
    await tester.enterText(
      find.byKey(const Key('form-title')),
      'Rakor bulanan',
    );
    final rakor = find.byKey(const Key('form-cat-rapat_koordinasi'));
    await tester.ensureVisible(rakor);
    await tester.pumpAndSettle();
    await tester.tap(rakor);
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('form-alert')));
    SegmentedButton<AlertType> seg() =>
        tester.widget(find.byKey(const Key('form-alert')));
    expect(seg().selected, {AlertType.alarm});

    // Pilih Notifikasi sendiri; ganti kategori tidak menimpanya.
    await tester.tap(find.text('Notifikasi').last);
    await tester.pumpAndSettle();
    expect(seg().selected, {AlertType.notification});
    final bank = find.byKey(const Key('form-cat-bank'));
    await tester.ensureVisible(bank);
    await tester.pumpAndSettle();
    await tester.tap(bank);
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('form-alert')));
    expect(seg().selected, {AlertType.notification});

    await tester.tap(find.text('Alarm').last);
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('form-save')));
    await tester.tap(find.byKey(const Key('form-save')));
    await tester.pumpAndSettle();
    if (find.byKey(const Key('confirm-ok')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('confirm-ok')));
      await tester.pumpAndSettle();
    }
    final all = await s.repository.occurrencesBetween(
      DateTime(2026),
      DateTime(2027),
    );
    final created = all.singleWhere((o) => o.title == 'Rakor bulanan');
    expect(created.category, Category.bank);
    expect(created.details.alert, AlertType.alarm);
  });
}
