import 'package:flutter/material.dart';

import '../app/app_scope.dart';
import '../domain/models.dart';

/// Teks status pengingat yang faktual setelah menyimpan/menunda
/// (PRD §4: jangan menyebut "sudah dijadwalkan" bila belum bisa tampil).
abstract final class ReminderFeedback {
  static String afterSave(AppServices services, EventSpec spec, DateTime now) {
    if (services.repository.isSampleData) return 'Data contoh di memori.';
    if (spec.allDay || spec.reminder == ReminderOption.none) {
      return 'Tanpa pengingat.';
    }
    final offset = spec.reminder.offset;
    final at = offset == null ? null : spec.start.subtract(offset);
    if (at != null && !at.isAfter(now)) {
      return 'Waktu pengingat sudah lewat, jadi tidak ada alarm.';
    }
    return _blocked(services) ??
        'Pengingat: ${spec.reminder.label.toLowerCase()}.';
  }

  static String afterSnooze(AppServices services) {
    if (services.repository.isSampleData) return 'Data contoh di memori.';
    return _blocked(services) ?? 'Alarm dipindahkan.';
  }

  /// Null bila notifikasi bisa tampil atau belum diperiksa.
  static String? _blocked(AppServices services) {
    final status = services.reminders?.status;
    if (status == null || !status.checked) return null;
    if (!status.notificationsEnabled) {
      return 'Notifikasi belum diizinkan, jadi pengingat tidak akan tampil.';
    }
    return null;
  }

  /// Setelah pengingat disimpan: jelaskan manfaat izin notifikasi lalu
  /// minta izin sistem. Otomatis hanya sekali; selanjutnya lewat layar
  /// Kesiapan pengingat (PRD §4).
  static Future<void> maybeAskPermission(BuildContext context) async {
    final services = AppScope.of(context);
    final reminders = services.reminders;
    final controls = services.controls;
    if (reminders == null || controls == null) return;
    if (services.settings.notificationRationaleShown) return;
    await reminders.reconcile();
    if (reminders.status.notificationsEnabled || !context.mounted) return;
    await services.settings.markNotificationRationaleShown();
    if (!context.mounted) return;
    final allow = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.notifications_active_outlined),
        title: const Text('Izinkan notifikasi?'),
        content: const Text(
          'Pengingat Pribadi memakai notifikasi untuk mengingatkan kegiatan '
          'tepat waktu. Tanpa izin ini, kegiatan tetap tersimpan dan agenda '
          'tetap bisa dipakai, tetapi pengingat tidak tampil.\n\n'
          'Isi kegiatan disembunyikan di layar kunci.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Izinkan'),
          ),
        ],
      ),
    );
    if (allow != true) return;
    await controls.requestNotifications();
    await reminders.reconcile();
  }
}
