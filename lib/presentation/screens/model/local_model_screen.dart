import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/simulation.dart';
import '../../components/chips.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';

/// UI-11 Model lokal. Keadaan nyata Tahap A: belum ada model.
/// Keadaan lain hanya bisa dilihat lewat menu simulasi dan diberi label.
class LocalModelScreen extends StatelessWidget {
  const LocalModelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sim = AppScope.of(context).simulation;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const ScreenHeader(title: 'Model lokal'),
      body: ListenableBuilder(
        listenable: sim,
        builder: (context, _) {
          final state = sim.model;
          final simulated = state != ModelSimState.notInstalled;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              AppSpacing.xxxl,
            ),
            children: [
              if (simulated)
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.md),
                  child: NoticeBanner(
                    icon: Icons.science_outlined,
                    background: AppColors.warningSoft,
                    foreground: AppColors.warning,
                    message:
                        'SIMULASI tampilan. Tidak ada model yang terpasang atau '
                        'berjalan.',
                  ),
                ),
              Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.cardLarge),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.memory_outlined, size: 32),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(_title(state), style: text.titleLarge),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _statusPill(state),
                    const SizedBox(height: AppSpacing.md),
                    Text(_body(state), style: text.bodyMedium),
                    if (state == ModelSimState.loading) ...[
                      const SizedBox(height: AppSpacing.md),
                      const LinearProgressIndicator(value: 0.4),
                    ],
                  ],
                ),
              ),
              const SectionTitle('Informasi'),
              SectionCard(
                children: [
                  DetailRow(
                    icon: Icons.label_outline,
                    label: 'Nama dan revisi',
                    value: state == ModelSimState.ready
                        ? 'Contoh-0.6B (simulasi)'
                        : '-',
                  ),
                  DetailRow(
                    icon: Icons.sd_storage_outlined,
                    label: 'Ukuran',
                    value: state == ModelSimState.ready
                        ? '± 0,5 GB (simulasi)'
                        : '-',
                  ),
                  const DetailRow(
                    icon: Icons.fingerprint,
                    label: 'Checksum',
                    value: '-',
                  ),
                  const DetailRow(
                    icon: Icons.gavel_outlined,
                    label: 'Lisensi',
                    value: '-',
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              const FilledButton(
                onPressed: null,
                child: Text('Impor file model (Tahap D)'),
              ),
              const SizedBox(height: AppSpacing.sm),
              const OutlinedButton(
                onPressed: null,
                child: Text('Hapus atau ganti model'),
              ),
              const SizedBox(height: AppSpacing.lg),
              const NoticeBanner(
                message:
                    'Asisten tetap bisa dipakai lewat pengenal pola sederhana '
                    'dan formulir. Model tidak pernah diunduh diam-diam.',
              ),
            ],
          );
        },
      ),
    );
  }

  String _title(ModelSimState s) => switch (s) {
    ModelSimState.notInstalled => 'Belum ada model terpasang',
    ModelSimState.loading => 'Memuat model…',
    ModelSimState.ready => 'Model siap',
    ModelSimState.failed => 'Model gagal dimuat',
  };

  String _body(ModelSimState s) => switch (s) {
    ModelSimState.notInstalled =>
      'Integrasi model lokal dijadwalkan di Tahap D setelah benchmark di '
          'Galaxy A26.',
    ModelSimState.loading => 'Model dimuat di luar thread tampilan.',
    ModelSimState.ready => 'Model berjalan sepenuhnya di perangkat.',
    ModelSimState.failed =>
      'File tidak kompatibel. Model sebelumnya tetap dipakai. Formulir '
          'selalu tersedia.',
  };

  Widget _statusPill(ModelSimState s) => switch (s) {
    ModelSimState.notInstalled => const InfoPill(
      label: 'Belum tersedia',
      background: AppColors.surfaceMuted,
      foreground: AppColors.textMuted,
    ),
    ModelSimState.loading => const InfoPill(
      label: 'Memuat (simulasi)',
      background: AppColors.lavender,
      foreground: AppColors.primaryDeep,
    ),
    ModelSimState.ready => const InfoPill(
      label: 'Siap (simulasi)',
      background: AppColors.successSoft,
      foreground: AppColors.success,
    ),
    ModelSimState.failed => const InfoPill(
      label: 'Gagal (simulasi)',
      background: AppColors.dangerSoft,
      foreground: AppColors.danger,
    ),
  };
}
