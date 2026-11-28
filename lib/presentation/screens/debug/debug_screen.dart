import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/simulation.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';

/// Menu debug untuk melihat keadaan memuat/kosong/gagal tiap layar (A7).
class DebugScreen extends StatelessWidget {
  const DebugScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final sim = services.simulation;
    return Scaffold(
      appBar: const ScreenHeader(
        title: 'Simulasi keadaan layar',
        subtitle: 'Hanya untuk mencoba tampilan Tahap A',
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
            const NoticeBanner(
              message:
                  'Pilihan di sini mengubah tampilan saja. Data contoh tidak '
                  'ikut berubah.',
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
