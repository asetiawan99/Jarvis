// Uji cepat model lokal di laptop (bukan bagian aplikasi).
//
// Memuat file GGUF dengan runtime yang sama (llamadart), mengirim perintah
// contoh lewat prompt + skema JSON yang sama dengan chat, lalu mencetak
// keluaran mentah, hasil validasi aplikasi, dan waktu.
//
//   dart run tool/ai_smoke.dart path/ke/model.gguf
import 'dart:io';

import 'package:jarvis/domain/ai/local_ai_ports.dart';
import 'package:jarvis/domain/ai/model_command.dart';
import 'package:jarvis/domain/chat_interpreter.dart';
import 'package:jarvis/platform/llamadart_runtime.dart';

const samples = [
  'besok jam 7 pagi rapat tim',
  'tolong ingetin aku beli obat buat ibu lusa jam 4 sore',
  'nanti malam jam 8 nonton bareng teman',
  'apa saja agendaku besok?',
  'jadwal hari ini apa aja',
  'senin depan kuliah basis data jam 10 pagi',
  'servis motor tanggal 5 desember jam 9 pagi',
  'aku mau olahraga',
  'besok jam 8 ketemu dosen',
  'lusa ada inspeksi SP 21 jam 13.30',
  'hai apa kabar',
  'catat ya, rapat evaluasi proker hari rabu jam 2 siang',
];

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('pakai: dart run tool/ai_smoke.dart model.gguf');
    exit(64);
  }
  final now = DateTime(2026, 11, 28, 9);
  final runtime = LlamadartRuntime();
  final sw = Stopwatch()..start();
  await runtime.load(args.first);
  stdout.writeln('Muat model: ${sw.elapsedMilliseconds} ms');
  final times = <int>[];
  for (final text in samples) {
    sw
      ..reset()
      ..start();
    final raw = await runtime.generateJson(
      system: assistantSystemPrompt,
      user: text,
      schema: assistantSchema,
      cancel: CancelToken(),
    );
    final ms = sw.elapsedMilliseconds;
    times.add(ms);
    final cmd = ModelCommand.parse(raw);
    final i = cmd?.toInterpretation(text, now);
    final summary = i == null
        ? 'TIDAK SAH'
        : i.intent == ChatIntent.query
        ? 'query ${i.date}'
        : i.intent == ChatIntent.create
        ? 'create "${i.title}" ${i.date} jam=${i.resolvedHour ?? '?'}'
              ':${i.minute} ${i.nextQuestion()?.question ?? 'LENGKAP'}'
        : 'unknown';
    stdout.writeln('[$ms ms] $text\n   model: $raw\n   app:   $summary');
  }
  times.sort();
  stdout.writeln(
    'p50 ${times[times.length ~/ 2]} ms, '
    'p95 ${times[(times.length * 0.95).floor().clamp(0, times.length - 1)]} ms',
  );
  await runtime.unload();
  exit(0);
}
