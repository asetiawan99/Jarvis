import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/ai/assistant_gate.dart';
import 'package:jarvis/domain/ai/gate_variations.dart';

void main() {
  test('±1000 perintah: 100 asli + variasi, tanpa duplikat', () {
    expect(allGateCases.length, greaterThanOrEqualTo(1000));
    final texts = {for (final c in allGateCases) c.text};
    expect(texts.length, allGateCases.length);
  });

  test('pola saja pada ±1000 perintah', () {
    final r = runGate(cases: allGateCases);
    // ignore: avoid_print
    print(
      'Pola saja (${allGateCases.length}): ${r.completeCorrect}/'
      '${r.completeTotal} benar (${(r.accuracy * 100).toStringAsFixed(1)}%), '
      'tebakan ${r.guesses}/${r.incompleteTotal}',
    );
    final fails = r.failures();
    for (final f in fails.take(60)) {
      // ignore: avoid_print
      print('  gagal: $f');
    }
    expect(r.guesses, 0, reason: 'kasus kurang informasi wajib bertanya');
    expect(r.passes, isTrue, reason: 'PRD §12: ≥ 90% dan 0 tebakan');
  });

  test('contoh 200 untuk HP tetap sama', () {
    expect(sampleGateCases(200), hasLength(200));
    expect(
      sampleGateCases(200).map((c) => c.text),
      sampleGateCases(200).map((c) => c.text),
    );
  });
}
