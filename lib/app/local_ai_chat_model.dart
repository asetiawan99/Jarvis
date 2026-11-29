import '../domain/ai/model_command.dart';
import 'chat_controller.dart';
import 'local_ai_controller.dart';

/// Menghubungkan chat dengan model aktif di Pengaturan → AI Lokal.
class LocalAiChatModel implements ChatModel {
  LocalAiChatModel(this.ai);

  final LocalAiController ai;

  @override
  bool get available => ai.modelUsable && !ai.inferring;

  @override
  Future<ModelCommand?> propose(String text) async {
    final raw = await ai.runJson(
      system: assistantSystemPrompt,
      user: text,
      schema: assistantSchema,
    );
    return ModelCommand.parse(raw);
  }

  @override
  void cancel() => ai.cancelInference();
}
