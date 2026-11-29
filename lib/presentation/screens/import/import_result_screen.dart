import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../../domain/import_models.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../components/repo_query.dart';
import '../../theme/tokens.dart';

/// UI-09 Impor hasil: ringkasan tersimpan/diabaikan/gagal.
class ImportResultScreen extends StatelessWidget {
  const ImportResultScreen({
    required this.batchId,
    required this.saved,
    required this.skipped,
    required this.failed,
    this.removed = 0,
    super.key,
  });

  final String batchId;
  final int saved;
  final int skipped;
  final int failed;

  /// Pembaruan kelompok: kegiatan lama yang dibatalkan.
  final int removed;

  void _finish(BuildContext context) =>
      Navigator.of(context).popUntil((r) => r.isFirst);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish(context);
      },
      child: Scaffold(
        appBar: const ScreenHeader(title: 'Hasil impor'),
        body: RepoQuery<ImportBatch?>(
          queryKey: batchId,
          query: (repo) => repo.importBatch(batchId),
          builder: (context, batch) {
            final cancelled = batch?.status == BatchStatus.dibatalkan;
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                0,
                AppSpacing.screen,
                AppSpacing.xxxl,
              ),
              children: [
                const ImportStepper(current: 2),
                const SizedBox(height: AppSpacing.xl),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    cancelled
                        ? 'Impor dibatalkan'
                        : '$saved kegiatan tersimpan',
                    style: text.headlineSmall,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  batch?.name ?? '',
                  style: text.bodyLarge?.copyWith(color: AppColors.textMuted),
                ),
                const SizedBox(height: AppSpacing.lg),
                SectionCard(
                  children: [
                    DetailRow(
                      icon: Icons.check_circle_outline,
                      label: 'Tersimpan',
                      value: '$saved',
                    ),
                    DetailRow(
                      icon: Icons.remove_circle_outline,
                      label: 'Diabaikan',
                      value: '$skipped',
                    ),
                    DetailRow(
                      icon: Icons.error_outline,
                      label: 'Bermasalah (tidak diimpor)',
                      value: '$failed',
                    ),
                    if (removed > 0)
                      DetailRow(
                        icon: Icons.block,
                        label: 'Dibatalkan (hilang dari file)',
                        value: '$removed',
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                const NoticeBanner(
                  icon: Icons.notifications_active_outlined,
                  background: AppColors.primarySoft,
                  foreground: AppColors.primaryDeep,
                  message:
                      'Kegiatan tersimpan di agenda dan pengingatnya '
                      'dijadwalkan. Seluruh kelompok bisa dibatalkan bersama '
                      'tanpa menyentuh pengingat pribadi lain.',
                ),
                const SizedBox(height: AppSpacing.xxl),
                FilledButton(
                  key: const Key('result-done'),
                  onPressed: () => _finish(context),
                  child: const Text('Selesai'),
                ),
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  key: const Key('result-open-batch'),
                  onPressed: () => AppRoutes.openImportBatch(context, batchId),
                  child: const Text('Buka kelompok'),
                ),
                if (!cancelled) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    key: const Key('result-cancel-batch'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                    onPressed: () => cancelBatch(context, batchId, saved),
                    child: const Text('Batalkan impor ini'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Konfirmasi lalu batalkan kelompok impor (PRD §14).
Future<void> cancelBatch(
  BuildContext context,
  String batchId,
  int count,
) async {
  final repo = AppScope.of(context).repository;
  final ok = await confirmAction(
    context,
    title: 'Batalkan kelompok impor?',
    message:
        'Kegiatan aktif dari kelompok ini ($count) dibatalkan beserta '
        'pengingatnya. Yang sudah selesai tetap tersimpan sebagai riwayat. '
        'Pengingat pribadi di luar kelompok tidak berubah.',
    confirmLabel: 'Batalkan kelompok',
    cancelLabel: 'Kembali',
    destructive: true,
  );
  if (!ok) return;
  final cancelled = await repo.cancelImportBatch(batchId);
  if (context.mounted) {
    showStatus(context, '$cancelled kegiatan dari kelompok dibatalkan.');
  }
}
