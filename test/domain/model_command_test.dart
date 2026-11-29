import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/ai/model_catalog.dart';
import 'package:jarvis/domain/ai/model_command.dart';
import 'package:jarvis/domain/chat_interpreter.dart';
import 'package:jarvis/domain/models.dart';

void main() {
  final now = DateTime(2026, 11, 28, 9); // Sabtu

  group('ModelCommand', () {
    test('JSON tidak sah atau intent di luar daftar ditolak', () {
      expect(ModelCommand.parse('bukan json'), isNull);
      expect(ModelCommand.parse('[1,2]'), isNull);
      expect(ModelCommand.parse('{"intent":"hapus_semua"}'), isNull);
      final c = ModelCommand.parse(
        '{"intent":"create","title":"Rapat\\nK3","date":"besok",'
        '"time":"jam 7 pagi","category":"pekerjaan","x":1}',
      )!;
      expect(c.title, 'Rapat K3');
      expect(c.category, Category.pekerjaan);
    });

    test('tanggal relatif dihitung aplikasi, bukan model', () {
      const c = ModelCommand(
        intent: ChatIntent.create,
        title: 'rapat tim',
        date: 'besok',
        time: '19.30',
      );
      final i = c.toInterpretation('rapat tim besok 19.30', now);
      expect(i.date, DateTime(2026, 11, 29));
      expect((i.resolvedHour, i.minute), (19, 30));
      expect(i.title, 'Rapat tim');
      expect(i.isComplete, isTrue);
    });

    test('waktu yang tidak ditulis pengguna dibuang (anti mengarang)', () {
      const c = ModelCommand(
        intent: ChatIntent.create,
        title: 'Servis motor',
        date: 'senin',
        time: 'jam 10 pagi',
      );
      final i = c.toInterpretation('servis motor ya', now);
      expect(i.date, isNull);
      expect(i.hour, isNull);
      expect(i.nextQuestion()!.question, 'Untuk tanggal berapa?');
    });

    test('"jam 8" tanpa pagi/malam tetap ditanyakan', () {
      const c = ModelCommand(
        intent: ChatIntent.create,
        title: 'Belajar',
        date: 'lusa',
        time: 'jam 8',
      );
      final i = c.toInterpretation('lusa belajar jam 8', now);
      expect(i.hourAmbiguous, isTrue);
      expect(i.nextQuestion()!.question, 'Jam 8 pagi atau malam?');
    });

    test('query memakai tanggal dari pesan', () {
      const c = ModelCommand(intent: ChatIntent.query, date: 'lusa');
      final i = c.toInterpretation('apa saja yang ada lusa', now);
      expect(i.intent, ChatIntent.query);
      expect(i.date, DateTime(2026, 11, 30));
    });
  });

  group('pengenal pola: tanggal eksplisit', () {
    test('"5 Desember", "tanggal 3", tahun depan bila sudah lewat', () {
      final a = interpret('ingatkan rapat 5 desember jam 9 pagi', now);
      expect(a.date, DateTime(2026, 12, 5));
      expect(a.title, 'Rapat');
      expect(
        interpret('tanggal 3 jam 10 pagi servis', now).date,
        DateTime(2026, 12, 3),
      );
      expect(
        interpret('2 januari jam 8 pagi ujian', now).date,
        DateTime(2027, 1, 2),
      );
      expect(
        patternConfident('ingatkan rapat 5 desember jam 9 pagi', a),
        isTrue,
      );
      final b = interpret('rapat tim besok jam 7 pagi', now);
      expect(patternConfident('rapat tim besok jam 7 pagi', b), isFalse);
    });
  });

  test('katalog: versi terkunci, checksum dan ukuran lengkap', () {
    expect(modelCatalog.map((m) => m.tier), ModelTier.values);
    for (final m in modelCatalog) {
      expect(m.revision, matches(RegExp(r'^[0-9a-f]{40}$')));
      expect(m.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(m.sizeBytes, greaterThan(300000000));
      expect(m.downloadUrl.toString(), contains('/resolve/${m.revision}/'));
      expect(m.license, 'Apache-2.0');
    }
    expect(modelCatalog.where((m) => m.recommended).single.name, 'Qwen3-0.6B');
    expect(
      modelCatalog.where((m) => m.experimental).single.name,
      'Qwen3-4B-Instruct-2507',
    );
    expect(formatBytes(484219808), '484 MB');
    expect(formatBytes(1282439264), '1,28 GB');
  });
}
