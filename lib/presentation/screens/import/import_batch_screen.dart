import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../app/simulation.dart';
import '../../../domain/import_models.dart';
import '../../../domain/models.dart';
import '../../components/chips.dart';
import '../../components/layout.dart';
import '../../components/repo_query.dart';
import '../../components/state_views.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';
import 'import_flow.dart';
import 'import_result_screen.dart';

/// UI-10 Kelompok impor.
class ImportBatchScreen extends StatelessWidget {
  const ImportBatchScreen({required this.batchId, super.key});

  final String batchId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const ScreenHeader(title: 'Kelompok impor'),
      body: SimulatedState(
        screen: SimScreen.kelompokImpor,
        builder: (context, forceEmpty) =>
            RepoQuery<(ImportBatch?, List<Occurrence>)>(
              queryKey: batchId,
              query: (repo) async => (
                await repo.importBatch(batchId),
                await repo.batchOccurrences(batchId),
              ),
              builder: (context, data) {
                final (batch, items) = data;
                if (batch == null) {
                  return const Padding(
                    padding: EdgeInsets.all(AppSpacing.screen),
                    child: EmptyView(
                      icon: Icons.inventory_2_outlined,
                      title: 'Kelompok tidak ditemukan',
                    ),
                  );
                }
                return _content(context, batch, forceEmpty ? const [] : items);
              },
            ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    ImportBatch batch,
    List<Occurrence> items,
  ) {
    final text = Theme.of(context).textTheme;
    final active = items.where((o) => o.isActive).length;
    final done = items.where((o) => o.isDone).length;
    final cancelled = batch.status == BatchStatus.dibatalkan;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.xxxl,
      ),
      children: [
        Text(batch.name, style: text.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (cancelled)
              const InfoPill(
                label: 'Dibatalkan',
                background: AppColors.surfaceMuted,
                foreground: AppColors.textMuted,
              )
            else
              const InfoPill(
                label: 'Aktif',
                background: AppColors.primarySoft,
                foreground: AppColors.primaryDeep,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SectionCard(
          children: [
            DetailRow(
              icon: Icons.description_outlined,
              label: 'Sumber',
              value: '${batch.sourceName} (${batch.format.label})',
            ),
            if (batch.sourceDetail.isNotEmpty)
              DetailRow(
                icon: Icons.table_view_outlined,
                label: 'Bagian',
                value: batch.sourceDetail,
              ),
            DetailRow(
              icon: Icons.date_range_outlined,
              label: 'Cakupan',
              value:
                  '${IdFormat.date(batch.rangeStart)} – ${IdFormat.date(batch.rangeEnd)}',
            ),
            DetailRow(
              icon: Icons.history,
              label: 'Diimpor',
              value:
                  '${IdFormat.date(batch.importedAt)} ${IdFormat.time(batch.importedAt)}',
            ),
            DetailRow(
              icon: Icons.format_list_numbered,
              label: 'Jumlah',
              value:
                  '${items.length} kemunculan · $active aktif · $done selesai',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (!cancelled)
          SectionCard(
            children: [
              DetailRow(
                key: const Key('batch-update'),
                icon: Icons.sync_alt,
                label: 'Perbarui dari file baru',
                onTap: () => pickAndOpenImport(context, updateTarget: batch),
              ),
            ],
          ),
        if (!cancelled && active > 0) ...[
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            key: const Key('batch-cancel'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
            ),
            onPressed: () => cancelBatch(context, batch.id, active),
            icon: const Icon(Icons.block),
            label: const Text('Batalkan kelompok'),
          ),
        ],
        const SectionTitle('Kegiatan'),
        if (items.isEmpty)
          const EmptyView(
            icon: Icons.event_busy_outlined,
            title: 'Tidak ada kegiatan',
          ),
        for (final o in items.take(60))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ListTile(
              tileColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.field),
              ),
              title: Text(o.title),
              subtitle: Text(
                '${IdFormat.dayShort(o.start)}, ${IdFormat.date(o.start)} · '
                '${IdFormat.timeRange(o)} · ${o.status.label}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: o.status == OccurrenceStatus.dibatalkan
                  ? null
                  : () => AppRoutes.openDetail(context, o.id),
            ),
          ),
        if (items.length > 60)
          Text(
            'Menampilkan 60 dari ${items.length}.',
            style: text.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
      ],
    );
  }
}
