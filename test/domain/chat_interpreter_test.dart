import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/chat_interpreter.dart';
import 'package:jarvis/domain/models.dart';

void main() {
  final now = DateTime(2026, 11, 27, 7); // Jumat

  test(
    '"Besok jam 8 ingatkan inspeksi SP 21" meminta klarifikasi pagi/malam',
    () {
      final r = interpret('Besok jam 8 ingatkan inspeksi SP 21', now);
      expect(r.intent, ChatIntent.create);
      expect(r.title, 'Inspeksi SP 21');
      expect(r.date, DateTime(2026, 11, 28));
      expect(r.hour, 8);
      expect(r.hourAmbiguous, isTrue);
      expect(r.isComplete, isFalse);
      final q = r.nextQuestion()!;
      expect(q.question, 'Jam 8 pagi atau malam?');
      expect(q.quickReplies, ['Pagi (08.00)', 'Malam (20.00)']);
      expect(r.category, Category.pekerjaan);
    },
  );

  test('jawaban "Pagi (08.00)" melengkapi draf', () {
    final pending = interpret('Besok jam 8 ingatkan inspeksi SP 21', now);
    final answer = interpret('Pagi (08.00)', now);
    final merged = pending.mergeAnswer(answer, 'Pagi (08.00)');
    expect(merged.isComplete, isTrue);
    final spec = merged.toSpec(zoneLabel: 'WITA');
    expect(spec.start, DateTime(2026, 11, 28, 8));
    expect(spec.title, 'Inspeksi SP 21');
  });

  test('jam 24-an dan bagian hari tidak perlu klarifikasi', () {
    expect(
      interpret('lusa jam 19.30 belajar basis data', now).isComplete,
      isTrue,
    );
    final r = interpret('besok jam 7 malam rapat tim', now);
    expect(r.resolvedHour, 19);
    expect(r.isComplete, isTrue);
    expect(r.category, Category.pekerjaan);
  });

  test('tanpa tanggal ditanyakan, tidak ditebak', () {
    final r = interpret('jam 9 pagi olahraga', now);
    expect(r.date, isNull);
    expect(r.nextQuestion()!.question, 'Untuk tanggal berapa?');
  });

  test('tanpa jam ditanyakan', () {
    final r = interpret('besok ingatkan bayar listrik', now);
    expect(r.hour, isNull);
    expect(r.nextQuestion()!.question, startsWith('Jam berapa?'));
  });

  test('nama hari mengarah ke hari itu berikutnya', () {
    expect(
      interpret('senin jam 10 pagi kuliah', now).date,
      DateTime(2026, 11, 30),
    );
    expect(
      interpret('jumat jam 10 pagi kuliah', now).date,
      DateTime(2026, 12, 4),
    );
  });

  test('"Agenda besok" adalah permintaan read-only', () {
    final r = interpret('Agenda besok', now);
    expect(r.intent, ChatIntent.query);
    expect(r.date, DateTime(2026, 11, 28));
  });

  test('pesan tanpa isi dikenali sebagai tidak dipahami', () {
    expect(interpret('ya', now).intent, ChatIntent.unknown);
  });

  test('resolveHour', () {
    expect(resolveHour(8, null), isNull);
    expect(resolveHour(8, DayPeriod.pagi), 8);
    expect(resolveHour(12, DayPeriod.pagi), 0);
    expect(resolveHour(1, DayPeriod.siang), 13);
    expect(resolveHour(4, DayPeriod.sore), 16);
    expect(resolveHour(12, DayPeriod.malam), isNull);
    expect(resolveHour(20, null), 20);
    expect(resolveHour(0, null), 0);
  });
}
