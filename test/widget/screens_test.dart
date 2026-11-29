import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/app/local_ai_controller.dart';
import 'package:jarvis/app/simulation.dart';
import 'package:jarvis/domain/ai/model_catalog.dart';
import 'package:jarvis/domain/import_models.dart';

import '../helpers.dart';
import '../support/fake_local_ai.dart';

/// Semua 12 layar bisa dibuka, plus keadaan simulasi dan alur impor.
void main() {
  Future<void> goSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('dock-Pengaturan')));
    await tester.pumpAndSettle();
  }

  testWidgets('Pengaturan membuka Model lokal, Kesiapan, Asisten', (
    tester,
  ) async {
    final files = FakeModelFiles();
    final ai = LocalAiController(
      files: files,
      downloader: FakeDownloader(files, modelCatalog),
      runtime: FakeRuntime(),
      prefs: FakeAiPrefs(),
    );
    await ai.init();
    await pumpApp(tester, services: await createServices(localAi: ai));
    await goSettings(tester);

    await tester.tap(find.byKey(const Key('settings-readiness')));
    await tester.pumpAndSettle();
    expect(find.text('Kesiapan pengingat'), findsOneWidget);
    expect(find.text('Belum diperiksa'), findsWidgets);
    await goBack(tester);

    await scrollTo(tester, find.byKey(const Key('settings-model')));
    await tester.tap(find.byKey(const Key('settings-model')));
    await tester.pumpAndSettle();
    expect(find.text('AI Lokal'), findsOneWidget);
    expect(find.text('Belum ada model aktif'), findsWidgets);
    expect(find.text('Qwen3-0.6B'), findsOneWidget);
    expect(find.text('Rekomendasi A26'), findsOneWidget);
    await scrollTo(tester, find.text('Qwen3-4B-Instruct-2507'));
    expect(find.text('Eksperimental'), findsOneWidget);
    // Unduh hanya setelah konfirmasi ukuran.
    await tester.ensureVisible(
      find.byKey(const Key('ai-download-qwen3-0.6b-q4km')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ai-download-qwen3-0.6b-q4km')));
    await tester.pumpAndSettle();
    expect(find.text('Unduh Qwen3-0.6B?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(ai.downloading, isFalse);
    await goBack(tester);
    expect(find.text('Belum ada model'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings-open-chat')));
    await tester.pumpAndSettle();
    expect(find.text('Jadwalmu, lewat percakapan'), findsOneWidget);
  });

  testWidgets('Pengaturan membuka kebijakan privasi (UU PDP)', (tester) async {
    await pumpApp(tester);
    await goSettings(tester);
    await scrollTo(tester, find.byKey(const Key('settings-privacy')));
    await tester.tap(find.byKey(const Key('settings-privacy')));
    await tester.pumpAndSettle();
    expect(find.text('Kebijakan Privasi RITME'), findsOneWidget);
    expect(find.text('Data yang diproses'), findsOneWidget);
  });

  testWidgets('ubah nama tampilan', (tester) async {
    final s = await pumpApp(tester);
    await goSettings(tester);
    await tester.tap(find.byKey(const Key('settings-name')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'Budi');
    await tester.tap(find.byKey(const Key('name-save')));
    await tester.pumpAndSettle();
    expect(s.settings.displayName, 'Budi');
    await tester.tap(find.byKey(const Key('dock-Beranda')));
    await tester.pumpAndSettle();
    expect(find.text('Halo, Budi'), findsOneWidget);
  });

  testWidgets('menu debug mengubah keadaan layar', (tester) async {
    final s = await pumpApp(tester);
    s.simulation.setMode(SimScreen.beranda, ScreenMode.loading);
    await tester.pump();
    expect(find.text('Memuat…'), findsOneWidget);

    s.simulation.setMode(SimScreen.beranda, ScreenMode.error);
    await tester.pump();
    expect(find.text('Gagal memuat data'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Halo, Andi'), findsOneWidget);

    s.simulation.setMode(SimScreen.beranda, ScreenMode.empty);
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada kegiatan berikutnya'), findsOneWidget);
    expect(find.text('Tambah pengingat'), findsOneWidget);

    await goSettings(tester);
    await scrollTo(tester, find.byKey(const Key('settings-debug')));
    await tester.tap(find.byKey(const Key('settings-debug')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('sim-reset')));
    await tester.tap(find.byKey(const Key('sim-reset')));
    await tester.pumpAndSettle();
    expect(s.simulation.hasOverrides, isFalse);
  });

  testWidgets('alur impor: nama wajib, batal tanpa data, impor lalu batalkan', (
    tester,
  ) async {
    final s = await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-import')));
    await tester.pumpAndSettle();
    expect(find.text('Impor jadwal'), findsOneWidget);
    expect(
      find.text('Jadwal kuliah semester ganjil'),
      findsNothing,
      reason: 'riwayat ada di bawah',
    );

    await tester.tap(find.byKey(const Key('import-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('import-sample-file')));
    await tester.pumpAndSettle();
    expect(find.text('Periksa file'), findsOneWidget);
    // Roster dikenali otomatis; nama target wajib dipilih dulu.
    await scrollTo(tester, find.byKey(const Key('import-next')));
    expect(find.textContaining('Pilih nama target'), findsWidgets);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('import-next')))
          .onPressed,
      isNull,
    );

    await scrollTo(tester, find.byKey(const Key('import-name')), delta: -300);
    await tester.tap(find.byKey(const Key('import-name')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Andi').last);
    await tester.pumpAndSettle();

    // Pakai preset contoh untuk arti kode S/M/OS/OFF/CUTI.
    await scrollTo(tester, find.byKey(const Key('import-preset-use')));
    await tester.tap(find.byKey(const Key('import-preset-use')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('preset-contoh')));
    await tester.pumpAndSettle();
    // Tunggu snackbar "Preset dipakai" hilang agar tidak menutupi tombol.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Belum dipetakan'), findsOneWidget, reason: 'kode X');

    await scrollTo(tester, find.byKey(const Key('import-next')));
    await tester.tap(find.byKey(const Key('import-next')));
    await tester.pumpAndSettle();
    expect(find.text('Pratinjau impor'), findsOneWidget);
    expect(find.text('Baru 12'), findsOneWidget);
    expect(find.text('Mungkin duplikat 1'), findsOneWidget);
    expect(find.text('Bermasalah 1'), findsOneWidget);

    // Batal sebelum commit: tidak ada kegiatan dibuat.
    final before = (await s.repository.importBatches()).length;
    await tester.tap(find.byKey(const Key('import-cancel')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut memeriksa'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('import-commit')));
    await tester.pumpAndSettle();
    expect(find.text('Impor 12 kegiatan?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await tester.pumpAndSettle();
    expect(find.text('12 kegiatan tersimpan'), findsOneWidget);
    final batches = await s.repository.importBatches();
    expect(batches.length, before + 1);
    final batch = batches.first;
    expect(batch.count, 12);

    await scrollTo(tester, find.byKey(const Key('result-cancel-batch')));
    await tester.tap(find.byKey(const Key('result-cancel-batch')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Impor dibatalkan'), findsOneWidget);
    expect(
      (await s.repository.importBatch(batch.id))!.status,
      BatchStatus.dibatalkan,
    );

    await tester.tap(find.byKey(const Key('result-done')));
    await tester.pumpAndSettle();
    expect(find.text('Agenda'), findsWidgets);
  });

  testWidgets('kelompok impor contoh bisa dibuka', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('dock-Agenda')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('agenda-import')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('batch-b-contoh')));
    await tester.tap(find.byKey(const Key('batch-b-contoh')));
    await tester.pumpAndSettle();
    expect(find.text('Kelompok impor'), findsOneWidget);
    expect(find.text('Jadwal kuliah semester ganjil'), findsOneWidget);
    expect(find.text('Batalkan kelompok'), findsOneWidget);
  });
}
