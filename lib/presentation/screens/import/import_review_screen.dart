import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../data/sample_import_source.dart';
import '../../../domain/import_models.dart';
import '../../../domain/models.dart';
import '../../../domain/roster.dart';
import '../../components/chips.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../components/state_views.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';
import 'import_result_screen.dart';

/// UI-08 Impor periksa: sheet, nama target, pemetaan kode, pratinjau,
/// duplikat, error, pengingat massal. Batal sebelum commit tidak membuat
/// kegiatan apa pun (PRD §13).
class ImportReviewScreen extends StatefulWidget {
  const ImportReviewScreen({super.key});

  @override
  State<ImportReviewScreen> createState() => _ImportReviewScreenState();
}

class _ImportReviewScreenState extends State<ImportReviewScreen> {
  SampleRosterFile? _file;
  late String _sheet;
  String? _name;
  ReminderOption _reminder = ReminderOption.before1h;
  List<ImportCandidate> _candidates = const [];
  final Set<int> _included = {};
  bool _loading = false;
  bool _committing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_file != null) return;
    _file = SampleRosterFile(AppScope.of(context).clock);
    _sheet = _file!.sheets.first;
  }

  Future<void> _rebuild() async {
    final name = _name;
    if (name == null) return;
    setState(() => _loading = true);
    final services = AppScope.of(context);
    final file = _file!;
    final existing = await services.repository.occurrencesBetween(
      file.firstDate,
      DateTime(file.lastDate.year, file.lastDate.month, file.lastDate.day + 2),
    );
    final cands = buildRosterCandidates(
      cells: file.cellsFor(name, _sheet),
      mappings: SampleRosterFile.defaultMappings,
      existing: existing,
      zoneLabel: services.clock.zoneLabel,
      reminder: _reminder,
    );
    if (!mounted) return;
    setState(() {
      _candidates = cands;
      _included
        ..clear()
        ..addAll([
          for (var i = 0; i < cands.length; i++)
            if (cands[i].includedByDefault) i,
        ]);
      _loading = false;
    });
  }

  Future<bool> _confirmCancel() => confirmAction(
    context,
    title: 'Batalkan impor?',
    message: 'Belum ada yang disimpan. Tidak ada kegiatan yang dibuat.',
    confirmLabel: 'Batalkan impor',
    cancelLabel: 'Lanjut memeriksa',
    destructive: true,
  );

  Future<void> _commit() async {
    if (_committing || _included.isEmpty) return;
    final selected = [
      for (final i in _included.toList()..sort()) _candidates[i],
    ];
    final ok = await confirmAction(
      context,
      title: 'Impor ${selected.length} kegiatan?',
      message:
          'Semua kegiatan disimpan sebagai satu kelompok dan bisa dibatalkan '
          'bersama. ${_candidates.length - selected.length} baris diabaikan.',
      confirmLabel: 'Impor',
    );
    if (!ok || !mounted) return;
    setState(() => _committing = true);
    final repo = AppScope.of(context).repository;
    final navigator = Navigator.of(context);
    try {
      final batch = await repo.commitImport(
        ImportPlan(
          batchName: 'Roster ${_name!} (contoh)',
          sourceName: SampleRosterFile.fileName,
          format: SampleRosterFile.format,
          candidates: selected,
        ),
      );
      final problems = _candidates
          .where((c) => c.status == CandidateStatus.bermasalah)
          .length;
      await navigator.pushReplacement(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: '/import/result'),
          builder: (_) => ImportResultScreen(
            batchId: batch.id,
            saved: selected.length,
            skipped: _candidates.length - selected.length - problems,
            failed: problems,
          ),
        ),
      );
    } on Object catch (e) {
      if (mounted) {
        setState(() => _committing = false);
        showStatus(context, 'Impor gagal, tidak ada yang disimpan: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final counts = {
      for (final s in CandidateStatus.values)
        s: _candidates.where((c) => c.status == s).length,
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _committing) return;
        if (await _confirmCancel() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: const ScreenHeader(
          title: 'Periksa impor',
          subtitle: SampleRosterFile.fileName,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            AppSpacing.xxxl,
          ),
          children: [
            const ImportStepper(current: 1),
            const SizedBox(height: AppSpacing.md),
            const NoticeBanner(
              icon: Icons.science_outlined,
              background: AppColors.warningSoft,
              foreground: AppColors.warning,
              message:
                  'Simulasi: isi roster berasal dari contoh, bukan hasil '
                  'membaca file (Tahap C). Kegiatan yang diimpor tersimpan '
                  'sungguhan dan bisa dibatalkan per kelompok.',
            ),
            const SectionTitle('Bagian file'),
            DropdownButtonFormField<String>(
              isExpanded: true,
              key: const Key('import-sheet'),
              initialValue: _sheet,
              decoration: const InputDecoration(labelText: 'Sheet'),
              items: [
                for (final s in _file!.sheets)
                  DropdownMenuItem(value: s, child: Text(s)),
              ],
              onChanged: (s) {
                setState(() => _sheet = s ?? _sheet);
                _rebuild();
              },
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              isExpanded: true,
              key: const Key('import-name'),
              initialValue: _name,
              decoration: const InputDecoration(
                labelText: 'Nama target (wajib)',
                helperText: 'Hanya baris nama ini yang diimpor.',
              ),
              items: [
                for (final n in SampleRosterFile.names)
                  DropdownMenuItem(value: n, child: Text(n)),
              ],
              onChanged: (n) {
                setState(() => _name = n);
                _rebuild();
              },
            ),
            const SectionTitle('Pemetaan kode shift'),
            SectionCard(
              children: [
                for (final m in SampleRosterFile.defaultMappings.values)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.lavender,
                      child: Text(
                        m.code,
                        style: text.labelSmall?.copyWith(
                          color: AppColors.primaryDeep,
                        ),
                      ),
                    ),
                    title: Text(m.meaning),
                    subtitle: Text(
                      m.allDay
                          ? 'Seharian, tanpa pengingat'
                          : '${_hm(m.startHour!, m.startMinute)}–'
                                '${_hm(m.endHour!, m.endMinute)}'
                                '${m.overnight ? ' (berakhir esok hari)' : ''}',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            const NoticeBanner(
              message:
                  'Mengubah pemetaan dan menyimpan preset tersedia di Tahap C.',
            ),
            const SectionTitle('Pengingat massal'),
            DropdownButtonFormField<ReminderOption>(
              isExpanded: true,
              key: const Key('import-reminder'),
              initialValue: _reminder,
              decoration: const InputDecoration(
                labelText: 'Untuk shift berjam',
              ),
              items: [
                for (final r in ReminderOption.values)
                  DropdownMenuItem(value: r, child: Text(r.label)),
              ],
              onChanged: (r) {
                setState(() => _reminder = r ?? _reminder);
                _rebuild();
              },
            ),
            const SectionTitle('Pratinjau'),
            if (_name == null)
              const EmptyView(
                icon: Icons.person_search_outlined,
                title: 'Pilih nama target dulu',
                message: 'File memuat beberapa nama. Nama lain tidak diimpor.',
              )
            else if (_loading)
              const LoadingView(message: 'Menyiapkan pratinjau…')
            else if (_candidates.isEmpty)
              const EmptyView(
                icon: Icons.table_rows_outlined,
                title: 'Sheet ini kosong',
                message: 'Pilih sheet lain.',
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  InfoPill(
                    label: '${counts[CandidateStatus.baru]} baru',
                    background: AppColors.successSoft,
                    foreground: AppColors.success,
                  ),
                  InfoPill(
                    label:
                        '${counts[CandidateStatus.mungkinDuplikat]} mungkin duplikat',
                    background: AppColors.warningSoft,
                    foreground: AppColors.warning,
                  ),
                  InfoPill(
                    label: '${counts[CandidateStatus.bermasalah]} bermasalah',
                    background: AppColors.dangerSoft,
                    foreground: AppColors.danger,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              SectionCard(
                children: [
                  for (var i = 0; i < _candidates.length; i++)
                    _CandidateTile(
                      candidate: _candidates[i],
                      included: _included.contains(i),
                      onChanged:
                          _candidates[i].status == CandidateStatus.bermasalah
                          ? null
                          : (v) => setState(() {
                              v ? _included.add(i) : _included.remove(i);
                            }),
                    ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            FilledButton(
              key: const Key('import-commit'),
              onPressed: _included.isEmpty || _committing ? null : _commit,
              child: Text(
                _included.isEmpty
                    ? 'Impor'
                    : 'Impor ${_included.length} kegiatan',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton(
              key: const Key('import-cancel'),
              onPressed: _committing
                  ? null
                  : () async {
                      if (await _confirmCancel() && context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
              child: const Text('Batal'),
            ),
          ],
        ),
      ),
    );
  }

  static String _hm(int h, int m) =>
      '${h.toString().padLeft(2, '0')}.${m.toString().padLeft(2, '0')}';
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({
    required this.candidate,
    required this.included,
    required this.onChanged,
  });

  final ImportCandidate candidate;
  final bool included;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final spec = c.spec;
    final time = spec.allDay
        ? 'Seharian'
        : '${IdFormat.time(spec.start)}–${IdFormat.time(spec.end ?? spec.start)}'
              '${spec.end != null && spec.end!.day != spec.start.day ? ' (esok)' : ''}';
    final (bg, fg) = switch (c.status) {
      CandidateStatus.baru => (AppColors.successSoft, AppColors.success),
      CandidateStatus.mungkinDuplikat => (
        AppColors.warningSoft,
        AppColors.warning,
      ),
      CandidateStatus.bermasalah => (AppColors.dangerSoft, AppColors.danger),
    };
    return CheckboxListTile(
      value: included,
      onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(
        '${IdFormat.dayShort(spec.start)}, ${IdFormat.shortDate(spec.start)} · ${spec.title}',
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$time · kode ${c.code} · ${c.sourceLocation}'),
          const SizedBox(height: 4),
          InfoPill(label: c.status.label, background: bg, foreground: fg),
          if (c.problem != null) ...[
            const SizedBox(height: 4),
            Text(c.problem!, style: TextStyle(color: fg)),
          ],
        ],
      ),
    );
  }
}
