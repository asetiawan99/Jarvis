import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/app/chat_controller.dart';
import 'package:jarvis/app/local_ai_chat_model.dart';
import 'package:jarvis/app/local_ai_controller.dart';
import 'package:jarvis/data/sqlite_agenda_repository.dart';
import 'package:jarvis/domain/ai/local_ai_ports.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:jarvis/domain/models.dart';

import '../sqlite_test_helpers.dart';
import '../support/fake_local_ai.dart';

void main() {
  final a = fakeSpec('a');
  final b = fakeSpec('b', size: 6000);
  final hidden = fakeSpec('x', verified: false);
  final catalog = [a, b, hidden];

  late FakeModelFiles files;
  late FakeDownloader downloader;
  late FakeRuntime runtime;
  late FakeAiPrefs prefs;

  LocalAiController make({int margin = 100}) => LocalAiController(
    files: files,
    downloader: downloader,
    runtime: runtime,
    prefs: prefs,
    catalog: catalog,
    spaceMargin: margin,
    inferenceTimeout: const Duration(milliseconds: 200),
    retryDelay: Duration.zero,
  );

  setUp(() {
    files = FakeModelFiles();
    downloader = FakeDownloader(files, catalog);
    runtime = FakeRuntime();
    prefs = FakeAiPrefs();
  });

  Future<LocalAiController> installed(List<String> ids) async {
    final c = make();
    await c.init();
    for (final id in ids) {
      await c.download(id);
      expect(c.entry(id).status, InstallStatus.installed);
    }
    return c;
  }

  group('unduh', () {
    test('berhasil: diverifikasi lalu siap, file sementara hilang', () async {
      final c = make();
      await c.init();
      expect(c.entry('a').status, InstallStatus.notInstalled);
      final seen = <InstallStatus>{};
      c.addListener(() => seen.add(c.entry('a').status));
      await c.download('a');
      expect(
        seen,
        containsAll([InstallStatus.downloading, InstallStatus.verifying]),
      );
      expect(c.entry('a').status, InstallStatus.installed);
      expect(files.data.containsKey('/models/a.gguf'), isTrue);
      expect(files.data.containsKey('/models/a.gguf.part'), isFalse);
      expect(prefs.markers['a'], isNotNull);
      expect(c.activeId, isNull, reason: 'unduh tidak mengaktifkan otomatis');
    });

    test('koneksi putus: sisa disimpan, Coba lagi melanjutkan', () async {
      final c = make();
      await c.init();
      downloader
        ..failAfter = 2000
        ..offlineAfterFail = true;
      await c.download('a');
      final e = c.entry('a');
      expect(e.status, InstallStatus.failed);
      expect(e.partialBytes, 2000);
      expect(e.message, contains('Coba lagi'));
      expect(files.data['/models/a.gguf.part'], hasLength(2000));

      downloader.offline = false;
      await c.retry('a');
      expect(downloader.offsets, [0, 2000, 2000]);
      expect(c.entry('a').status, InstallStatus.installed);
    });

    test(
      'koneksi tersendat tapi masih ada kemajuan: lanjut otomatis',
      () async {
        final c = make();
        await c.init();
        downloader.failAfter = 2000;
        await c.download('a');
        expect(downloader.offsets, [0, 2000]);
        expect(c.entry('a').status, InstallStatus.installed);
      },
    );

    test('ruang tidak cukup: tidak mulai mengunduh', () async {
      final c = make();
      await c.init();
      files.free = 3000;
      await c.download('a');
      expect(c.entry('a').status, InstallStatus.failed);
      expect(c.entry('a').message, contains('Ruang kosong tidak cukup'));
      expect(downloader.offsets, isEmpty);
    });

    test('checksum salah: file dihapus dengan pesan jelas', () async {
      final c = make();
      await c.init();
      downloader.corrupt = true;
      await c.download('a');
      expect(c.entry('a').status, InstallStatus.failed);
      expect(c.entry('a').message, contains('checksum'));
      expect(files.data, isEmpty);
    });

    test('dibatalkan: file sementara dibersihkan', () async {
      final c = make();
      await c.init();
      downloader.gate = Completer<void>();
      final run = c.download('a');
      await Future<void>.delayed(Duration.zero);
      expect(c.entry('a').status, InstallStatus.downloading);
      c.cancelDownload('a');
      await run;
      expect(c.entry('a').status, InstallStatus.notInstalled);
      expect(c.entry('a').message, contains('dibatalkan'));
      expect(files.data, isEmpty);
    });

    test('katalog belum terverifikasi: Belum tersedia, unduhan mati', () async {
      final c = make();
      await c.init();
      expect(c.entry('x').status, InstallStatus.unavailable);
      await c.download('x');
      expect(downloader.offsets, isEmpty);
    });
  });

  group('ganti model', () {
    test('berhasil: model lama dilepas dulu, pilihan disimpan', () async {
      final c = await installed(['a', 'b']);
      expect(await c.activate('a'), isTrue);
      expect(prefs.active, 'a');
      expect(await c.activate('b'), isTrue);
      expect(runtime.log.where((l) => !l.startsWith('generate')), [
        'load /models/a.gguf',
        'unload /models/a.gguf',
        'load /models/b.gguf',
      ]);
      expect(
        (c.activeId, prefs.active, c.runtimeStatus),
        ('b', 'b', RuntimeStatus.ready),
      );
    });

    test('model baru gagal dimuat: kembali ke model sebelumnya', () async {
      final c = await installed(['a', 'b']);
      await c.activate('a');
      runtime.failLoad.add('/models/b.gguf');
      expect(await c.activate('b'), isFalse);
      expect(
        (c.activeId, prefs.active, runtime.loaded),
        ('a', 'a', '/models/a.gguf'),
      );
      expect(c.runtimeMessage, contains('Kembali ke Model a'));
      expect(c.modelUsable, isTrue);
    });

    test('pemulihan juga gagal: status jelas, chat ke pola', () async {
      final c = await installed(['a', 'b']);
      await c.activate('a');
      runtime.failLoad.addAll(['/models/b.gguf', '/models/a.gguf']);
      expect(await c.activate('b'), isFalse);
      expect(c.runtimeStatus, RuntimeStatus.failed);
      expect(c.runtimeMessage, contains('pemahaman pola'));
      expect(c.modelUsable, isFalse);
      expect(prefs.active, 'a', reason: 'pilihan baru tidak disimpan');
    });

    test('file berubah sejak diverifikasi: SHA-256 dicek ulang', () async {
      final c = await installed(['a']);
      files.write('/models/a.gguf', List<int>.filled(a.sizeBytes, 1));
      expect(await c.activate('a'), isFalse);
      expect(c.entry('a').message, contains('tidak utuh'));
      expect(runtime.loaded, isNull);
    });

    test('hapus model aktif: dilepas, status diperbarui', () async {
      final c = await installed(['a']);
      await c.activate('a');
      await c.delete('a');
      expect((c.activeId, prefs.active, runtime.loaded), (null, null, null));
      expect(c.runtimeStatus, RuntimeStatus.none);
      expect(c.entry('a').status, InstallStatus.notInstalled);
      expect(files.data, isEmpty);
      expect(c.runtimeMessage, contains('dihapus'));
    });

    test(
      'dibuka ulang: pilihan aktif dipulihkan, dimuat saat dipakai',
      () async {
        final first = await installed(['a', 'b']);
        await first.activate('b');

        final again = make();
        await again.init();
        expect(again.activeId, 'b');
        expect(again.runtimeStatus, RuntimeStatus.notLoaded);
        expect(again.entry('a').status, InstallStatus.installed);

        // File aktif hilang: pilihan dibersihkan dengan pesan.
        await files.delete('/models/b.gguf');
        final third = make();
        await third.init();
        expect(third.activeId, isNull);
        expect(prefs.active, isNull);
        expect(third.runtimeMessage, contains('tidak ditemukan'));
      },
    );
  });

  group('impor file', () {
    Stream<List<int>> stream(List<int> b) => Stream.value(b);

    test('cocok katalog: terpasang tanpa unduh', () async {
      final c = make();
      await c.init();
      final bytes = modelBytes('b', b.sizeBytes);
      final id = await c.importFile(
        name: 'qwen.gguf',
        size: bytes.length,
        data: stream(bytes),
      );
      expect(id, 'b');
      expect(c.entry('b').status, InstallStatus.installed);
      expect(files.data.containsKey('/models/b.gguf'), isTrue);
      expect(files.data.keys.where((k) => k.endsWith('.part')), isEmpty);
      expect(downloader.offsets, isEmpty);
      expect(await c.activate('b'), isTrue);
    });

    test('ukuran atau checksum tidak cocok: ditolak, sisa dihapus', () async {
      final c = make();
      await c.init();
      expect(
        await c.importFile(name: 'x.gguf', size: 123, data: stream([1, 2])),
        isNull,
      );
      expect(c.importMessage, contains('tidak cocok dengan model'));
      final fake = List<int>.filled(a.sizeBytes, 9);
      expect(
        await c.importFile(
          name: 'palsu.gguf',
          size: fake.length,
          data: stream(fake),
        ),
        isNull,
      );
      expect(c.importFailed, isTrue);
      expect(c.importMessage, contains('Checksum'));
      expect(files.data, isEmpty);
    });
  });

  group('inferensi', () {
    const schema = <String, Object?>{'type': 'object'};

    test('memuat model aktif saat pertama dipakai', () async {
      final first = await installed(['a']);
      await first.activate('a');
      final c = make();
      await c.init();
      final out = await c.runJson(system: 's', user: 'u', schema: schema);
      expect(out, contains('Rapat tim'));
      expect(c.runtimeStatus, RuntimeStatus.ready);
    });

    test('batas waktu dan batal', () async {
      final c = await installed(['a']);
      await c.activate('a');
      runtime.hold = Completer<void>();
      await expectLater(
        c.runJson(system: 's', user: 'u', schema: schema),
        throwsA(isA<TimeoutException>()),
      );
      final run = c.runJson(system: 's', user: 'u', schema: schema);
      await Future<void>.delayed(Duration.zero);
      c.cancelInference();
      await expectLater(run, throwsA(isA<InferenceCancelled>()));
    });

    test('ganti model saat inferensi: inferensi dibatalkan dulu', () async {
      final c = await installed(['a', 'b']);
      await c.activate('a');
      runtime.hold = Completer<void>();
      final run = c.runJson(system: 's', user: 'u', schema: schema);
      await Future<void>.delayed(Duration.zero);
      expect(c.inferring, isTrue);
      final switched = c.activate('b');
      await expectLater(run, throwsA(isA<InferenceCancelled>()));
      expect(await switched, isTrue);
      expect(c.inferring, isFalse);
    });

    test('pemanasan setelah aktif memberi jalan pada pesan pengguna', () async {
      final c = await installed(['a']);
      runtime.hold = Completer<void>();
      expect(await c.activate('a'), isTrue);
      await Future<void>.delayed(Duration.zero);
      // Pemanasan sedang berjalan (tertahan), bukan dianggap sibuk.
      expect(c.inferring, isFalse);
      runtime.hold = null;
      final out = await c.runJson(system: 's', user: 'u', schema: schema);
      expect(out, contains('Rapat tim'));
    });

    test('prepare memuat model aktif lebih awal', () async {
      final first = await installed(['a']);
      await first.activate('a');
      final c = make();
      await c.init();
      expect(c.runtimeStatus, RuntimeStatus.notLoaded);
      await c.prepare();
      expect(c.runtimeStatus, RuntimeStatus.ready);
    });

    test('tanpa model aktif: ModelUnavailable', () async {
      final c = make();
      await c.init();
      await expectLater(
        c.runJson(system: 's', user: 'u', schema: schema),
        throwsA(isA<ModelUnavailable>()),
      );
    });
  });

  group('chat dengan model lokal', () {
    setUpAll(initSqliteForTests);

    test('usulan model jadi draf; riwayat & agenda tetap setelah ganti '
        'model', () async {
      final db = await openTestDatabase();
      addTearDown(db.close);
      final clock = FixedClock(DateTime(2026, 11, 28, 9));
      final repo = SqliteAgendaRepository(db, clock);
      await repo.createEvent(
        EventSpec(title: 'Kegiatan lama', start: DateTime(2026, 11, 30, 8)),
      );
      final ai = await installed(['a', 'b']);
      await ai.activate('a');
      final chat = ChatController(
        clock: clock,
        repository: repo,
        processingDelay: Duration.zero,
        model: LocalAiChatModel(ai),
      );
      // Pola tidak paham kalimat ini; model mengusulkan.
      chat.send('tolong atur rapat tim besok jam 7 pagi ya');
      await pumpEventQueue();
      final draftMsg = chat.messages.lastWhere((m) => m.draftId != null);
      expect(draftMsg.text, contains('model lokal'));
      final draft = chat.draft(draftMsg.draftId!)!;
      expect(draft.spec.title, 'Rapat tim');
      expect(draft.spec.start, DateTime(2026, 11, 29, 7));
      expect(draft.spec.category, Category.pekerjaan);
      final before = chat.messages.length;

      expect(await ai.activate('b'), isTrue);
      await ai.delete('b');
      expect(chat.messages.length, before, reason: 'riwayat chat utuh');
      final events = await repo.occurrencesBetween(
        DateTime(2026, 11, 1),
        DateTime(2026, 12, 31),
      );
      expect(events.map((e) => e.title), ['Kegiatan lama']);
      expect(await chat.saveDraft(draft.id), isTrue);

      // Model sudah dihapus: kembali ke pola/formulir.
      chat.send('ya');
      await pumpEventQueue();
      expect(chat.messages.last.offerForm, isTrue);
      expect(chat.messages.last.text, contains('Model lokal belum aktif'));
    });

    test('model mengarang waktu: ditanyakan, bukan dipakai', () async {
      final db = await openTestDatabase();
      addTearDown(db.close);
      final clock = FixedClock(DateTime(2026, 11, 28, 9));
      final ai = await installed(['a']);
      await ai.activate('a');
      runtime.reply =
          '{"intent":"create","title":"Servis motor","date":"besok",'
          '"time":"jam 10 pagi","category":"pribadi"}';
      final chat = ChatController(
        clock: clock,
        repository: SqliteAgendaRepository(db, clock),
        processingDelay: Duration.zero,
        model: LocalAiChatModel(ai),
      );
      chat.send('tolong servis motor');
      await pumpEventQueue();
      expect(chat.messages.last.text, 'Untuk tanggal berapa?');
    });

    test('model terlalu lama: dihentikan, formulir ditawarkan', () async {
      final db = await openTestDatabase();
      addTearDown(db.close);
      final clock = FixedClock(DateTime(2026, 11, 28, 9));
      final ai = await installed(['a']);
      await ai.activate('a');
      runtime.hold = Completer<void>();
      final chat = ChatController(
        clock: clock,
        repository: SqliteAgendaRepository(db, clock),
        processingDelay: Duration.zero,
        model: LocalAiChatModel(ai),
      );
      chat.send('tolong atur rapat tim besok jam 7 pagi ya');
      await pumpEventQueue();
      expect(chat.isProcessing, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await pumpEventQueue();
      expect(chat.isProcessing, isFalse);
      expect(chat.messages.last.offerForm, isTrue);
      expect(chat.messages.last.text, contains('20 detik'));
    });
  });
}
