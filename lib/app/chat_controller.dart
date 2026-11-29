import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/agenda_repository.dart';
import '../domain/ai/local_ai_ports.dart';
import '../domain/ai/model_command.dart';
import '../domain/chat_interpreter.dart';
import '../domain/chat_models.dart';
import '../domain/clock.dart';
import '../domain/models.dart';
import '../domain/spec_json.dart';
import '../presentation/format/id_format.dart';

/// Isi riwayat chat yang disimpan lokal.
class ChatTranscript {
  const ChatTranscript({required this.messages, required this.drafts});

  final List<Map<String, Object?>> messages;
  final List<Map<String, Object?>> drafts;
}

/// Penyimpanan riwayat chat (SQLite di aplikasi, tidak ada di test).
abstract interface class ChatStore {
  Future<ChatTranscript?> load();

  Future<void> save(ChatTranscript transcript);
}

/// Model lokal untuk chat (Pengaturan → AI Lokal). Hanya MENGUSULKAN
/// keluaran terstruktur; aplikasi memvalidasi dan pengguna mengonfirmasi.
abstract interface class ChatModel {
  /// Ada model aktif yang boleh dicoba (gagal tetap jatuh ke pola/formulir).
  bool get available;

  /// Usulan terstruktur, atau null bila keluaran model tidak sah.
  /// Melempar [TimeoutException] (20 detik) atau [InferenceCancelled].
  Future<ModelCommand?> propose(String text);

  void cancel();
}

/// Alur chat (PRD §11): pesan → pengenal pola → model lokal bila pola tidak
/// paham dan model tersedia → validasi → klarifikasi → draf → konfirmasi
/// Simpan → repository.
///
/// Status yang ditampilkan selalu faktual: "Tersimpan" hanya setelah
/// repository berhasil menyimpan (PRD §4, §11).
class ChatController extends ChangeNotifier {
  ChatController({
    required this.clock,
    required this.repository,
    this.processingDelay = const Duration(milliseconds: 500),
    this.store,
    this.model,
  }) {
    _greet();
  }

  /// Null = tanpa model lokal (pemahaman pola dan formulir saja).
  final ChatModel? model;
  bool _modelBusy = false;

  /// Sedang menunggu model lokal.
  bool get modelBusy => _modelBusy;

  final Clock clock;
  final AgendaRepository repository;
  final Duration processingDelay;

  /// Null pada test: riwayat hanya di memori.
  final ChatStore? store;

  /// Riwayat yang disimpan dibatasi agar database tetap kecil.
  static const int maxStoredMessages = 200;
  Timer? _persistTimer;
  bool _restoring = false;

  final List<ChatMessage> _messages = [];
  final Map<String, ActionDraft> _drafts = {};
  final Set<String> _saving = {};
  Interpretation? _pending;
  bool _pendingFromModel = false;
  Timer? _timer;
  int _seq = 0;

  List<ChatMessage> get messages => List.unmodifiable(_messages);

  ActionDraft? draft(String id) => _drafts[id];

  bool get isProcessing => (_timer?.isActive ?? false) || _modelBusy;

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

  @override
  void notifyListeners() {
    super.notifyListeners();
    _schedulePersist();
  }

  void _schedulePersist() {
    if (store == null || _restoring) return;
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(_persist());
    });
  }

  Future<void> _persist() async {
    final s = store;
    if (s == null) return;
    final keep = _messages.length > maxStoredMessages
        ? _messages.sublist(_messages.length - maxStoredMessages)
        : _messages;
    final draftIds = {for (final m in keep) m.draftId}..remove(null);
    try {
      await s.save(
        ChatTranscript(
          messages: [for (final m in keep) _encodeMessage(m)],
          drafts: [
            for (final d in _drafts.values)
              if (draftIds.contains(d.id)) _encodeDraft(d),
          ],
        ),
      );
    } on Object {
      // Riwayat chat bukan sumber data jadwal; gagal simpan tidak fatal.
    }
  }

  /// Memuat riwayat chat tersimpan (dipanggil sekali saat aplikasi dibuka).
  Future<void> restore() async {
    final s = store;
    if (s == null) return;
    _restoring = true;
    try {
      final t = await s.load();
      if (t == null || t.messages.isEmpty) return;
      _messages
        ..clear()
        ..addAll(t.messages.map(_decodeMessage));
      _drafts
        ..clear()
        ..addEntries(t.drafts.map(_decodeDraft).map((d) => MapEntry(d.id, d)));
      var maxSeq = 0;
      for (final id in [..._messages.map((m) => m.id), ..._drafts.keys]) {
        final n = int.tryParse(id.substring(1)) ?? 0;
        if (n > maxSeq) maxSeq = n;
      }
      _seq = maxSeq + 1;
      super.notifyListeners();
    } on Object {
      // Riwayat rusak: mulai percakapan baru, agenda tidak terpengaruh.
    } finally {
      _restoring = false;
    }
  }

  static Map<String, Object?> _encodeMessage(ChatMessage m) => {
    'id': m.id,
    'role': m.role.name,
    'text': m.text,
    'time': localKey(m.time),
    'draftId': m.draftId,
    'quickReplies': m.quickReplies,
    'listing': [for (final o in m.listing) SpecJson.encodeOccurrence(o)],
    'offerForm': m.offerForm,
  };

  static ChatMessage _decodeMessage(Map<String, Object?> j) => ChatMessage(
    id: j['id']! as String,
    role: ChatRole.values.byName(j['role']! as String),
    text: j['text']! as String,
    time: parseLocalKey(j['time']! as String),
    draftId: j['draftId'] as String?,
    quickReplies: [
      for (final q in (j['quickReplies'] as List?) ?? const []) q as String,
    ],
    listing: [
      for (final o in (j['listing'] as List?) ?? const [])
        SpecJson.decodeOccurrence((o as Map).cast<String, Object?>()),
    ],
    offerForm: j['offerForm'] == true,
  );

  static Map<String, Object?> _encodeDraft(ActionDraft d) => {
    'id': d.id,
    'status': d.status.name,
    'savedOccurrenceId': d.savedOccurrenceId,
    'spec': SpecJson.encode(d.spec),
  };

  static ActionDraft _decodeDraft(Map<String, Object?> j) => ActionDraft(
    id: j['id']! as String,
    status: DraftStatus.values.byName(j['status']! as String),
    savedOccurrenceId: j['savedOccurrenceId'] as String?,
    spec: SpecJson.decode((j['spec']! as Map).cast<String, Object?>()),
  );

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
    if (_modelBusy) {
      // Pesan "dibatalkan" ditulis saat model berhenti.
      model?.cancel();
      return;
    }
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
    var parsed = interpret(text, now);
    var fromModel = false;
    final m = model;
    if (_pending == null &&
        m != null &&
        m.available &&
        !patternConfident(text, parsed)) {
      _modelBusy = true;
      notifyListeners();
      try {
        final cmd = await m.propose(text);
        if (cmd != null) {
          parsed = cmd.toInterpretation(text, clock.now());
          fromModel = parsed.intent != ChatIntent.unknown;
        }
      } on TimeoutException {
        _add(
          ChatRole.assistant,
          'Model lokal belum menjawab dalam 20 detik, jadi dihentikan. Isi '
          'lewat formulir, atau tulis kalimat yang lebih singkat.',
          offerForm: true,
        );
        return;
      } on InferenceCancelled {
        _add(ChatRole.assistant, 'Proses dibatalkan.');
        return;
      } on Object {
        // Model tidak bisa dipakai saat ini: tetap ke pola/formulir.
      } finally {
        _modelBusy = false;
        notifyListeners();
      }
    }

    if (parsed.intent == ChatIntent.query) {
      await _answerQuery(parsed.date!);
      return;
    }

    if (parsed.intent == ChatIntent.unknown && _pending == null) {
      _add(
        ChatRole.assistant,
        'Maaf, asisten ini baru memahami pembuatan pengingat dan melihat '
        'agenda. Coba sebutkan kegiatan, tanggal, dan jam, atau pakai '
        'formulir.${m != null && !m.available ? ' Model lokal belum aktif '
                  '(Pengaturan → AI Lokal).' : ''}',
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
      _pendingFromModel = _pendingFromModel || fromModel;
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
      fromModel || _pendingFromModel
          ? 'Usulan dari model lokal. Periksa dulu sebelum menyimpan, ya.'
          : 'Periksa pengingat ini dulu, ya.',
      draftId: draft.id,
    );
    _pendingFromModel = false;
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
        '${past ? 'Waktunya sudah lewat, jadi dicatat sebagai terlewat tanpa alarm.' : _reminderNote(created)}',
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

  String _reminderNote(Occurrence o) {
    if (repository.isSampleData) return 'Ini data contoh di memori.';
    if (o.allDay || o.details.reminder == ReminderOption.none) {
      return 'Tanpa pengingat.';
    }
    return 'Pengingat: ${o.details.reminder.label.toLowerCase()}.';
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
    _persistTimer?.cancel();
    super.dispose();
  }
}
