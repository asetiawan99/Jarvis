import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/routes.dart';
import '../../components/chips.dart';
import '../../components/dialogs.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';
import '../../../app/app_info.dart';
import '../../../domain/category_catalog.dart';
import 'category_screen.dart';
import 'privacy_screen.dart';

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
        listenable: Listenable.merge([
          settings,
          services.simulation,
          ?services.reminders,
        ]),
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
            if (services.repository.isSampleData) ...[
              const SizedBox(height: AppSpacing.sm),
              const Align(
                alignment: Alignment.centerLeft,
                child: SampleDataBadge(),
              ),
            ],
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
                  value: _readinessLabel(services),
                  onTap: () => AppRoutes.openReadiness(context),
                ),
              ],
            ),
            const SectionTitle('Kegiatan'),
            SectionCard(
              children: [
                DetailRow(
                  key: const Key('settings-categories'),
                  icon: Icons.label_outline,
                  label: 'Kategori',
                  value: '${CategoryCatalog.current.items.length}',
                  onTap: () => CategoryListScreen.open(context),
                ),
              ],
            ),
            const SectionTitle('Privasi'),
            SectionCard(
              children: [
                SwitchListTile(
                  key: const Key('settings-lock'),
                  value: settings.hideOnLockScreen,
                  onChanged: (v) async {
                    await settings.setHideOnLockScreen(v);
                    // Pengingat terjadwal dipasang ulang dengan setelan baru.
                    unawaited(services.reminders?.reconcile());
                  },
                  secondary: const Icon(Icons.lock_outline),
                  title: const Text('Sembunyikan isi di layar kunci'),
                  subtitle: const Text(
                    'Saat HP terkunci, notifikasi hanya menampilkan nama '
                    'aplikasi; judul kegiatan tampil setelah dibuka.',
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Text(
                    'Tanpa login, tanpa analytics. Semua data diproses di '
                    'perangkat ini. Internet hanya dipakai saat Anda mengunduh '
                    'model di AI Lokal; isi agenda dan chat tidak dikirim.',
                  ),
                ),
                DetailRow(
                  key: const Key('settings-privacy'),
                  icon: Icons.privacy_tip_outlined,
                  label: 'Kebijakan privasi',
                  onTap: () => PrivacyScreen.open(context),
                ),
                DetailRow(
                  key: const Key('settings-licenses'),
                  icon: Icons.gavel_outlined,
                  label: 'Lisensi pihak ketiga',
                  onTap: () => openLicenses(context),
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
                ListenableBuilder(
                  listenable: services.localAi ?? ValueNotifier(0),
                  builder: (context, _) => DetailRow(
                    key: const Key('settings-model'),
                    icon: Icons.memory_outlined,
                    label: 'AI Lokal',
                    value:
                        services.localAi?.activeModel?.name ??
                        'Belum ada model',
                    onTap: () => AppRoutes.openLocalModel(context),
                  ),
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
                DetailRow(
                  key: const Key('settings-backup'),
                  icon: Icons.backup_outlined,
                  label: 'Cadangkan dan pulihkan',
                  value: services.backup == null ? 'Tidak tersedia' : null,
                  enabled: services.backup != null,
                  onTap: services.backup == null
                      ? null
                      : () => AppRoutes.openBackup(context),
                ),
              ],
            ),
            const SectionTitle('Pengembangan'),
            SectionCard(
              children: [
                DetailRow(
                  key: const Key('settings-debug'),
                  icon: Icons.tune,
                  label: 'Alat pengembang',
                  value: services.simulation.hasOverrides ? 'Aktif' : null,
                  onTap: () => AppRoutes.openDebug(context),
                ),
                const DetailRow(
                  icon: Icons.info_outline,
                  label: 'Versi',
                  value: '${AppInfo.version} · ${AppInfo.stage}',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _readinessLabel(AppServices services) {
    final status = services.reminders?.status;
    if (status == null) return 'Tidak tersedia';
    if (!status.checked) return 'Memeriksa…';
    if (!status.notificationsEnabled) return 'Terhambat';
    if (!status.exactAllowed) return 'Kurang presisi';
    return 'Siap';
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
