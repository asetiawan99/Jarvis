import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../app/simulation.dart';
import '../../../domain/chat_models.dart';
import '../../components/chat_widgets.dart';
import '../../components/chips.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../components/state_views.dart';
import '../../theme/tokens.dart';
import '../../reminder_feedback.dart';

/// UI-02 Chat asisten (pengenal pola sederhana, tanpa model AI).
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  @override
  void initState() {
    super.initState();
    // AI lokal: muat dan panaskan model aktif selagi pengguna mengetik.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(AppScope.of(context).localAi?.prepare());
    });
  }

  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send([String? text]) {
    final chat = AppScope.of(context).chat;
    final value = text ?? _input.text;
    if (value.trim().isEmpty) return;
    chat.send(value);
    if (text == null) _input.clear();
    _scrollToEnd();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final reduce = MediaQuery.disableAnimationsOf(context);
      if (reduce) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      } else {
        unawaited(
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          ),
        );
      }
    });
  }

  Future<void> _editDraft(ActionDraft draft) async {
    final chat = AppScope.of(context).chat;
    final updated = await AppRoutes.editDraft(context, draft.spec);
    if (updated != null) chat.updateDraft(draft.id, updated);
  }

  Future<void> _saveDraft(ActionDraft draft) async {
    final chat = AppScope.of(context).chat;
    final ok = await chat.saveDraft(draft.id);
    if (!mounted) return;
    showStatus(
      context,
      ok
          ? (draft.isCreate ? 'Tersimpan di agenda.' : 'Sudah dijalankan.')
          : 'Tidak ada yang berubah.',
    );
    _scrollToEnd();
    if (ok) await ReminderFeedback.maybeAskPermission(context);
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final chat = services.chat;
    return ListenableBuilder(
      listenable: chat,
      builder: (context, _) => PopScope(
        canPop: !chat.hasPendingDraft,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          final leave = await confirmAction(
            context,
            title: 'Tinggalkan draf?',
            message:
                'Ada draf yang belum disimpan. Draf tetap ada di chat, '
                'tetapi belum masuk agenda.',
            confirmLabel: 'Tinggalkan',
            cancelLabel: 'Tetap di sini',
          );
          if (leave && context.mounted) Navigator.of(context).pop();
        },
        child: Scaffold(
          appBar: const ScreenHeader(
            title: 'Asisten',
            trailing: OfflineChip(),
            subtitle: 'Jadwalmu, lewat percakapan',
          ),
          body: SimulatedState(
            screen: SimScreen.chat,
            builder: (context, forceEmpty) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: ListenableBuilder(
                    listenable: services.localAi ?? ValueNotifier(0),
                    builder: (context, _) {
                      final model = services.localAi?.modelUsable ?? false
                          ? services.localAi!.activeModel
                          : null;
                      return NoticeBanner(
                        key: const Key('chat-mode-banner'),
                        icon: model == null
                            ? Icons.rule
                            : Icons.memory_outlined,
                        background: model == null
                            ? AppColors.warningSoft
                            : AppColors.primarySoft,
                        foreground: model == null
                            ? AppColors.warning
                            : AppColors.primaryDeep,
                        message: model == null
                            ? 'Pemahaman pola dan formulir (model AI lokal '
                                  'belum aktif). Draf selalu ditampilkan '
                                  'sebelum disimpan.'
                            : 'AI lokal: ${model.name}, di HP tanpa internet. '
                                  'Usulan selalu tampil sebagai draf dulu.',
                        onTap: () => AppRoutes.openLocalModel(context),
                      );
                    },
                  ),
                ),
                Expanded(
                  child: forceEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(AppSpacing.screen),
                          child: EmptyView(
                            icon: Icons.chat_bubble_outline,
                            title: 'Belum ada percakapan',
                            message: 'Tulis kegiatan di kolom bawah.',
                          ),
                        )
                      : _messages(context),
                ),
                if (chat.isProcessing)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Semantics(
                            liveRegion: true,
                            child: const Text('Memproses…'),
                          ),
                        ),
                        TextButton(
                          key: const Key('chat-cancel'),
                          onPressed: chat.cancelProcessing,
                          child: const Text('Batal'),
                        ),
                      ],
                    ),
                  ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              ActionChip(
                                key: const Key('quick-tomorrow'),
                                avatar: const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 18,
                                ),
                                label: const Text('Agenda besok'),
                                onPressed: chat.isProcessing
                                    ? null
                                    : () => _send('Agenda besok'),
                              ),
                              const SizedBox(width: 8),
                              ActionChip(
                                key: const Key('quick-create'),
                                avatar: const Icon(Icons.add, size: 18),
                                label: const Text('Buat pengingat'),
                                onPressed: () {
                                  chat.showCreateHelp();
                                  _scrollToEnd();
                                },
                              ),
                              const SizedBox(width: 8),
                              ActionChip(
                                key: const Key('quick-today'),
                                avatar: const Icon(
                                  Icons.today_outlined,
                                  size: 18,
                                ),
                                label: const Text('Agenda hari ini'),
                                onPressed: chat.isProcessing
                                    ? null
                                    : () => _send('Agenda hari ini'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        ChatComposer(
                          controller: _input,
                          enabled: !chat.isProcessing,
                          onSend: _send,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _messages(BuildContext context) {
    final services = AppScope.of(context);
    final chat = services.chat;
    final messages = chat.messages;
    final now = services.clock.now();
    final lastIndex = messages.length - 1;
    return ListView.separated(
      key: const Key('chat-list'),
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: messages.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, i) {
        final m = messages[i];
        final draft = m.draftId == null ? null : chat.draft(m.draftId!);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChatBubble(message: m),
            if (m.listing.isNotEmpty) ...[
              const SizedBox(height: 8),
              ChatListing(
                items: m.listing,
                onOpen: (o) => AppRoutes.openDetail(context, o.id),
              ),
            ],
            if (draft != null) ...[
              const SizedBox(height: 8),
              ActionDraftCard(
                draft: draft,
                now: now,
                saving: chat.isSaving(draft.id),
                onEdit: () => _editDraft(draft),
                onSave: () => _saveDraft(draft),
                onCancel: () => chat.cancelDraft(draft.id),
                onScope: (v) => chat.setDraftScope(draft.id, v),
              ),
            ],
            if (m.offerForm) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => AppRoutes.openCreate(context),
                    icon: const Icon(Icons.edit_note),
                    label: const Text('Isi formulir'),
                  ),
                ),
              ),
            ],
            if (i == lastIndex && m.quickReplies.isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in m.quickReplies)
                      ActionChip(
                        key: Key('reply-$r'),
                        label: Text(r),
                        onPressed: chat.isProcessing ? null : () => _send(r),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
