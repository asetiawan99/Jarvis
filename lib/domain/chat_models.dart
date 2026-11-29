import 'chat_actions.dart';
import 'models.dart';

export 'chat_actions.dart' show ActionKind;

enum DraftStatus {
  pending('Draf · Belum disimpan'),
  saved('Tersimpan'),

  /// Tindakan atas kegiatan yang ada sudah dijalankan.
  applied('Sudah dijalankan'),
  cancelled('Dibatalkan');

  const DraftStatus(this.label);
  final String label;
}

/// Draf tindakan dari chat (PRD §11). Tidak ada data baru sebelum
/// pengguna menekan Simpan. [action] null = membuat kegiatan baru; selain
/// itu tindakan atas kegiatan [targetId] yang sudah ada.
class ActionDraft {
  const ActionDraft({
    required this.id,
    required this.spec,
    this.status = DraftStatus.pending,
    this.savedOccurrenceId,
    this.action,
    this.targetId,
    this.previous,
    this.snoozeUntil,
    this.scope = EditScope.thisOccurrence,
    this.recurring = false,
    this.seriesCount = 0,
  });

  final String id;

  /// Isi kegiatan: baru (buat), jadwal baru (ubah), atau isi saat ini.
  final EventSpec spec;
  final DraftStatus status;
  final String? savedOccurrenceId;
  final ActionKind? action;
  final String? targetId;

  /// Ubah: jadwal lama untuk perbandingan.
  final EventSpec? previous;
  final DateTime? snoozeUntil;

  /// Ubah/batalkan kegiatan berulang: kemunculan ini atau rangkaian.
  final EditScope scope;
  final bool recurring;

  /// Jumlah kemunculan mendatang rangkaian (ditampilkan sebelum batal).
  final int seriesCount;

  bool get isCreate => action == null;

  ActionDraft copyWith({
    EventSpec? spec,
    DraftStatus? status,
    String? savedOccurrenceId,
    EditScope? scope,
  }) => ActionDraft(
    id: id,
    spec: spec ?? this.spec,
    status: status ?? this.status,
    savedOccurrenceId: savedOccurrenceId ?? this.savedOccurrenceId,
    action: action,
    targetId: targetId,
    previous: previous,
    snoozeUntil: snoozeUntil,
    scope: scope ?? this.scope,
    recurring: recurring,
    seriesCount: seriesCount,
  );
}

enum ChatRole { user, assistant }

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.time,
    this.draftId,
    this.quickReplies = const [],
    this.listing = const [],
    this.offerForm = false,
  });

  final String id;
  final ChatRole role;
  final String text;
  final DateTime time;
  final String? draftId;
  final List<String> quickReplies;

  /// Daftar kegiatan untuk jawaban read-only seperti "Agenda besok".
  final List<Occurrence> listing;

  /// Tampilkan tombol ke formulir (jalur bila asisten tidak memahami).
  final bool offerForm;
}
