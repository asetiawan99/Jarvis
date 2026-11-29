import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/app/chat_controller.dart';
import 'package:jarvis/data/sqlite_agenda_repository.dart';
import 'package:jarvis/domain/chat_actions.dart';
import 'package:jarvis/domain/chat_models.dart';
import 'package:jarvis/domain/clock.dart';
import 'package:jarvis/domain/models.dart';

import '../sqlite_test_helpers.dart';

void main() {
  setUpAll(initSqliteForTests);

  // Sabtu, 28 November 2026 pukul 09.00.
  final clock = FixedClock(DateTime(2026, 11, 28, 9));
  late SqliteAgendaRepository repo;
  late ChatController chat;

  setUp(() async {
    final db = await openTestDatabase();
    addTearDown(db.close);
    repo = SqliteAgendaRepository(db, clock);
    chat = ChatController(
      clock: clock,
      repository: repo,
      processingDelay: Duration.zero,
    );
  });

  /// Kirim pesan lalu tunggu balasan asisten (database berjalan async).
  Future<void> say(String text) async {
    final before = chat.messages.length;
    chat.send(text);
    for (var i = 0; i < 400; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      if (chat.messages.length > before + 1 && !chat.isProcessing) return;
    }
  }

  ActionDraft lastDraft() =>
      chat.draft(chat.messages.lastWhere((m) => m.draftId != null).draftId!)!;

  Future<List<Occurrence>> agenda() =>
      repo.occurrencesBetween(DateTime(2026, 11, 1), DateTime(2027, 1, 31));

  group('pengurai tindakan', () {
    final now = clock.now();
    test('jenis, target, dan waktu baru', () {
      final a = parseAction('ubah rapat tim jadi jam 10 pagi', now)!;
      expect(
        (a.kind, a.query, a.resolvedNewHour),
        (ActionKind.edit, 'rapat tim', 10),
      );
      final b = parseAction('pindahkan rapat besok ke lusa', now)!;
      expect(b.targetDate, DateTime(2026, 11, 29));
      expect(b.newDate, DateTime(2026, 11, 30));
      final c = parseAction('tunda 30 menit', now)!;
      expect(
        (c.kind, c.snooze, c.refersBack),
        (ActionKind.snooze, const Duration(minutes: 30), true),
      );
      expect(parseAction('batalkan yang tadi', now)!.refersBack, isTrue);
      expect(
        parseAction('tandai servis motor selesai', now)!.query,
        'servis motor',
      );
      expect(
        parseAction('servis motor sudah selesai', now)!.kind,
        ActionKind.done,
      );
      expect(parseAction('besok jam 8 pagi rapat', now), isNull);
      expect(parseAction('agenda besok', now), isNull);
    });
  });

  test('buat lalu "ubah yang tadi jadi jam 10" memakai konteks', () async {
    await say('ingatkan rapat tim besok jam 8 pagi');
    await chat.saveDraft(lastDraft().id);
    await say('ubah yang tadi jadi jam 10 pagi');
    final d = lastDraft();
    expect(d.action, ActionKind.edit);
    expect(d.previous!.start, DateTime(2026, 11, 29, 8));
    expect(d.spec.start, DateTime(2026, 11, 29, 10));
    expect(
      (await agenda()).single.start,
      DateTime(2026, 11, 29, 8),
      reason: 'belum berubah sebelum Jalankan',
    );
    expect(await chat.saveDraft(d.id), isTrue);
    expect(chat.draft(d.id)!.status, DraftStatus.applied);
    expect((await agenda()).single.start, DateTime(2026, 11, 29, 10));
  });

  test('jam ambigu saat ubah ditanyakan, lalu dijawab', () async {
    await repo.createEvent(
      EventSpec(title: 'Servis motor', start: DateTime(2026, 11, 29, 9)),
    );
    await say('geser servis motor ke jam 3');
    expect(chat.messages.last.text, 'Jam 3 pagi atau malam?');
    await say('sore');
    expect(lastDraft().spec.start, DateTime(2026, 11, 29, 15));
  });

  test('lebih dari satu cocok: tampil pilihan', () async {
    await repo.createEvent(
      EventSpec(title: 'Rapat tim', start: DateTime(2026, 11, 29, 8)),
    );
    await repo.createEvent(
      EventSpec(title: 'Rapat proker', start: DateTime(2026, 11, 30, 13)),
    );
    await say('batalkan rapat');
    final choices = chat.messages.last.quickReplies;
    expect(choices, hasLength(2));
    expect(choices.first, startsWith('Rapat tim'));
    await say(choices[1]);
    final d = lastDraft();
    expect((d.action, d.spec.title), (ActionKind.delete, 'Rapat proker'));
    await chat.saveDraft(d.id);
    expect((await agenda()).map((o) => o.title), ['Rapat tim']);
  });

  test('tandai selesai dan tunda', () async {
    await repo.createEvent(
      EventSpec(title: 'Minum obat', start: DateTime(2026, 11, 28, 9)),
    );
    await say('tunda minum obat 15 menit');
    final s = lastDraft();
    expect(s.action, ActionKind.snooze);
    expect(s.snoozeUntil, DateTime(2026, 11, 28, 9, 15));
    await chat.saveDraft(s.id);
    expect((await agenda()).single.snoozedUntil, DateTime(2026, 11, 28, 9, 15));

    await say('minum obat sudah selesai');
    final d = lastDraft();
    expect(d.action, ActionKind.done);
    await chat.saveDraft(d.id);
    expect((await agenda()).single.isDone, isTrue);

    // Sudah tidak aktif: tidak ada yang cocok.
    await say('batalkan minum obat');
    expect(chat.messages.last.text, contains('Tidak ada kegiatan aktif'));
  });

  test('rangkaian: cakupan dan jumlah sebelum batal', () async {
    await repo.createEvent(
      EventSpec(
        title: 'Kuliah basis data',
        start: DateTime(2026, 11, 30, 8),
        repeat: const RepeatRule(
          frequency: RepeatFrequency.weekly,
          weekdays: {DateTime.monday},
        ),
      ),
    );
    await say('batalkan kuliah basis data');
    final d = lastDraft();
    expect(d.recurring, isTrue);
    expect(d.scope, EditScope.thisOccurrence);
    expect(d.seriesCount, greaterThan(4));
    chat.setDraftScope(d.id, EditScope.wholeSeries);
    await chat.saveDraft(d.id);
    expect(await agenda(), isEmpty);
    expect(chat.messages.last.text, contains('kemunculan'));
  });

  test('"Jangan" tidak mengubah apa pun; tak ada target = tanya', () async {
    await say('batalkan');
    expect(chat.messages.last.text, contains('Kegiatan yang mana'));
    await repo.createEvent(
      EventSpec(title: 'Rapat tim', start: DateTime(2026, 11, 29, 8)),
    );
    await say('batalkan rapat tim');
    final d = lastDraft();
    chat.cancelDraft(d.id);
    expect(chat.messages.last.text, contains('Tidak ada yang berubah'));
    expect(await agenda(), hasLength(1));
  });

  test('ekspor kalimat chat: hanya kalimat pengguna, satu per baris', () async {
    await say('besok jam 7 pagi rapat koordinasi');
    await say('apa saja agendaku besok?');
    final out = chat.exportUserSentences().split('\n');
    expect(out, [
      'besok jam 7 pagi rapat koordinasi',
      'apa saja agendaku besok?',
    ]);
  });

  test('kategori dan jenis pengingat dari kata kunci', () async {
    await say('ingatkan rakor besok jam 7 pagi');
    final draft = lastDraft();
    expect(draft.spec.category, Category.rapatKoordinasi);
    expect(draft.spec.alert, AlertType.alarm);
  });
}
