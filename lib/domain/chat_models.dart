import 'models.dart';

enum DraftStatus {
  pending('Draf · Belum disimpan'),
  saved('Tersimpan'),
  cancelled('Dibatalkan');

  const DraftStatus(this.label);
  final String label;
}

/// Draf tindakan dari chat (PRD §11). Tidak ada data baru sebelum
/// pengguna menekan Simpan.
class ActionDraft {
  const ActionDraft({
    required this.id,
    required this.spec,
    this.status = DraftStatus.pending,
    this.savedOccurrenceId,
  });

  final String id;
  final EventSpec spec;
  final DraftStatus status;
  final String? savedOccurrenceId;

  ActionDraft copyWith({
    EventSpec? spec,
    DraftStatus? status,
    String? savedOccurrenceId,
  }) => ActionDraft(
    id: id,
    spec: spec ?? this.spec,
    status: status ?? this.status,
    savedOccurrenceId: savedOccurrenceId ?? this.savedOccurrenceId,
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
