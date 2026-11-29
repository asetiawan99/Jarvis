import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/local_ai_controller.dart';
import '../../../domain/ai/model_catalog.dart';
import '../../components/chips.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';

/// Pengaturan → AI Lokal (UI-11, PRD §12): katalog model Qwen, unduh,
/// verifikasi, aktifkan, ganti, dan hapus. Agenda, pengingat, dan riwayat
/// chat tidak bergantung pada layar ini.
class LocalModelScreen extends StatelessWidget {
  const LocalModelScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ai = AppScope.of(context).localAi;
    return Scaffold(
      appBar: const ScreenHeader(title: 'AI Lokal'),
      body: ai == null
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.screen),
              child: NoticeBanner(
                message:
                    'AI lokal tidak tersedia di build ini. Chat memakai '
                    'pemahaman pola dan formulir.',
              ),
            )
          : ListenableBuilder(
              listenable: ai,
              builder: (context, _) => _Body(ai: ai),
            ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.ai});

  final LocalAiController ai;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.xxxl,
      ),
      children: [
        _ActiveCard(ai: ai),
        const SizedBox(height: AppSpacing.md),
        const NoticeBanner(
          icon: Icons.wifi_off_outlined,
          message:
              'Unduhan hanya dimulai saat Anda menekan Unduh (Wi-Fi '
              'disarankan). Setelah terpasang, model berjalan di HP tanpa '
              'internet. Agenda dan pengingat tetap berjalan tanpa model.',
        ),
        _FreeSpace(ai: ai),
        const SizedBox(height: AppSpacing.md),
        _ImportBox(ai: ai),
        const SectionTitle('Katalog model'),
        for (final m in ai.catalog) ...[
          _ModelCard(ai: ai, model: m),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

class _ActiveCard extends StatelessWidget {
  const _ActiveCard({required this.ai});

  final LocalAiController ai;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final active = ai.activeModel;
    final (label, bg, fg) = switch (ai.runtimeStatus) {
      RuntimeStatus.none => (
        'Pola dan formulir',
        AppColors.surfaceMuted,
        AppColors.textMuted,
      ),
      RuntimeStatus.notLoaded => (
        'Aktif · dimuat saat chat dipakai',
        AppColors.primarySoft,
        AppColors.primaryDeep,
      ),
      RuntimeStatus.loading => (
        'Memuat model…',
        AppColors.primarySoft,
        AppColors.primaryDeep,
      ),
      RuntimeStatus.ready => (
        'Aktif · siap',
        AppColors.successSoft,
        AppColors.success,
      ),
      RuntimeStatus.failed => (
        'Gagal dimuat',
        AppColors.dangerSoft,
        AppColors.danger,
      ),
    };
    return Container(
      key: const Key('ai-active-card'),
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
                child: Text(
                  active?.name ?? 'Belum ada model aktif',
                  style: text.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            liveRegion: true,
            child: InfoPill(label: label, background: bg, foreground: fg),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            active == null
                ? 'Chat memakai pemahaman pola dan formulir. Pasang dan '
                      'aktifkan model untuk memahami kalimat yang lebih bebas.'
                : 'Model mengusulkan tindakan; aplikasi memeriksa hasilnya dan '
                      'Anda yang mengonfirmasi sebelum pengingat disimpan.',
            style: text.bodyMedium,
          ),
          if (ai.switching || ai.runtimeStatus == RuntimeStatus.loading) ...[
            const SizedBox(height: AppSpacing.md),
            const LinearProgressIndicator(),
          ],
          if (ai.runtimeMessage != null) ...[
            const SizedBox(height: AppSpacing.md),
            NoticeBanner(
              key: const Key('ai-runtime-message'),
              icon: ai.runtimeStatus == RuntimeStatus.failed
                  ? Icons.error_outline
                  : Icons.info_outline,
              background: ai.runtimeStatus == RuntimeStatus.failed
                  ? AppColors.dangerSoft
                  : AppColors.surfaceMuted,
              foreground: ai.runtimeStatus == RuntimeStatus.failed
                  ? AppColors.danger
                  : AppColors.textMuted,
              message: ai.runtimeMessage!,
            ),
          ],
          if (active != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const Key('ai-deactivate'),
                onPressed: ai.switching
                    ? null
                    : () => unawaited(ai.deactivate()),
                child: const Text('Nonaktifkan (pakai pola dan formulir)'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Impor file GGUF yang sudah ada di HP (tanpa unduh di aplikasi). File
/// diterima hanya bila ukuran dan SHA-256-nya sama dengan katalog.
class _ImportBox extends StatelessWidget {
  const _ImportBox({required this.ai});

  final LocalAiController ai;

  Future<void> _pick(BuildContext context) async {
    final PlatformFile? file;
    try {
      file = await FilePicker.pickFile(dialogTitle: 'Pilih file model GGUF');
    } on Object {
      if (context.mounted) {
        showStatus(context, 'Pemilih file tidak bisa dibuka.');
      }
      return;
    }
    if (file == null) return;
    final id = await ai.importFile(
      name: file.name,
      size: await file.length(),
      data: file.readAsByteStream(),
    );
    if (!context.mounted) return;
    showStatus(
      context,
      id == null ? 'File tidak dipasang.' : (ai.importMessage ?? 'Terpasang.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const Key('ai-import'),
          onPressed: ai.importing || ai.downloading || ai.switching
              ? null
              : () => _pick(context),
          icon: const Icon(Icons.file_open_outlined),
          label: const Text('Impor file model dari HP'),
        ),
        if (ai.importing) ...[
          const SizedBox(height: AppSpacing.sm),
          const LinearProgressIndicator(),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${ai.importMessage ?? 'Menyalin…'} '
            '${ai.importReceived > 0 ? formatBytes(ai.importReceived) : ''}',
            key: const Key('ai-import-progress'),
            style: text.bodySmall,
          ),
        ] else if (ai.importMessage != null) ...[
          const SizedBox(height: AppSpacing.sm),
          NoticeBanner(
            key: const Key('ai-import-message'),
            icon: ai.importFailed ? Icons.error_outline : Icons.check_circle,
            background: ai.importFailed
                ? AppColors.dangerSoft
                : AppColors.successSoft,
            foreground: ai.importFailed ? AppColors.danger : AppColors.success,
            message: ai.importMessage!,
          ),
        ],
      ],
    );
  }
}

class _FreeSpace extends StatefulWidget {
  const _FreeSpace({required this.ai});

  final LocalAiController ai;

  @override
  State<_FreeSpace> createState() => _FreeSpaceState();
}

class _FreeSpaceState extends State<_FreeSpace> {
  int? _free;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant _FreeSpace old) {
    super.didUpdateWidget(old);
    if (!widget.ai.downloading) unawaited(_load());
  }

  Future<void> _load() async {
    final f = await widget.ai.files.freeBytes();
    if (mounted && f != _free) setState(() => _free = f);
  }

  @override
  Widget build(BuildContext context) {
    final f = _free;
    if (f == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Text(
        'Ruang kosong di HP: ${formatBytes(f)}',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: AppColors.textMuted),
      ),
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({required this.ai, required this.model});

  final LocalAiController ai;
  final ModelSpec model;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final e = ai.entry(model.id);
    final active = ai.activeId == model.id;
    final busy = ai.switching;
    return Material(
      key: Key('ai-model-${model.id}'),
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.cardLarge),
        side: BorderSide(
          color: active ? AppColors.primary : AppColors.outline,
          width: active ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                InfoPill(
                  label: model.tier.label,
                  background: AppColors.surfaceMuted,
                  foreground: AppColors.textMuted,
                ),
                if (model.recommended)
                  const InfoPill(
                    label: 'Rekomendasi A26',
                    icon: Icons.thumb_up_alt_outlined,
                    background: AppColors.successSoft,
                    foreground: AppColors.success,
                  ),
                if (model.experimental)
                  const InfoPill(
                    label: 'Eksperimental',
                    icon: Icons.science_outlined,
                    background: AppColors.warningSoft,
                    foreground: AppColors.warning,
                  ),
                if (active)
                  const InfoPill(
                    label: 'Aktif',
                    icon: Icons.check_circle_outline,
                    background: AppColors.primarySoft,
                    foreground: AppColors.primaryDeep,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(model.name, style: text.titleMedium),
            Text(
              '${model.quantization} · ${formatBytes(model.sizeBytes)}',
              style: text.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
            if (model.note.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(model.note, style: text.bodySmall),
            ],
            const SizedBox(height: AppSpacing.sm),
            _status(context, e),
            if (e.message != null) ...[
              const SizedBox(height: AppSpacing.sm),
              NoticeBanner(
                key: Key('ai-message-${model.id}'),
                icon: e.status == InstallStatus.failed
                    ? Icons.error_outline
                    : Icons.info_outline,
                background: e.status == InstallStatus.failed
                    ? AppColors.dangerSoft
                    : AppColors.surfaceMuted,
                foreground: e.status == InstallStatus.failed
                    ? AppColors.danger
                    : AppColors.textMuted,
                message: e.message!,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: _actions(context, e, active, busy),
            ),
            Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: Key('ai-details-${model.id}'),
                tilePadding: EdgeInsets.zero,
                title: Text('Detail file', style: text.bodyMedium),
                children: [
                  _detail('Sumber', model.repo),
                  _detail('File', model.fileName),
                  _detail('Revisi', model.revision.substring(0, 12)),
                  _detail('Ukuran', '${model.sizeBytes} byte'),
                  _detail('SHA-256', model.sha256),
                  _detail(
                    'Lisensi',
                    '${model.license} (model asal ${model.upstream})',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detail(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 72, child: Text(label)),
        Expanded(child: SelectableText(value)),
      ],
    ),
  );

  Widget _status(BuildContext context, ModelEntry e) {
    final text = Theme.of(context).textTheme;
    switch (e.status) {
      case InstallStatus.downloading:
        final p = model.sizeBytes == 0 ? 0.0 : e.received / model.sizeBytes;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(value: p.clamp(0.0, 1.0)),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Mengunduh ${formatBytes(e.received)} dari '
              '${formatBytes(model.sizeBytes)} (${(p * 100).floor()}%)',
              key: Key('ai-progress-${model.id}'),
              style: text.bodySmall,
            ),
          ],
        );
      case InstallStatus.verifying:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const LinearProgressIndicator(),
            const SizedBox(height: AppSpacing.xs),
            Text('Memeriksa ukuran dan checksum…', style: text.bodySmall),
          ],
        );
      case InstallStatus.unavailable:
        return const InfoPill(
          label: 'Belum tersedia',
          background: AppColors.surfaceMuted,
          foreground: AppColors.textMuted,
        );
      case InstallStatus.notInstalled:
        return InfoPill(
          label: e.partialBytes > 0
              ? 'Unduhan terhenti di ${formatBytes(e.partialBytes)}'
              : 'Belum terpasang',
          background: AppColors.surfaceMuted,
          foreground: AppColors.textMuted,
        );
      case InstallStatus.installed:
        return const InfoPill(
          label: 'Terpasang · terverifikasi',
          icon: Icons.verified_outlined,
          background: AppColors.successSoft,
          foreground: AppColors.success,
        );
      case InstallStatus.failed:
        return const InfoPill(
          label: 'Gagal',
          background: AppColors.dangerSoft,
          foreground: AppColors.danger,
        );
    }
  }

  List<Widget> _actions(
    BuildContext context,
    ModelEntry e,
    bool active,
    bool busy,
  ) {
    final id = model.id;
    switch (e.status) {
      case InstallStatus.unavailable:
        return [
          const FilledButton(onPressed: null, child: Text('Belum tersedia')),
        ];
      case InstallStatus.downloading:
        return [
          OutlinedButton(
            key: Key('ai-cancel-$id'),
            onPressed: () => ai.cancelDownload(id),
            child: const Text('Batalkan'),
          ),
        ];
      case InstallStatus.verifying:
        return const [];
      case InstallStatus.notInstalled:
        return [
          FilledButton(
            key: Key('ai-download-$id'),
            onPressed: ai.downloading ? null : () => _download(context),
            child: Text(e.partialBytes > 0 ? 'Lanjutkan unduhan' : 'Unduh'),
          ),
          if (e.partialBytes > 0) _deleteButton(context, label: 'Hapus sisa'),
        ];
      case InstallStatus.failed:
        return [
          FilledButton(
            key: Key('ai-retry-$id'),
            onPressed: ai.downloading ? null : () => unawaited(ai.retry(id)),
            child: const Text('Coba lagi'),
          ),
          if (e.partialBytes > 0) _deleteButton(context, label: 'Hapus sisa'),
        ];
      case InstallStatus.installed:
        return [
          if (!active)
            FilledButton(
              key: Key('ai-activate-$id'),
              onPressed: busy ? null : () => _activate(context),
              child: const Text('Aktifkan'),
            ),
          _deleteButton(context),
        ];
    }
  }

  Widget _deleteButton(BuildContext context, {String label = 'Hapus'}) =>
      OutlinedButton(
        key: Key('ai-delete-${model.id}'),
        onPressed: ai.switching ? null : () => _delete(context),
        child: Text(label),
      );

  Future<void> _download(BuildContext context) async {
    final ok = await confirmAction(
      context,
      title: 'Unduh ${model.name}?',
      message:
          'Ukuran ${formatBytes(model.sizeBytes)} dari ${model.repo} '
          '(lisensi ${model.license}). Wi-Fi disarankan. File diperiksa '
          'ukuran dan checksum-nya sebelum bisa dipakai.',
      confirmLabel: 'Unduh',
    );
    if (ok) unawaited(ai.download(model.id));
  }

  Future<void> _activate(BuildContext context) async {
    final ok = await ai.activate(model.id);
    if (!context.mounted) return;
    showStatus(
      context,
      ok
          ? '${model.name} aktif.'
          : (ai.runtimeMessage ?? '${model.name} tidak bisa diaktifkan.'),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmAction(
      context,
      title: 'Hapus ${model.name}?',
      message:
          'File model dihapus dari HP. Agenda, pengingat, dan riwayat chat '
          'tidak ikut terhapus.${ai.activeId == model.id ? ' Chat kembali '
                    'memakai pemahaman pola dan formulir.' : ''}',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok) return;
    await ai.delete(model.id);
    if (context.mounted) showStatus(context, '${model.name} dihapus.');
  }
}
