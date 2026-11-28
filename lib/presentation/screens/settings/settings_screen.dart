import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../components/chips.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';

/// UI-06 Pengaturan.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final settings = services.settings;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([settings, services.simulation]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.lg,
            AppSpacing.screen,
            AppSpacing.bottomClearance - 40,
          ),
          children: [
            Semantics(
              header: true,
              child: Text('Pengaturan', style: text.headlineMedium),
            ),
            const SizedBox(height: AppSpacing.sm),
            const Align(
              alignment: Alignment.centerLeft,
              child: SampleDataBadge(label: 'Prototipe Tahap A'),
            ),
            const SectionTitle('Profil'),
            SectionCard(
              children: [
                DetailRow(
                  key: const Key('settings-name'),
                  icon: Icons.badge_outlined,
                  label: 'Nama tampilan',
                  value: settings.displayName,
                  onTap: () => _editName(context),
                ),
              ],
            ),
            const SectionTitle('Pengingat'),
            SectionCard(
              children: [
                DetailRow(
                  key: const Key('settings-readiness'),
                  icon: Icons.notifications_active_outlined,
                  label: 'Kesiapan pengingat',
                  value: 'Belum diperiksa',
                  onTap: () => AppRoutes.openReadiness(context),
                ),
              ],
            ),
            const SectionTitle('Privasi'),
            SectionCard(
              children: [
                SwitchListTile(
                  key: const Key('settings-lock'),
                  value: settings.hideOnLockScreen,
                  onChanged: (v) => unawaited(settings.setHideOnLockScreen(v)),
                  secondary: const Icon(Icons.lock_outline),
                  title: const Text('Sembunyikan isi di layar kunci'),
                  subtitle: const Text(
                    'Notifikasi hanya menampilkan "Ada pengingat kegiatan". '
                    'Berlaku setelah notifikasi aktif (Tahap B).',
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Text(
                    'Tanpa login, tanpa internet, tanpa analytics. Semua data '
                    'diproses di perangkat ini.',
                  ),
                ),
              ],
            ),
            const SectionTitle('Asisten'),
            SectionCard(
              children: [
                DetailRow(
                  key: const Key('settings-open-chat'),
                  icon: Icons.chat_bubble_outline,
                  label: 'Buka Asisten',
                  onTap: () => AppRoutes.openChat(context),
                ),
                DetailRow(
                  key: const Key('settings-reset-fab'),
                  icon: Icons.restart_alt,
                  label: 'Reset posisi tombol chat',
                  onTap: () async {
                    await settings.resetChatPosition();
                    if (context.mounted) {
                      showStatus(
                        context,
                        'Tombol chat kembali ke kanan bawah.',
                      );
                    }
                  },
                ),
                DetailRow(
                  key: const Key('settings-reset-chat'),
                  icon: Icons.delete_sweep_outlined,
                  label: 'Hapus riwayat chat',
                  onTap: () async {
                    final ok = await confirmAction(
                      context,
                      title: 'Hapus riwayat chat?',
                      message:
                          'Percakapan dan draf yang belum disimpan dihapus. '
                          'Agenda tidak ikut terhapus.',
                      confirmLabel: 'Hapus',
                      destructive: true,
                    );
                    if (!ok || !context.mounted) return;
                    services.chat.reset();
                    showStatus(context, 'Riwayat chat dihapus.');
                  },
                ),
                DetailRow(
                  key: const Key('settings-model'),
                  icon: Icons.memory_outlined,
                  label: 'Model lokal',
                  value: 'Belum tersedia',
                  onTap: () => AppRoutes.openLocalModel(context),
                ),
              ],
            ),
            const SectionTitle('Data'),
            SectionCard(
              children: [
                DetailRow(
                  key: const Key('settings-import'),
                  icon: Icons.upload_file_outlined,
                  label: 'Impor jadwal',
                  onTap: () => AppRoutes.openImport(context),
                ),
                const DetailRow(
                  icon: Icons.backup_outlined,
                  label: 'Cadangkan dan pulihkan',
                  value: 'Tahap B',
                  enabled: false,
                ),
              ],
            ),
            const SectionTitle('Pengembangan'),
            SectionCard(
              children: [
                DetailRow(
                  key: const Key('settings-debug'),
                  icon: Icons.tune,
                  label: 'Simulasi keadaan layar',
                  value: services.simulation.hasOverrides ? 'Aktif' : null,
                  onTap: () => AppRoutes.openDebug(context),
                ),
                const DetailRow(
                  icon: Icons.info_outline,
                  label: 'Versi',
                  value: '0.1.0 · Tahap A (UI)',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editName(BuildContext context) async {
    final settings = AppScope.of(context).settings;
    final result = await showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(initial: settings.displayName),
    );
    if (result == null) return;
    await settings.setDisplayName(result);
    if (context.mounted) showStatus(context, 'Nama tampilan disimpan.');
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nama tampilan'),
      content: TextField(
        key: const Key('name-field'),
        controller: _controller,
        autofocus: true,
        maxLength: 30,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Nama'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('name-save'),
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
