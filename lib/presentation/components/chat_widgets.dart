import 'package:flutter/material.dart';

import '../../domain/chat_models.dart';
import '../../domain/models.dart';
import '../format/id_format.dart';
import '../theme/tokens.dart';
import 'chips.dart';

class ChatBubble extends StatelessWidget {
  const ChatBubble({required this.message, super.key});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == ChatRole.user;
    final text = Theme.of(context).textTheme;
    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.78,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isUser ? AppColors.primarySoft : AppColors.surface,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(isUser ? 20 : 6),
          bottomRight: Radius.circular(isUser ? 6 : 20),
        ),
      ),
      child: Text(message.text, style: text.bodyLarge),
    );
    return Semantics(
      label: '${isUser ? 'Kamu' : 'Asisten'}: ${message.text}',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            const _AssistantAvatar(),
            const SizedBox(width: AppSpacing.sm),
          ],
          Flexible(child: bubble),
        ],
      ),
    );
  }
}

class _AssistantAvatar extends StatelessWidget {
  const _AssistantAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: AppColors.primarySoft,
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.smart_toy_outlined, color: AppColors.primaryDeep),
    );
  }
}

/// Kartu draf tindakan (UI-02). Belum ada data tersimpan sampai Simpan.
class ActionDraftCard extends StatelessWidget {
  const ActionDraftCard({
    required this.draft,
    required this.now,
    required this.saving,
    required this.onEdit,
    required this.onSave,
    required this.onCancel,
    this.onScope,
    super.key,
  });

  /// Ubah/batalkan kegiatan berulang: pilih kemunculan ini atau rangkaian.
  final ValueChanged<EditScope>? onScope;

  final ActionDraft draft;
  final DateTime now;
  final bool saving;
  final VoidCallback onEdit;
  final VoidCallback onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final spec = draft.spec;
    final pending = draft.status == DraftStatus.pending;
    final past = spec.start.isBefore(now);
    final (badgeBg, badgeFg, badgeIcon) = switch (draft.status) {
      DraftStatus.pending => (
        AppColors.primarySoft,
        AppColors.primaryDeep,
        Icons.description_outlined,
      ),
      DraftStatus.saved || DraftStatus.applied => (
        AppColors.successSoft,
        AppColors.success,
        Icons.check_circle_outline,
      ),
      DraftStatus.cancelled => (
        AppColors.surfaceMuted,
        AppColors.textMuted,
        Icons.block,
      ),
    };
    return Container(
      margin: const EdgeInsets.only(left: 48),
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.cardLarge),
        border: Border.all(
          color: pending ? AppColors.primarySoft : AppColors.outline,
          width: 2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: InfoPill(
              label: draft.isCreate || !pending
                  ? draft.status.label
                  : '${draft.action!.label} · belum dijalankan',
              icon: badgeIcon,
              background: badgeBg,
              foreground: badgeFg,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(spec.title, style: text.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          _line(
            context,
            Icons.calendar_today_outlined,
            IdFormat.fullDate(spec.start),
          ),
          _line(
            context,
            Icons.schedule,
            '${IdFormat.time(spec.start)} ${spec.zoneLabel} · '
            '${spec.repeat.describe(spec.start)}',
          ),
          _line(
            context,
            CategoryStyle.of(spec.category).icon,
            spec.category.label,
          ),
          _line(context, Icons.notifications_none, spec.reminder.label),
          if (draft.previous case final prev?) ...[
            const SizedBox(height: AppSpacing.xs),
            _line(
              context,
              Icons.history,
              'Sebelumnya: ${IdFormat.fullDate(prev.start)}'
              '${prev.allDay ? '' : ' ${IdFormat.time(prev.start)}'}',
            ),
          ],
          if (draft.snoozeUntil case final until?)
            _line(
              context,
              Icons.snooze,
              'Pengingat ditunda sampai ${IdFormat.time(until)}',
            ),
          if (draft.recurring &&
              (draft.action == ActionKind.edit ||
                  draft.action == ActionKind.delete)) ...[
            const SizedBox(height: AppSpacing.sm),
            if (pending && onScope != null)
              SegmentedButton<EditScope>(
                key: Key('draft-scope-${draft.id}'),
                segments: [
                  const ButtonSegment(
                    value: EditScope.thisOccurrence,
                    label: Text('Kemunculan ini'),
                  ),
                  ButtonSegment(
                    value: EditScope.wholeSeries,
                    label: Text(
                      'Rangkaian'
                      '${draft.seriesCount > 0 ? ' (${draft.seriesCount})' : ''}',
                    ),
                  ),
                ],
                selected: {draft.scope},
                onSelectionChanged: (v) => onScope!(v.first),
              )
            else
              _line(context, Icons.repeat, draft.scope.label),
          ],
          if (draft.isCreate && past && pending) ...[
            const SizedBox(height: AppSpacing.sm),
            const InfoPill(
              label: 'Waktu sudah lewat: disimpan sebagai terlewat tanpa alarm',
              icon: Icons.history,
              background: AppColors.dangerSoft,
              foreground: AppColors.danger,
            ),
          ],
          if (draft.action == ActionKind.edit && past && pending) ...[
            const SizedBox(height: AppSpacing.sm),
            const InfoPill(
              label: 'Jadwal baru sudah lewat: tidak ada alarm',
              icon: Icons.history,
              background: AppColors.dangerSoft,
              foreground: AppColors.danger,
            ),
          ],
          if (pending) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                if (draft.isCreate || draft.action == ActionKind.edit) ...[
                  Expanded(
                    child: OutlinedButton(
                      key: Key('draft-edit-${draft.id}'),
                      onPressed: saving ? null : onEdit,
                      child: const Text('Ubah'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: FilledButton(
                    key: Key('draft-save-${draft.id}'),
                    onPressed: saving ? null : onSave,
                    child: saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(draft.isCreate ? 'Simpan' : 'Jalankan'),
                  ),
                ),
              ],
            ),
            Center(
              child: TextButton(
                key: Key('draft-cancel-${draft.id}'),
                onPressed: saving ? null : onCancel,
                child: Text(draft.isCreate ? 'Batalkan draf' : 'Jangan'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _line(BuildContext context, IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.textMuted),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}

/// Daftar ringkas untuk jawaban read-only ("Agenda besok").
class ChatListing extends StatelessWidget {
  const ChatListing({required this.items, required this.onOpen, super.key});

  final List<Occurrence> items;
  final ValueChanged<Occurrence> onOpen;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 48),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final o in items)
              ListTile(
                onTap: () => onOpen(o),
                leading: Icon(
                  CategoryStyle.of(o.category).icon,
                  color: CategoryStyle.of(o.category).foreground,
                ),
                title: Text(o.title),
                subtitle: Text(
                  '${IdFormat.timeRange(o)} · ${o.category.label}',
                ),
                trailing: o.isDone
                    ? const Icon(Icons.check_circle, color: AppColors.success)
                    : const Icon(Icons.chevron_right),
              ),
          ],
        ),
      ),
    );
  }
}

/// Kolom tulis + tombol kirim (UI-02).
class ChatComposer extends StatelessWidget {
  const ChatComposer({
    required this.controller,
    required this.onSend,
    required this.enabled,
    super.key,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 6, 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('chat-input'),
              controller: controller,
              enabled: enabled,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: const InputDecoration(
                hintText: 'Tulis kegiatan…',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          IconButton.filled(
            key: const Key('chat-send'),
            tooltip: 'Kirim',
            onPressed: enabled ? onSend : null,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(48, 48),
            ),
            icon: const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}
