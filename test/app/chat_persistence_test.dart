import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/app/chat_controller.dart';
import 'package:jarvis/data/sqlite_agenda_repository.dart';
import 'package:jarvis/data/sqlite_chat_store.dart';
import 'package:jarvis/domain/chat_models.dart';
import 'package:jarvis/domain/clock.dart';

import '../sqlite_test_helpers.dart';

void main() {
  setUpAll(initSqliteForTests);

  test('riwayat chat dan draf tersimpan lalu dipulihkan', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    final clock = FixedClock(DateTime(2026, 11, 27, 7));
    final repo = SqliteAgendaRepository(db, clock);
    final store = SqliteChatStore(db);

    final chat = ChatController(
      clock: clock,
      repository: repo,
      store: store,
      processingDelay: const Duration(milliseconds: 10),
    );
    chat.send('Besok jam 8 pagi inspeksi SP 21');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final draftId = chat.messages.last.draftId!;
    expect(chat.draft(draftId)!.status, DraftStatus.pending);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    chat.dispose();

    // Aplikasi dibuka ulang.
    final reopened = ChatController(
      clock: clock,
      repository: repo,
      store: store,
    );
    await reopened.restore();
    expect(reopened.messages.length, chat.messages.length);
    expect(reopened.messages[1].text, 'Besok jam 8 pagi inspeksi SP 21');
    final restored = reopened.draft(draftId)!;
    expect(restored.status, DraftStatus.pending);
    expect(restored.spec.title.toLowerCase(), contains('inspeksi sp 21'));
    expect(restored.spec.start, DateTime(2026, 11, 28, 8));

    // Draf belum disimpan: tidak ada kegiatan di agenda (AC-05).
    expect(
      await repo.occurrencesBetween(DateTime(2026), DateTime(2027)),
      isEmpty,
    );
    final ok = await reopened.saveDraft(draftId);
    expect(ok, isTrue);
    expect(
      await repo.occurrencesBetween(DateTime(2026), DateTime(2027)),
      hasLength(1),
    );

    // Pesan baru mendapat ID yang tidak bentrok dengan riwayat lama.
    final ids = reopened.messages.map((m) => m.id).toList();
    expect(ids.toSet().length, ids.length);
    reopened.dispose();
  });

  test('hapus riwayat chat tidak menghapus agenda', () async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    final clock = FixedClock(DateTime(2026, 11, 27, 7));
    final repo = SqliteAgendaRepository(db, clock);
    final store = SqliteChatStore(db);
    final chat = ChatController(
      clock: clock,
      repository: repo,
      store: store,
      processingDelay: const Duration(milliseconds: 10),
    );
    chat.send('Besok jam 8 pagi inspeksi SP 21');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await chat.saveDraft(chat.messages.last.draftId!);
    chat.reset();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    chat.dispose();

    final reopened = ChatController(
      clock: clock,
      repository: repo,
      store: store,
    );
    await reopened.restore();
    expect(reopened.messages, hasLength(1), reason: 'hanya sapaan');
    expect(
      await repo.occurrencesBetween(DateTime(2026), DateTime(2027)),
      hasLength(1),
    );
    reopened.dispose();
  });
}
