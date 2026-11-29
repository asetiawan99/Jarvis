import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../theme/tokens.dart';
import 'layout.dart';

/// Banner di Beranda: pengingat terhambat (izin) dan perubahan zona waktu
/// (PRD §8, §10). Tidak tampil bila semuanya normal.
class ReminderBanners extends StatelessWidget {
  const ReminderBanners({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final reminders = services.reminders;
    if (reminders == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: reminders,
      builder: (context, _) {
        final status = reminders.status;
        final from = status.zoneChangedFrom;
        return Column(
          children: [
            if (status.blocked) ...[
              const SizedBox(height: AppSpacing.md),
              NoticeBanner(
                key: const Key('banner-blocked'),
                icon: Icons.notifications_off_outlined,
                background: AppColors.warningSoft,
                foreground: AppColors.warning,
                message:
                    'Pengingat terhambat: notifikasi belum diizinkan. Ketuk '
                    'untuk memperbaiki.',
                onTap: () => AppRoutes.openReadiness(context),
              ),
            ],
            if (from != null && status.zoneId != null) ...[
              const SizedBox(height: AppSpacing.md),
              NoticeBanner(
                key: const Key('banner-zone'),
                icon: Icons.public,
                background: AppColors.primarySoft,
                foreground: AppColors.primaryDeep,
                message:
                    'Zona waktu HP berubah dari $from ke ${status.zoneId}. '
                    'Jam kegiatan tetap sama; pengingat dihitung ulang di '
                    'zona baru. Ketuk untuk menutup.',
                onTap: () => unawaited(reminders.dismissZoneNotice()),
              ),
            ],
          ],
        );
      },
    );
  }
}
