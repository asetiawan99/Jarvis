import 'package:flutter/material.dart';

import '../../components/chips.dart';
import '../../components/layout.dart';
import '../../theme/tokens.dart';

/// UI-12 Kesiapan pengingat. Tahap A tidak membaca izin sistem, jadi tidak
/// menampilkan status izin palsu: semua tertulis "belum diperiksa".
class ReminderReadinessScreen extends StatelessWidget {
  const ReminderReadinessScreen({super.key});

  static const _checks = [
    (
      Icons.notifications_outlined,
      'Izin notifikasi',
      'Tanpa izin ini, pengingat tersimpan tetapi tidak muncul. Aplikasi akan '
          'menjelaskan manfaatnya sebelum meminta izin.',
    ),
    (
      Icons.alarm,
      'Alarm presisi',
      'Bila tidak tersedia, aplikasi tidak menjanjikan waktu tepat dan akan '
          'menjelaskan perkiraan keterlambatan.',
    ),
    (
      Icons.battery_alert_outlined,
      'Penghemat baterai',
      'Mode hemat daya One UI bisa menunda pengingat. Petunjuk pengecualian '
          'akan ditampilkan.',
    ),
    (
      Icons.restart_alt,
      'Setelah HP dinyalakan ulang',
      'Jadwal dibangun ulang sesudah boot; pengingat yang terlewat diringkas.',
    ),
    (
      Icons.block,
      'Paksa berhenti (force stop)',
      'Setelah force stop, buka aplikasi lagi agar pengingat aktif kembali.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: const ScreenHeader(title: 'Kesiapan pengingat'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.screen,
          AppSpacing.xxxl,
        ),
        children: [
          const NoticeBanner(
            icon: Icons.info_outline,
            background: AppColors.lavender,
            foreground: AppColors.primaryDeep,
            message:
                'Tahap A belum memasang notifikasi atau alarm. Pemeriksaan izin '
                'dan tombol perbaikan aktif di Tahap B.',
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final (icon, title, body) in _checks)
            Padding(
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
                          const InfoPill(
                            label: 'Belum diperiksa',
                            background: AppColors.surfaceMuted,
                            foreground: AppColors.textMuted,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            body,
                            style: text.bodySmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          const OutlinedButton(
            onPressed: null,
            child: Text('Periksa sekarang (Tahap B)'),
          ),
        ],
      ),
    );
  }
}
