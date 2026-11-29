import 'package:flutter/material.dart';

import '../../../app/import_session.dart';
import '../../../app/routes.dart';
import '../../../domain/import_models.dart';
import '../../../domain/models.dart';
import '../../components/chips.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';
import 'image_adjust_screen.dart';
import 'import_result_screen.dart';

/// UI-08 bagian kedua: pratinjau kandidat — baru, mungkin duplikat,
/// berubah, tidak berubah, bermasalah — dengan alasan, perbaikan per baris,
/// pengingat massal, lalu simpan atomik. Batal sebelum simpan tidak membuat
/// kegiatan apa pun (PRD §13, AC-13).
class ImportReviewScreen extends StatefulWidget {
  const ImportReviewScreen({required this.session, super.key});

  final ImportSession session;

  @override
  State<ImportReviewScreen> createState() => _ImportReviewScreenState();
}

class _ImportReviewScreenState extends State<ImportReviewScreen> {
  bool _committing = false;
  CandidateStatus? _filter;

  ImportSession get s => widget.session;

  Future<void> _edit(ImportCandidate c) async {
    final spec = await AppRoutes.editDraft(context, c.spec);
    if (spec == null || !mounted) return;
    await s.applyEdit(c.sourceKey, spec);
  }

  Future<void> _commit() async {
    final chosen = s.chosen;
    final removing = s.updateTarget == null ? 0 : s.removeMissing.length;
    if (_committing || (chosen.isEmpty && removing == 0)) return;
    final total = s.candidates.length;
    final ok = await confirmAction(
      context,
      title: s.updateTarget == null
          ? 'Impor ${chosen.length} kegiatan?'
          : 'Perbarui kelompok?',
      message: s.updateTarget == null
          ? 'Semua disimpan sebagai satu kelompok dan bisa dibatalkan '
                'bersama. ${total - chosen.length} baris diabaikan.'
          : '${chosen.length} kegiatan disimpan, $removing dibatalkan '
                '(${s.updateMode.label.toLowerCase()}). Riwayat selesai tetap.',
      confirmLabel: s.updateTarget == null ? 'Impor' : 'Perbarui',
    );
    if (!ok || !mounted) return;
    setState(() => _committing = true);
    final navigator = Navigator.of(context);
    try {
      final batch = await s.commit();
      final blocked = s.countOf(CandidateStatus.bermasalah);
      await navigator.pushReplacement(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/import/result'),
          builder: (_) => ImportResultScreen(
            batchId: batch.id,
            saved: chosen.length,
            skipped: total - chosen.length - blocked,
            failed: blocked,
            removed: removing,
          ),
        ),
      );
    } on Object catch (e) {
      if (mounted) {
        setState(() => _committing = false);
        showStatus(context, 'Gagal menyimpan, tidak ada yang berubah: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ScreenHeader(
        title: 'Pratinjau impor',
        subtitle: s.fileName,
        actions: [
          if (s.isPdf || s.isImage)
            IconButton(
              key: const Key('review-source'),
              tooltip: 'Lihat sumber',
              icon: const Icon(Icons.image_search_outlined),
              onPressed: () => SourceImageScreen.open(
                context,
                load: s.sourcePng,
                title: '${s.fileName} · ${s.sheet?.name ?? ''}',
              ),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          if (s.refreshing) {
            return const Center(child: CircularProgressIndicator());
          }
          final visible = [
            for (final c in s.candidates)
              if (_filter == null || c.status == _filter) c,
          ];
          final chosen = s.chosen.length;
          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    0,
                    AppSpacing.screen,
                    AppSpacing.xl,
                  ),
                  children: [
                    const ImportStepper(current: 1),
                    const SizedBox(height: AppSpacing.md),
                    _summary(context),
                    if (s.build.truncated) ...[
                      const SizedBox(height: AppSpacing.sm),
                      const NoticeBanner(
                        icon: Icons.warning_amber_outlined,
                        background: AppColors.warningSoft,
                        foreground: AppColors.warning,
                        message:
                            'File berisi lebih dari 2.000 kandidat; hanya '
                            '2.000 pertama yang ditampilkan. Pisahkan file '
                            'untuk sisanya.',
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<ReminderOption>(
                      key: const Key('review-reminder-all'),
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pengingat untuk semua yang berjam',
                      ),
                      items: [
                        for (final r in ReminderOption.values)
                          DropdownMenuItem(value: r, child: Text(r.label)),
                      ],
                      onChanged: (r) => s.setReminderForAll(r!),
                    ),
                    if (s.missing.isNotEmpty) ..._missing(context),
                    const SectionTitle('Kegiatan'),
                    if (visible.isEmpty)
                      const NoticeBanner(
                        message: 'Tidak ada baris di filter ini.',
                      ),
                    for (final c in visible)
                      _CandidateTile(
                        candidate: c,
                        selected: s.selected.contains(c.sourceKey),
                        onChanged: (v) => s.toggle(c.sourceKey, v),
                        onEdit: () => _edit(c),
                      ),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screen,
                    AppSpacing.sm,
                    AppSpacing.screen,
                    AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('import-cancel'),
                          onPressed: _committing
                              ? null
                              : () async {
                                  final navigator = Navigator.of(context);
                                  final ok = await confirmAction(
                                    context,
                                    title: 'Batalkan impor?',
                                    message:
                                        'Belum ada yang disimpan. Tidak ada '
                                        'kegiatan yang dibuat.',
                                    confirmLabel: 'Batalkan impor',
                                    cancelLabel: 'Lanjut memeriksa',
                                    destructive: true,
                                  );
                                  if (ok) {
                                    navigator.popUntil(
                                      (r) =>
                                          r.settings.name == '/import' ||
                                          r.isFirst,
                                    );
                                  }
                                },
                          child: const Text('Batal'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          key: const Key('import-commit'),
                          onPressed:
                              _committing ||
                                  (chosen == 0 &&
                                      (s.updateTarget == null ||
                                          s.removeMissing.isEmpty))
                              ? null
                              : _commit,
                          child: Text(
                            s.updateTarget == null
                                ? 'Impor $chosen kegiatan'
                                : 'Perbarui ($chosen)',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _summary(BuildContext context) {
    final counts = [
      for (final st in CandidateStatus.values) (st, s.countOf(st)),
    ].where((e) => e.$2 > 0).toList();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          key: const Key('review-filter-all'),
          label: Text('Semua ${s.candidates.length}'),
          selected: _filter == null,
          onSelected: (_) => setState(() => _filter = null),
        ),
        for (final (st, n) in counts)
          ChoiceChip(
            key: Key('review-filter-${st.name}'),
            label: Text('${st.label} $n'),
            selected: _filter == st,
            onSelected: (_) => setState(() => _filter = st),
          ),
      ],
    );
  }

  List<Widget> _missing(BuildContext context) => [
    const SectionTitle('Tidak ada lagi di file'),
    Text(
      s.updateMode == BatchUpdateMode.replaceUnfinished
          ? 'Yang dicentang dibatalkan (riwayat selesai tetap).'
          : 'Mode "tambah saja": kegiatan ini dibiarkan.',
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: AppColors.textMuted),
    ),
    for (final r in s.missing)
      CheckboxListTile(
        key: Key('missing-${r.sourceKey}'),
        value:
            s.updateMode == BatchUpdateMode.replaceUnfinished &&
            s.removeMissing.contains(r.sourceKey),
        onChanged: s.updateMode == BatchUpdateMode.replaceUnfinished
            ? (v) => s.toggleMissing(r.sourceKey, v ?? false)
            : null,
        title: Text(r.spec.title),
        subtitle: Text(
          '${IdFormat.date(r.spec.start)} · ${r.location}'
          '${r.editedLocally ? ' · sudah Anda ubah' : ''}',
        ),
      ),
  ];
}

String _when(EventSpec spec) {
  final date = '${IdFormat.dayShort(spec.start)}, ${IdFormat.date(spec.start)}';
  if (spec.allDay) return '$date · Tanpa jam';
  final end = spec.end;
  final next =
      end != null &&
      (end.day != spec.start.day || end.month != spec.start.month);
  return '$date · ${IdFormat.time(spec.start)}'
      '${end == null ? '' : '–${IdFormat.time(end)}${next ? ' (esok)' : ''}'}';
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({
    required this.candidate,
    required this.selected,
    required this.onChanged,
    required this.onEdit,
  });

  final ImportCandidate candidate;
  final bool selected;
  final ValueChanged<bool> onChanged;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final text = Theme.of(context).textTheme;
    final (bg, fg) = switch (c.status) {
      CandidateStatus.baru => (AppColors.primarySoft, AppColors.primaryDeep),
      CandidateStatus.mungkinDuplikat => (
        AppColors.warningSoft,
        AppColors.warning,
      ),
      CandidateStatus.berubah => (AppColors.warningSoft, AppColors.warning),
      CandidateStatus.sama => (AppColors.surfaceMuted, AppColors.textMuted),
      CandidateStatus.bermasalah => (AppColors.dangerSoft, AppColors.danger),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.field),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                key: Key('cand-${c.sourceKey}'),
                value: selected && !c.blocked,
                onChanged: c.blocked ? null : (v) => onChanged(v ?? false),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.spec.title, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(_when(c.spec), style: text.bodySmall),
                    if (c.previous != null)
                      Text(
                        'Sebelumnya: ${_when(c.previous!)}'
                        '${c.previous!.title != c.spec.title ? ' · ${c.previous!.title}' : ''}',
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        InfoPill(
                          label: c.status.label,
                          background: bg,
                          foreground: fg,
                        ),
                        if (c.needsReview)
                          const InfoPill(
                            label: 'Periksa dulu',
                            background: AppColors.warningSoft,
                            foreground: AppColors.warning,
                          ),
                        Text(
                          c.code.isEmpty
                              ? c.sourceLocation
                              : '${c.sourceLocation} · kode ${c.code}',
                          style: text.bodySmall?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    if (c.problem != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        c.problem!,
                        style: text.bodySmall?.copyWith(
                          color: c.blocked
                              ? AppColors.danger
                              : AppColors.warning,
                        ),
                      ),
                    ],
                    if (c.note != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        c.note!,
                        style: text.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                key: Key('edit-${c.sourceKey}'),
                tooltip: 'Perbaiki baris ini',
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
