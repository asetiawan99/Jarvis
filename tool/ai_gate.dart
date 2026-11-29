// Gerbang mutu asisten di laptop: ±1000 perintah berlabel (100 asli +
// variasi) lewat pola dan model lokal (runtime, prompt, dan skema sama
// dengan aplikasi).
//
//   dart run tool/ai_gate.dart path/ke/model.gguf [jumlah]
//
// [jumlah] opsional: contoh acak tetap (mis. 200) seperti panel di HP.
import 'dart:io';

import 'package:jarvis/domain/ai/assistant_gate.dart';
import 'package:jarvis/domain/ai/gate_variations.dart';
import 'package:jarvis/domain/ai/local_ai_ports.dart';
import 'package:jarvis/domain/ai/model_command.dart';
import 'package:jarvis/domain/chat_actions.dart';
import 'package:jarvis/domain/chat_interpreter.dart';
import 'package:jarvis/platform/llamadart_runtime.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('pakai: dart run tool/ai_gate.dart model.gguf');
    exit(64);
  }
  final cases = args.length > 1
      ? sampleGateCases(int.parse(args[1]))
      : allGateCases;
  final runtime = LlamadartRuntime();
  final sw = Stopwatch()..start();
  await runtime.load(args.first);
  stdout.writeln('Muat model: ${sw.elapsedMilliseconds} ms');

  // Panggil model hanya untuk pesan yang tidak yakin bagi pola (sama
  // seperti chat); catat waktu tiap panggilan.
  final outputs = <String, ModelCommand?>{};
  final times = <int>[];
  for (final c in cases) {
    final parsed = interpret(c.text, gateNow);
    if (parseAction(c.text, gateNow) != null ||
        patternConfident(c.text, parsed)) {
      continue;
    }
    sw
      ..reset()
      ..start();
    final raw = await runtime.generateJson(
      system: assistantSystemPrompt,
      user: c.text,
      schema: assistantSchema,
      cancel: CancelToken(),
    );
    times.add(sw.elapsedMilliseconds);
    outputs[c.text] = ModelCommand.parse(raw);
  }
  final r = runGate(model: (t) => outputs[t], cases: cases);
  times.sort();
  int pct(double p) => times.isEmpty
      ? 0
      : times[(times.length * p).floor().clamp(0, times.length - 1)];
  stdout
    ..writeln('Panggilan model: ${times.length} dari ${cases.length}')
    ..writeln('Waktu per panggilan: p50 ${pct(0.5)} ms, p95 ${pct(0.95)} ms')
    ..writeln(
      'Kasus lengkap benar: ${r.completeCorrect}/${r.completeTotal} '
      '(${(r.accuracy * 100).toStringAsFixed(0)}%)',
    )
    ..writeln('Tebakan pada kasus kurang informasi: ${r.guesses}')
    ..writeln('LULUS GERBANG: ${r.passes ? 'YA' : 'TIDAK'}');
  for (final f in r.failures()) {
    stdout.writeln('  gagal: $f');
  }
  await runtime.unload();
  exit(0);
}
