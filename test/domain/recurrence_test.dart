import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/models.dart';
import 'package:jarvis/domain/recurrence.dart';

void main() {
  group('expandStarts', () {
    test('tidak berulang menghasilkan satu kemunculan', () {
      final first = DateTime(2026, 11, 28, 8);
      expect(expandStarts(first, RepeatRule.none, horizon: DateTime(2027)), [
        first,
      ]);
    });

    test('harian dengan interval 2', () {
      final starts = expandStarts(
        DateTime(2026, 11, 28, 8),
        const RepeatRule(frequency: RepeatFrequency.daily, interval: 2),
        horizon: DateTime(2026, 12, 4),
      );
      expect(starts.map((d) => d.day), [28, 30, 2, 4]);
      expect(starts.every((d) => d.hour == 8), isTrue);
    });

    test('mingguan pada hari terpilih, mulai Senin', () {
      final starts = expandStarts(
        DateTime(2026, 11, 24, 16, 30), // Selasa
        const RepeatRule(
          frequency: RepeatFrequency.weekly,
          weekdays: {DateTime.tuesday, DateTime.saturday},
        ),
        horizon: DateTime(2026, 12, 6),
      );
      expect(starts.map((d) => d.day), [24, 28, 1, 5]);
    });

    test('bulanan tanggal 31 melewati bulan tanpa tanggal 31', () {
      final starts = expandStarts(
        DateTime(2027, 1, 31, 9),
        const RepeatRule(frequency: RepeatFrequency.monthly),
        horizon: DateTime(2027, 8, 1),
      );
      expect(starts.map((d) => d.month), [1, 3, 5, 7]);
      expect(starts.every((d) => d.day == 31), isTrue);
    });

    test('29 Februari tahunan hanya pada tahun kabisat', () {
      final starts = expandStarts(
        DateTime(2028, 2, 29, 7),
        const RepeatRule(frequency: RepeatFrequency.yearly),
        horizon: DateTime(2037),
      );
      expect(starts.map((d) => d.year), [2028, 2032, 2036]);
    });

    test('menghormati tanggal akhir (inklusif)', () {
      final starts = expandStarts(
        DateTime(2026, 11, 27, 10),
        RepeatRule(
          frequency: RepeatFrequency.weekly,
          until: DateTime(2026, 12, 11),
        ),
        horizon: DateTime(2027),
      );
      expect(starts.map((d) => d.day), [27, 4, 11]);
    });

    test('dibatasi max', () {
      final starts = expandStarts(
        DateTime(2026, 1, 1, 8),
        const RepeatRule(frequency: RepeatFrequency.daily),
        horizon: DateTime(2030),
        max: 10,
      );
      expect(starts, hasLength(10));
    });
  });

  test('skipNotice menjelaskan bulan yang dilewati', () {
    final spec = EventSpec(
      title: 'Bayar',
      start: DateTime(2027, 1, 30, 9),
      repeat: const RepeatRule(frequency: RepeatFrequency.monthly),
    );
    expect(skipNotice(spec), contains('tanggal 30'));
    expect(skipNotice(spec.copyWith(start: DateTime(2027, 1, 15))), isNull);
  });
}
