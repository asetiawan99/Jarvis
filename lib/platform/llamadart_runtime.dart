import 'dart:async';

import 'package:llamadart/llamadart.dart';

import '../domain/ai/local_ai_ports.dart';

/// Runtime llama.cpp lewat llamadart (MIT). Inferensi berjalan di isolate
/// llamadart, di luar thread tampilan. Paling banyak satu model dimuat;
/// tanpa jaringan: model dimuat dari path file lokal.
class LlamadartRuntime implements ModelRuntime {
  LlamadartRuntime({this.contextSize = 2048, this.threads});

  /// Konteks pendek cukup untuk satu perintah + contoh (PRD §11).
  final int contextSize;

  /// Null = bawaan llamadart.
  final int? threads;

  LlamaEngine? _engine;
  bool _loaded = false;

  LlamaEngine get _e => _engine ??= LlamaEngine(LlamaBackend());

  @override
  Future<void> load(String path) async {
    await unload();
    await _e.setModel(
      LlamaModel(ModelSource.path(path)),
      params: ModelParams(
        contextSize: contextSize,
        device: ComputeDevice.cpu,
        numberOfThreads: threads ?? 0,
      ),
    );
    _loaded = true;
  }

  @override
  Future<void> unload() async {
    final e = _engine;
    if (e == null || !_loaded) return;
    _loaded = false;
    try {
      e.cancelGeneration();
    } on Object {
      // Tidak ada generasi berjalan.
    }
    await e.unloadModel();
  }

  @override
  Future<String> generateJson({
    required String system,
    required String user,
    required Map<String, Object?> schema,
    required CancelToken cancel,
    int maxTokens = 160,
  }) async {
    if (!_loaded) throw StateError('Model belum dimuat.');
    final e = _e;
    if (cancel.isCancelled) throw const InferenceCancelled();
    final sub = cancel.whenCancelled.then((_) {
      try {
        e.cancelGeneration();
      } on Object {
        // Abaikan.
      }
    });
    unawaited(sub);
    final text = await e
        .create(
          [
            LlamaChatMessage.fromText(role: LlamaChatRole.system, text: system),
            LlamaChatMessage.fromText(role: LlamaChatRole.user, text: user),
          ],
          params: GenerationParams(maxTokens: maxTokens, temp: 0, topK: 1),
          enableThinking: false,
          responseFormat: {
            'type': 'json_schema',
            'json_schema': {'schema': schema},
          },
        )
        .text();
    if (cancel.isCancelled) throw const InferenceCancelled();
    return text;
  }
}
