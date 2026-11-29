import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../app/ai_gate_runner.dart';
import '../../../app/app_scope.dart';
import '../../../app/local_ai_controller.dart';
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
            const SectionTitle('Uji AI lokal (200 dari ±1000 perintah)'),
            if (services.localAi case final ai?)
              _GatePanel(ai: ai)
            else
              const Text('AI lokal tidak tersedia di build ini.'),
            const SectionTitle('Bahan uji asisten'),
            Text(
              'Menyimpan kalimat yang Anda ketik di chat (tanpa balasan '
              'asisten) ke file teks pilihan Anda. Tidak ada yang dikirim '
              'otomatis.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              key: const Key('export-chat-sentences'),
              onPressed: () => _exportSentences(context),
              icon: const Icon(Icons.file_download_outlined),
              label: const Text('Ekspor kalimat chat'),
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

/// Gerbang mutu PRD §12 di HP: akurasi, tebakan, dan waktu jawab model.
class _GatePanel extends StatefulWidget {
  const _GatePanel({required this.ai});

  final LocalAiController ai;

  @override
  State<_GatePanel> createState() => _GatePanelState();
}

class _GatePanelState extends State<_GatePanel> {
  late final AiGateRunner runner = AiGateRunner(widget.ai);

  @override
  void dispose() {
    runner
      ..stop()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([runner, widget.ai]),
      builder: (context, _) {
        final r = runner.result;
        final text = Theme.of(context).textTheme;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.ai.activeModel == null
                  ? 'Aktifkan model di AI Lokal dulu.'
                  : 'Model: ${widget.ai.activeModel!.name}. Agenda tidak '
                        'diubah. Bisa beberapa menit.',
              style: text.bodySmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              key: const Key('gate-run'),
              onPressed: runner.running || !widget.ai.modelUsable
                  ? null
                  : runner.run,
              child: Text(
                runner.running
                    ? 'Menjalankan ${runner.done}/${runner.cases.length}…'
                    : 'Jalankan uji ${runner.cases.length} perintah',
              ),
            ),
            if (runner.running)
              TextButton(onPressed: runner.stop, child: const Text('Hentikan')),
            if (runner.error != null) Text('Galat: ${runner.error}'),
            if (r != null) ...[
              const SizedBox(height: AppSpacing.sm),
              SelectableText(
                'Kasus lengkap benar: ${r.completeCorrect}/${r.completeTotal} '
                '(${(r.accuracy * 100).toStringAsFixed(0)}%)\n'
                'Tebakan pada kasus kurang informasi: ${r.guesses}\n'
                'Panggilan model: ${runner.calls} (batas waktu: '
                '${runner.timeouts})\n'
                'Waktu jawab: p50 ${runner.percentile(0.5)} ms, '
                'p95 ${runner.percentile(0.95)} ms\n'
                'LULUS GERBANG: ${r.passes ? 'YA' : 'TIDAK'}',
                key: const Key('gate-result'),
              ),
              for (final f in r.failures().take(10))
                Text('• $f', style: text.bodySmall),
            ],
          ],
        );
      },
    );
  }
}

/// Ekspor kalimat chat pengguna ke file .txt (Alat pengembang).
Future<void> _exportSentences(BuildContext context) async {
  final services = AppScope.of(context);
  final text = services.chat.exportUserSentences();
  if (text.isEmpty) {
    showStatus(context, 'Belum ada kalimat di chat.');
    return;
  }
  final count = text.split('\n').length;
  final day = services.clock.now().toIso8601String().substring(0, 10);
  final uri = await FilePicker.saveFile(
    dialogTitle: 'Simpan kalimat chat',
    fileName: 'ritme-kalimat-chat-$day.txt',
    bytes: Uint8List.fromList(utf8.encode('$text\n')),
  );
  if (!context.mounted) return;
  showStatus(
    context,
    uri == null ? 'Penyimpanan dibatalkan.' : '$count kalimat tersimpan.',
  );
}
