import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/simulation.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';
import '../../../data/sample_agenda_repository.dart';
import '../../components/dialogs.dart';

/// Menu debug untuk melihat keadaan memuat/kosong/gagal tiap layar (A7).
class DebugScreen extends StatelessWidget {
  const DebugScreen({super.key});

  Future<void> _seed(BuildContext context) async {
    final services = AppScope.of(context);
    final ok = await confirmAction(
      context,
      title: 'Isi data contoh?',
      message:
          'Sekitar 12 kegiatan contoh (Inspeksi SP 21, Kuliah Basis Data, '
          'dll.) ditambahkan ke agenda dan pengingatnya dijadwalkan.',
      confirmLabel: 'Tambahkan',
    );
    if (!ok || !context.mounted) return;
    final count = await seedSampleData(services.repository, services.clock);
    if (context.mounted) {
      showStatus(context, '$count kegiatan contoh ditambahkan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final sim = services.simulation;
    return Scaffold(
      appBar: const ScreenHeader(
        title: 'Alat pengembang',
        subtitle: 'Untuk mencoba tampilan dan mengisi data contoh',
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([sim, services.settings]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            AppSpacing.xxxl,
          ),
          children: [
            const SectionTitle('Data contoh'),
            const NoticeBanner(
              message:
                  'Menambahkan kegiatan contoh ke agenda (tersimpan sungguhan '
                  'dan pengingatnya ikut terjadwal). Hapus satu per satu bila '
                  'tidak diperlukan.',
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              key: const Key('debug-seed'),
              onPressed: services.repository.isSampleData
                  ? null
                  : () => _seed(context),
              icon: const Icon(Icons.playlist_add),
              label: const Text('Isi data contoh'),
            ),
            const SectionTitle('Keadaan layar'),
            const NoticeBanner(
              message:
                  'Pilihan di bawah mengubah tampilan saja; data tidak ikut '
                  'berubah.',
            ),
            for (final screen in SimScreen.values) ...[
              SectionTitle(screen.label),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mode in ScreenMode.values)
                    ChoiceChip(
                      key: Key('sim-${screen.name}-${mode.name}'),
                      label: Text(mode.label),
                      selected: sim.modeOf(screen) == mode,
                      onSelected: (_) => sim.setMode(screen, mode),
                    ),
                ],
              ),
            ],
            const SectionTitle('Model lokal'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in ModelSimState.values)
                  ChoiceChip(
                    label: Text(s.label),
                    selected: sim.model == s,
                    onSelected: (_) => sim.model = s,
                  ),
              ],
            ),
            const SectionTitle('Tombol chat'),
            OutlinedButton(
              onPressed: () async {
                await services.settings.resetChatPosition();
                await services.settings.markChatHintSeen();
              },
              child: const Text('Reset posisi'),
            ),
            const SizedBox(height: AppSpacing.xl),
            FilledButton(
              key: const Key('sim-reset'),
              onPressed: sim.resetAll,
              child: const Text('Kembalikan semua ke data'),
            ),
          ],
        ),
      ),
    );
  }
}
