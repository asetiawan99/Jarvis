import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/backup_port.dart';
import '../../../domain/clock.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';

/// Cadangkan dan pulihkan (PRD §16): file terenkripsi kata sandi lewat
/// pemilih file Android. Tidak ada unggahan cloud.
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _busy = false;
  String? _busyLabel;

  Future<void> _run(String label, Future<void> Function() task) async {
    setState(() {
      _busy = true;
      _busyLabel = label;
    });
    try {
      await task();
    } on BackupException catch (e) {
      if (mounted) showStatus(context, e.message);
    } on Object {
      if (mounted) {
        showStatus(context, 'Gagal. Tidak ada data yang diubah.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _busyLabel = null;
        });
      }
    }
  }

  Future<void> _create() async {
    final backup = AppScope.of(context).backup!;
    final clock = AppScope.of(context).clock;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _PasswordDialog(confirm: true),
    );
    if (password == null || !mounted) return;
    await _run('Mengenkripsi cadangan…', () async {
      final bytes = await backup.create(password);
      final day = localKey(clock.now()).substring(0, 10);
      final uri = await FilePicker.saveFile(
        dialogTitle: 'Simpan cadangan',
        fileName: 'pengingat-pribadi-$day.ppbak',
        bytes: bytes,
      );
      if (!mounted) return;
      showStatus(
        context,
        uri == null
            ? 'Penyimpanan dibatalkan.'
            : 'Cadangan tersimpan. Simpan kata sandinya di tempat aman.',
      );
    });
  }

  Future<void> _restore() async {
    final services = AppScope.of(context);
    final backup = services.backup!;
    final file = await FilePicker.pickFile(dialogTitle: 'Pilih file cadangan');
    if (file == null || !mounted) return;
    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } on Object {
      if (mounted) showStatus(context, 'File tidak bisa dibaca.');
      return;
    }
    if (!mounted) return;
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _PasswordDialog(confirm: false),
    );
    if (password == null || !mounted) return;
    BackupPreview? preview;
    await _run('Membuka cadangan…', () async {
      preview = await backup.inspect(bytes, password);
    });
    final p = preview;
    if (p == null || !mounted) return;
    final ok = await confirmAction(
      context,
      title: 'Ganti seluruh data?',
      message:
          'Cadangan dibuat ${IdFormat.fullDate(p.createdAt)} '
          '${IdFormat.time(p.createdAt)} (versi ${p.appVersion}). Berisi '
          '${p.eventCount} kegiatan, ${p.occurrenceCount} kemunculan, dan '
          '${p.batchCount} kelompok impor.\n\n'
          'Semua agenda di HP ini akan diganti. Data sekarang disimpan dulu '
          'sebagai cadangan otomatis di penyimpanan internal aplikasi.',
      confirmLabel: 'Ganti data',
      destructive: true,
    );
    if (!ok || !mounted) return;
    await _run('Memulihkan…', () async {
      await backup.restore(p);
      if (mounted) {
        showStatus(context, 'Data dipulihkan dan pengingat disusun ulang.');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final available = AppScope.of(context).backup != null;
    return Scaffold(
      appBar: const ScreenHeader(title: 'Cadangkan dan pulihkan'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.screen,
          AppSpacing.xxxl,
        ),
        children: [
          const NoticeBanner(
            icon: Icons.lock_outline,
            message:
                'Cadangan dienkripsi dengan kata sandi (AES-256). Kata sandi '
                'tidak disimpan di mana pun: lupa kata sandi berarti cadangan '
                'tidak bisa dipulihkan.',
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Buat cadangan', style: text.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Berisi kegiatan, riwayat selesai, kelompok impor, dan pengaturan. '
            'Riwayat chat tidak ikut. Simpan file di folder pilihanmu, misalnya '
            'Download atau kartu memori.',
            style: text.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            key: const Key('backup-create'),
            onPressed: !available || _busy ? null : _create,
            icon: const Icon(Icons.save_alt),
            label: const Text('Buat cadangan'),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text('Pulihkan', style: text.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Mengganti seluruh data dengan isi cadangan (tidak digabung). '
            'Kata sandi salah atau file rusak tidak mengubah apa pun.',
            style: text.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            key: const Key('backup-restore'),
            onPressed: !available || _busy ? null : _restore,
            icon: const Icon(Icons.restore),
            label: const Text('Pulihkan dari file'),
          ),
          if (_busy) ...[
            const SizedBox(height: AppSpacing.xl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: AppSpacing.md),
                Flexible(child: Text(_busyLabel ?? 'Memproses…')),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.confirm});

  /// Buat cadangan: minta kata sandi dua kali.
  final bool confirm;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  String? _error;
  bool _obscure = true;

  static const int _min = 8;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _submit() {
    final p = _first.text;
    if (widget.confirm && p.length < _min) {
      setState(() => _error = 'Minimal $_min karakter.');
      return;
    }
    if (widget.confirm && p != _second.text) {
      setState(() => _error = 'Kata sandi tidak sama.');
      return;
    }
    if (p.isEmpty) {
      setState(() => _error = 'Isi kata sandi.');
      return;
    }
    Navigator.of(context).pop(p);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.confirm ? 'Kata sandi cadangan' : 'Kata sandi'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('backup-pass-1'),
              controller: _first,
              obscureText: _obscure,
              autofocus: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Kata sandi',
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Tampilkan' : 'Sembunyikan',
                  icon: Icon(
                    _obscure ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            if (widget.confirm) ...[
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('backup-pass-2'),
                controller: _second,
                obscureText: _obscure,
                enableSuggestions: false,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Ulangi'),
                onSubmitted: (_) => _submit(),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('backup-pass-ok'),
          onPressed: _submit,
          child: const Text('Lanjut'),
        ),
      ],
    );
  }
}
