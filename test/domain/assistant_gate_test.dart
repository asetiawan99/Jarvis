import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis/domain/ai/assistant_gate.dart';

void main() {
  test('100 perintah berlabel, pembagian kategori', () {
    expect(gateCases, hasLength(100));
    final complete = gateCases.where((c) => c.complete).length;
    expect(complete, 75);
  });

  test('pola saja: tidak pernah menebak, akurasi kasus lengkap', () {
    final r = runGate();
    // ignore: avoid_print
    print(
      'Pola saja: ${r.completeCorrect}/${r.completeTotal} benar '
      '(${(r.accuracy * 100).toStringAsFixed(0)}%), tebakan ${r.guesses}',
    );
    for (final f in r.failures()) {
      // ignore: avoid_print
      print('  gagal: $f');
    }
    expect(r.guesses, 0, reason: 'kasus kurang informasi wajib bertanya');
    expect(r.passes, isTrue, reason: 'PRD §12: ≥ 90% dan 0 tebakan');
  });
}
