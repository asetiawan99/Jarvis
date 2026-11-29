import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/ai/assistant_gate.dart';
import '../domain/ai/gate_variations.dart';
import '../domain/ai/model_command.dart';
import '../domain/chat_actions.dart';
import '../domain/chat_interpreter.dart';
import 'local_ai_controller.dart';

/// Menjalankan gerbang (contoh acak tetap 200 dari ±1000 perintah) dengan model aktif (Alat
/// pengembang). Model hanya dipanggil untuk pesan yang tidak yakin bagi
/// pola, sama seperti chat. Tidak menyentuh agenda.
class AiGateRunner extends ChangeNotifier {
  /// Jumlah perintah yang diuji di HP (agar waktunya wajar).
  static const int deviceSample = 200;

  /// Contoh tetap dari gerbang ±1000 perintah.
  final List<GateCase> cases = sampleGateCases(deviceSample);

  AiGateRunner(this.ai);

  final LocalAiController ai;

  bool running = false;
  int done = 0;
  int calls = 0;
  int timeouts = 0;
  final List<int> times = [];
  GateResult? result;
  String? error;
  bool _stop = false;

  int percentile(double p) {
    if (times.isEmpty) return 0;
    final s = [...times]..sort();
    return s[(s.length * p).floor().clamp(0, s.length - 1)];
  }

  void stop() => _stop = true;

  Future<void> run() async {
    if (running) return;
    running = true;
    _stop = false;
    done = 0;
    calls = 0;
    timeouts = 0;
    times.clear();
    result = null;
    error = null;
    notifyListeners();
    final outputs = <String, ModelCommand?>{};
    try {
      for (final c in cases) {
        if (_stop) break;
        final parsed = interpret(c.text, gateNow);
        if (parseAction(c.text, gateNow) == null &&
            !patternConfident(c.text, parsed)) {
          final sw = Stopwatch()..start();
          try {
            final raw = await ai.runJson(
              system: assistantSystemPrompt,
              user: c.text,
              schema: assistantSchema,
            );
            outputs[c.text] = ModelCommand.parse(raw);
          } on TimeoutException {
            timeouts++;
          }
          times.add(sw.elapsedMilliseconds);
          calls++;
        }
        done++;
        notifyListeners();
      }
      result = runGate(model: (t) => outputs[t], cases: cases);
    } on Object catch (e) {
      error = '$e';
    } finally {
      running = false;
      notifyListeners();
    }
  }
}
