import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../app/simulation.dart';
import '../../../data/sample_import_source.dart';
import '../../../domain/import_models.dart';
import '../../components/chips.dart';
import '../../components/layout.dart';
import '../../components/repo_query.dart';
import '../../components/state_views.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';
import 'import_flow.dart';

/// UI-07 Impor: pilih file, format didukung, batas, histori kelompok.
class ImportPickScreen extends StatelessWidget {
  const ImportPickScreen({super.key});

  Future<void> _choose(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pilih file',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                ListTile(
                  key: const Key('import-device-file'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.folder_open_outlined),
                  title: const Text('File di HP'),
                  subtitle: const Text('XLSX, CSV, ICS, PDF, JPG/PNG'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, 'device'),
                ),
                ListTile(
                  key: const Key('import-sample-file'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.table_chart_outlined),
                  title: const Text(SampleRosterFile.fileName),
                  subtitle: const Text(
                    'File contoh: roster shift 14 hari · 3 nama',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, 'sample'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'device') {
      await pickAndOpenImport(context);
    } else if (choice == 'sample') {
      await openSampleImport(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const ScreenHeader(title: 'Impor jadwal'),
      body: SimulatedState(
        screen: SimScreen.imporPilih,
        builder: (context, forceEmpty) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            AppSpacing.xxxl,
          ),
          children: [
            const ImportStepper(current: 0),
            const SizedBox(height: AppSpacing.xl),
            FilledButton.icon(
              key: const Key('import-pick'),
              onPressed: () => _choose(context),
              icon: const Icon(Icons.folder_open_outlined),
              label: const Text('Pilih file'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'File diproses di perangkat. Tidak ada yang diunggah.',
              style: text.bodySmall?.copyWith(color: AppColors.textMuted),
              textAlign: TextAlign.center,
            ),
            const SectionTitle('Format yang didukung'),
            SectionCard(
              children: [
                for (final f in ImportFormat.values)
                  ListTile(
                    leading: const Icon(Icons.description_outlined),
                    title: Text(f.label),
                    subtitle: Text(f.hint),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            const NoticeBanner(
              message:
                  'Tidak didukung: XLS lama, XLSM, HEIC, file berpassword, '
                  'dan URL kalender — ekspor dulu ke format di atas. Makro '
                  'dan formula tidak pernah dijalankan. Teks foto dan PDF '
                  'scan dibaca OCR di HP dan wajib diperiksa baris per baris.',
            ),
            const SectionTitle('Batas per sesi'),
            const SectionCard(
              children: [
                DetailRow(
                  icon: Icons.sd_storage_outlined,
                  label: 'Ukuran file',
                  value: '${ImportLimits.maxFileMb} MB',
                ),
                DetailRow(
                  icon: Icons.picture_as_pdf_outlined,
                  label: 'Halaman PDF',
                  value: '${ImportLimits.maxPdfPages} halaman',
                ),
                DetailRow(
                  icon: Icons.format_list_numbered,
                  label: 'Kandidat kegiatan',
                  value: '2.000',
                ),
              ],
            ),
            const SectionTitle('Riwayat kelompok impor'),
            RepoQuery<List<ImportBatch>>(
              query: (repo) => repo.importBatches(),
              builder: (context, batches) {
                final list = forceEmpty ? const <ImportBatch>[] : batches;
                if (list.isEmpty) {
                  return const EmptyView(
                    icon: Icons.inventory_2_outlined,
                    title: 'Belum ada impor',
                    message: 'Kelompok impor akan muncul di sini.',
                  );
                }
                return SectionCard(
                  children: [
                    for (final b in list)
                      ListTile(
                        key: Key('batch-${b.id}'),
                        leading: const Icon(Icons.inventory_2_outlined),
                        title: Text(b.name),
                        subtitle: Text(
                          '${b.sourceName} · ${b.count} kegiatan · '
                          '${IdFormat.shortDate(b.rangeStart)}–'
                          '${IdFormat.shortDate(b.rangeEnd)}',
                        ),
                        trailing: b.status == BatchStatus.dibatalkan
                            ? const InfoPill(
                                label: 'Dibatalkan',
                                background: AppColors.surfaceMuted,
                                foreground: AppColors.textMuted,
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: () => AppRoutes.openImportBatch(context, b.id),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
