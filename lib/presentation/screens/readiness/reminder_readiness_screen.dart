import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app/app_scope.dart';
import '../../../app/reminder_service.dart';
import '../../components/chips.dart';
import '../../components/layout.dart';
import '../../format/id_format.dart';
import '../../theme/tokens.dart';

/// UI-12 Kesiapan pengingat (PRD §10): status izin dan pembatasan sistem
/// yang benar-benar dibaca dari Android, beserta tombol perbaikannya.
class ReminderReadinessScreen extends StatefulWidget {
  const ReminderReadinessScreen({super.key});

  @override
  State<ReminderReadinessScreen> createState() =>
      _ReminderReadinessScreenState();
}

class _ReminderReadinessScreenState extends State<ReminderReadinessScreen>
    with WidgetsBindingObserver {
  bool? _battery;
  bool? _fullScreen;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Kembali dari pengaturan sistem: periksa ulang.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final services = AppScope.of(context);
    setState(() => _checking = true);
    final battery = await services.controls?.batteryUnrestricted();
    final fullScreen = await services.controls?.fullScreenAllowed();
    await services.reminders?.reconcile();
    if (!mounted) return;
    setState(() {
      _battery = battery;
      _fullScreen = fullScreen;
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final reminders = services.reminders;
    final controls = services.controls;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const ScreenHeader(title: 'Kesiapan pengingat'),
      body: ListenableBuilder(
        listenable: reminders ?? services.settings,
        builder: (context, _) {
          final status = reminders?.status;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              AppSpacing.xxxl,
            ),
            children: [
              if (status == null)
                const NoticeBanner(
                  icon: Icons.info_outline,
                  message:
                      'Penjadwal notifikasi tidak tersedia pada mode ini '
                      '(data contoh).',
                )
              else
                _Summary(status: status),
              const SizedBox(height: AppSpacing.lg),
              _CheckCard(
                key: const Key('ready-notif'),
                icon: Icons.notifications_outlined,
                title: 'Izin notifikasi',
                state: status == null || !status.checked
                    ? _State.unknown
                    : status.notificationsEnabled
                    ? _State.ok
                    : _State.blocked,
                okLabel: 'Diizinkan',
                badLabel: 'Ditolak',
                body:
                    'Tanpa izin ini, kegiatan tetap tersimpan tetapi pengingat '
                    'tidak tampil.',
                actionLabel: 'Izinkan notifikasi',
                onAction: controls == null
                    ? null
                    : () async {
                        await controls.requestNotifications();
                        await _refresh();
                      },
              ),
              _CheckCard(
                key: const Key('ready-exact'),
                icon: Icons.alarm,
                title: 'Alarm presisi',
                state: status == null || !status.checked
                    ? _State.unknown
                    : status.exactAllowed
                    ? _State.ok
                    : _State.warning,
                okLabel: 'Aktif',
                badLabel: 'Tidak aktif',
                body: status?.exactAllowed ?? false
                    ? 'Pengingat dipasang sebagai alarm tepat waktu.'
                    : 'Tanpa izin "Alarm & pengingat", Android boleh menunda '
                          'pengingat beberapa menit, terutama saat HP diam lama. '
                          'Aktifkan agar pengingat tepat waktu.',
                actionLabel: 'Buka pengaturan alarm',
                onAction: controls == null
                    ? null
                    : () async {
                        await controls.requestExactAlarms();
                        await _refresh();
                      },
              ),
              _CheckCard(
                key: const Key('ready-fullscreen'),
                icon: Icons.alarm_on_outlined,
                title: 'Layar alarm penuh',
                state: _fullScreen == null
                    ? _State.unknown
                    : _fullScreen!
                    ? _State.ok
                    : _State.warning,
                okLabel: 'Diizinkan',
                badLabel: 'Belum diizinkan',
                body: _fullScreen ?? false
                    ? 'Kegiatan berjenis Alarm tampil di layar penuh, juga '
                          'saat HP terkunci, dan berbunyi sampai dimatikan '
                          '(paling lama 10 menit).'
                    : 'Izinkan "Notifikasi layar penuh" agar alarm tampil di '
                          'atas layar kunci. Tanpa izin ini alarm tetap '
                          'berbunyi, tetapi hanya sebagai notifikasi.',
                actionLabel: 'Izinkan layar penuh',
                onAction: controls == null
                    ? null
                    : () async {
                        await controls.requestFullScreen();
                        await _refresh();
                      },
              ),
              _CheckCard(
                key: const Key('ready-battery'),
                icon: Icons.battery_alert_outlined,
                title: 'Optimasi baterai',
                state: _battery == null
                    ? _State.unknown
                    : _battery!
                    ? _State.ok
                    : _State.warning,
                okLabel: 'Dikecualikan',
                badLabel: 'Dioptimalkan',
                body:
                    'One UI bisa menidurkan aplikasi yang jarang dibuka sehingga '
                    'pengingat tertunda. Kecualikan RITME dari '
                    'optimasi baterai, dan pastikan tidak masuk daftar '
                    '"Aplikasi tidur" di pengaturan Baterai HP.',
                actionLabel: 'Kecualikan dari optimasi',
                onAction: controls == null
                    ? null
                    : () async {
                        await controls.requestBatteryUnrestricted();
                        await _refresh();
                      },
              ),
              const _InfoCard(
                icon: Icons.restart_alt,
                title: 'Setelah HP dinyalakan ulang',
                body:
                    'Pengingat dipasang ulang otomatis setelah HP menyala. Bila '
                    'beberapa pengingat terlewat saat HP mati, aplikasi '
                    'meringkasnya menjadi satu notifikasi.',
              ),
              const _InfoCard(
                icon: Icons.block,
                title: 'Paksa berhenti (force stop)',
                body:
                    'Setelah "Paksa berhenti" di pengaturan aplikasi, Android '
                    'mematikan semua alarm aplikasi. Buka RITME '
                    'sekali agar pengingat aktif kembali.',
              ),
              const _InfoCard(
                icon: Icons.volume_up_outlined,
                title: 'Suara pengingat',
                body:
                    'Notifikasi: nada dan volume alarm HP; saat HP getar atau '
                    'senyap, Android hanya menggetarkannya. Alarm (pilih di '
                    'kegiatan atau kategori): nada alarm diputar sendiri, '
                    'juga saat HP senyap, sampai Anda menekan Matikan atau '
                    'Tunda. Bila volume alarm nol, tidak berbunyi. Jangan '
                    'Ganggu yang mengizinkan alarm ikut membunyikan alarm.',
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton.tonalIcon(
                key: const Key('ready-test-sound'),
                onPressed: reminders == null
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await reminders.sendTestNotification();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Notifikasi uji dikirim. Bila tidak berbunyi, '
                              'naikkan volume alarm atau periksa izin '
                              'notifikasi.',
                            ),
                          ),
                        );
                      },
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Uji suara pengingat'),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton.tonalIcon(
                key: const Key('ready-test-alarm'),
                onPressed: controls == null
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await controls.testAlarm();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Alarm uji berbunyi 5 detik lagi. Coba kunci '
                              'layar atau senyapkan HP.',
                            ),
                          ),
                        );
                      },
                icon: const Icon(Icons.alarm),
                label: const Text('Uji alarm (5 detik)'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                key: const Key('ready-recheck'),
                onPressed: _checking || reminders == null ? null : _refresh,
                icon: const Icon(Icons.refresh),
                label: Text(_checking ? 'Memeriksa…' : 'Periksa ulang'),
              ),
              if (status?.lastReconciled != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Jadwal disusun terakhir ${IdFormat.time(status!.lastReconciled!)}'
                  ' · ${status.scheduledCount} pengingat terpasang untuk 30 hari '
                  'ke depan'
                  '${status.zoneId == null ? '' : ' · zona ${status.zoneId}'}.',
                  style: text.bodySmall?.copyWith(color: AppColors.textMuted),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.status});

  final ReminderStatus status;

  @override
  Widget build(BuildContext context) {
    if (!status.checked) {
      return const NoticeBanner(message: 'Memeriksa kesiapan pengingat…');
    }
    if (status.error != null) {
      return NoticeBanner(
        icon: Icons.error_outline,
        background: AppColors.dangerSoft,
        foreground: AppColors.danger,
        message: status.error!,
      );
    }
    if (status.blocked) {
      return const NoticeBanner(
        icon: Icons.notifications_off_outlined,
        background: AppColors.dangerSoft,
        foreground: AppColors.danger,
        message:
            'Pengingat terhambat: notifikasi belum diizinkan. Agenda tetap '
            'bisa dipakai.',
      );
    }
    if (!status.exactAllowed) {
      return const NoticeBanner(
        icon: Icons.schedule,
        background: AppColors.warningSoft,
        foreground: AppColors.warning,
        message:
            'Pengingat aktif, tetapi waktunya bisa tertunda beberapa menit '
            'karena alarm presisi belum diaktifkan.',
      );
    }
    return const NoticeBanner(
      icon: Icons.check_circle_outline,
      background: AppColors.primarySoft,
      foreground: AppColors.primaryDeep,
      message: 'Pengingat siap dan dipasang sebagai alarm tepat waktu.',
    );
  }
}

enum _State { unknown, ok, warning, blocked }

class _CheckCard extends StatelessWidget {
  const _CheckCard({
    required this.icon,
    required this.title,
    required this.state,
    required this.okLabel,
    required this.badLabel,
    required this.body,
    required this.actionLabel,
    required this.onAction,
    super.key,
  });

  final IconData icon;
  final String title;
  final _State state;
  final String okLabel;
  final String badLabel;
  final String body;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final (label, bg, fg) = switch (state) {
      _State.unknown => (
        'Belum diperiksa',
        AppColors.surfaceMuted,
        AppColors.textMuted,
      ),
      _State.ok => (okLabel, AppColors.primarySoft, AppColors.primaryDeep),
      _State.warning => (badLabel, AppColors.warningSoft, AppColors.warning),
      _State.blocked => (badLabel, AppColors.dangerSoft, AppColors.danger),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleSmall),
                  const SizedBox(height: 4),
                  InfoPill(label: label, background: bg, foreground: fg),
                  const SizedBox(height: 6),
                  Text(
                    body,
                    style: text.bodySmall?.copyWith(color: AppColors.textMuted),
                  ),
                  if (state == _State.warning || state == _State.blocked) ...[
                    const SizedBox(height: AppSpacing.sm),
                    FilledButton.tonal(
                      onPressed: onAction,
                      child: Text(actionLabel),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.titleSmall),
                  const SizedBox(height: 6),
                  Text(
                    body,
                    style: text.bodySmall?.copyWith(color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
