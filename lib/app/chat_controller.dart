import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/agenda_repository.dart';
import '../domain/chat_interpreter.dart';
import '../domain/chat_models.dart';
import '../domain/clock.dart';
import '../domain/models.dart';
import '../presentation/format/id_format.dart';

/// Alur chat Tahap A (SIMULASI, tanpa model AI):
/// pesan → pengenal pola → klarifikasi → draf → konfirmasi Simpan → repository.
///
/// Status yang ditampilkan selalu faktual: "Tersimpan" hanya setelah
/// repository berhasil menyimpan (PRD §4, §11).
class ChatController extends ChangeNotifier {
  ChatController({
    required this.clock,
    required this.repository,
    this.processingDelay = const Duration(milliseconds: 500),
  }) {
    _greet();
  }

  final Clock clock;
  final AgendaRepository repository;
  final Duration processingDelay;

  final List<ChatMessage> _messages = [];
  final Map<String, ActionDraft> _drafts = {};
  final Set<String> _saving = {};
  Interpretation? _pending;
  Timer? _timer;
  int _seq = 0;

  List<ChatMessage> get messages => List.unmodifiable(_messages);

  ActionDraft? draft(String id) => _drafts[id];

  bool get isProcessing => _timer?.isActive ?? false;

  bool isSaving(String draftId) => _saving.contains(draftId);

  /// Ada draf yang belum disimpan/dibatalkan: peringatkan sebelum keluar.
  bool get hasPendingDraft =>
      _drafts.values.any((d) => d.status == DraftStatus.pending);

  String _id() => 'm${_seq++}';

  void _add(
    ChatRole role,
    String text, {
    String? draftId,
    List<String> quickReplies = const [],
    List<Occurrence> listing = const [],
    bool offerForm = false,
  }) {
    _messages.add(
      ChatMessage(
        id: _id(),
        role: role,
        text: text,
        time: clock.now(),
        draftId: draftId,
        quickReplies: quickReplies,
        listing: listing,
        offerForm: offerForm,
      ),
    );
  }

  void _greet() {
    _add(
      ChatRole.assistant,
      'Halo! Tulis kegiatanmu, misalnya "Besok jam 8 pagi inspeksi SP 21". '
      'Aku akan menampilkan draf dulu sebelum menyimpan.',
    );
  }

  void send(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || isProcessing) return;
    _add(ChatRole.user, trimmed);
    _timer = Timer(processingDelay, () {
      _timer = null;
      unawaited(_respond(trimmed));
    });
    notifyListeners();
  }

  /// Membatalkan proses yang sedang berjalan (PRD §7 UI-02).
  void cancelProcessing() {
    if (!isProcessing) return;
    _timer?.cancel();
    _timer = null;
    _add(ChatRole.assistant, 'Proses dibatalkan.');
    notifyListeners();
  }

  void showCreateHelp() {
    _add(
      ChatRole.assistant,
      'Tulis nama kegiatan, tanggal, dan jamnya. Contoh: '
      '"Lusa jam 19.00 belajar basis data". Atau isi lewat formulir.',
      offerForm: true,
    );
    notifyListeners();
  }

  Future<void> _respond(String text) async {
    final now = clock.now();
    final parsed = interpret(text, now);

    if (parsed.intent == ChatIntent.query) {
      await _answerQuery(parsed.date!);
      return;
    }

    if (parsed.intent == ChatIntent.unknown && _pending == null) {
      _add(
        ChatRole.assistant,
        'Maaf, simulasi ini baru memahami pembuatan pengingat dan melihat '
        'agenda. Coba sebutkan kegiatan, tanggal, dan jam, atau pakai formulir.',
        offerForm: true,
      );
      notifyListeners();
      return;
    }

    final merged = _pending == null
        ? parsed
        : _pending!.mergeAnswer(parsed, text);
    final question = merged.nextQuestion();
    if (question != null) {
      _pending = merged;
      _add(
        ChatRole.assistant,
        question.question,
        quickReplies: question.quickReplies,
      );
      notifyListeners();
      return;
    }

    _pending = null;
    final spec = merged.toSpec(zoneLabel: clock.zoneLabel);
    final draft = ActionDraft(id: 'd${_seq++}', spec: spec);
    _drafts[draft.id] = draft;
    _add(
      ChatRole.assistant,
      'Periksa pengingat ini dulu, ya.',
      draftId: draft.id,
    );
    notifyListeners();
  }

  Future<void> _answerQuery(DateTime date) async {
    final day = dateOnly(date);
    final items = await repository.occurrencesBetween(
      day,
      DateTime(day.year, day.month, day.day + 1),
    );
    final label = IdFormat.relativeDay(day, clock.now());
    _add(
      ChatRole.assistant,
      items.isEmpty
          ? 'Tidak ada kegiatan pada $label.'
          : '${items.length} kegiatan pada $label:',
      listing: items,
    );
    notifyListeners();
  }

  /// Mengganti isi draf setelah "Ubah" di formulir.
  void updateDraft(String draftId, EventSpec spec) {
    final d = _drafts[draftId];
    if (d == null || d.status != DraftStatus.pending) return;
    _drafts[draftId] = d.copyWith(spec: spec);
    notifyListeners();
  }

  /// Menyimpan draf ke repository. Aman terhadap ketukan ganda.
  Future<bool> saveDraft(String draftId) async {
    final d = _drafts[draftId];
    if (d == null || d.status != DraftStatus.pending) return false;
    if (!_saving.add(draftId)) return false;
    notifyListeners();
    try {
      final created = await repository.createEvent(d.spec);
      _drafts[draftId] = d.copyWith(
        status: DraftStatus.saved,
        savedOccurrenceId: created.id,
      );
      final past = created.start.isBefore(clock.now());
      _add(
        ChatRole.assistant,
        'Tersimpan di agenda: ${created.title}, '
        '${IdFormat.fullDate(created.start)} ${IdFormat.time(created.start)}. '
        '${past ? 'Waktunya sudah lewat, jadi dicatat sebagai terlewat. ' : ''}'
        'Ini data contoh; notifikasi belum aktif di Tahap A.',
      );
      return true;
    } on Object catch (e) {
      _add(ChatRole.assistant, 'Gagal menyimpan: $e. Tidak ada yang berubah.');
      return false;
    } finally {
      _saving.remove(draftId);
      notifyListeners();
    }
  }

  void cancelDraft(String draftId) {
    final d = _drafts[draftId];
    if (d == null || d.status != DraftStatus.pending) return;
    _drafts[draftId] = d.copyWith(status: DraftStatus.cancelled);
    _add(ChatRole.assistant, 'Draf dibatalkan. Tidak ada yang disimpan.');
    notifyListeners();
  }

  /// Menghapus riwayat percakapan lokal. Agenda tidak terhapus (PRD §11).
  void reset() {
    _timer?.cancel();
    _timer = null;
    _messages.clear();
    _drafts.clear();
    _pending = null;
    _greet();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
