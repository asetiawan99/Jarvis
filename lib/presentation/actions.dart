import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app_scope.dart';
import '../domain/models.dart';
import 'components/dialogs.dart';
import 'format/id_format.dart';
import 'reminder_feedback.dart';

/// Tindakan bersama untuk Beranda, Agenda, dan Detail. Semua lewat
/// repository yang sama (PRD §15).
abstract final class AgendaActions {
  static Future<void> markDone(BuildContext context, Occurrence o) async {
    final services = AppScope.of(context);
    final repo = services.repository;
    final messenger = ScaffoldMessenger.of(context);
    await repo.markDone(o.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('"${o.title}" ditandai selesai.'),
          action: SnackBarAction(
            label: 'Urungkan',
            onPressed: () => unawaited(repo.undoDone(o.id)),
          ),
        ),
      );
  }

  static Future<void> undoDone(BuildContext context, Occurrence o) async {
    await AppScope.of(context).repository.undoDone(o.id);
    if (context.mounted) showStatus(context, '"${o.title}" aktif kembali.');
  }

  /// Tunda pengingat satu occurrence (PRD §9): 10 menit, 30 menit, atau
  /// waktu tertentu. Hanya untuk occurrence aktif.
  static Future<void> snooze(BuildContext context, Occurrence o) async {
    if (!o.isActive) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Tunda pengingat',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              ListTile(
                key: const Key('snooze-10'),
                leading: const Icon(Icons.snooze),
                title: const Text('10 menit'),
                onTap: () => Navigator.pop(context, '10'),
              ),
              ListTile(
                key: const Key('snooze-30'),
                leading: const Icon(Icons.snooze),
                title: const Text('30 menit'),
                onTap: () => Navigator.pop(context, '30'),
              ),
              ListTile(
                key: const Key('snooze-pick'),
                leading: const Icon(Icons.event),
                title: const Text('Pilih waktu'),
                onTap: () => Navigator.pop(context, 'pick'),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    await snoozeWith(context, o, choice);
  }

  static Future<void> snoozeWith(
    BuildContext context,
    Occurrence o,
    String choice,
  ) async {
    final services = AppScope.of(context);
    final now = services.clock.now();
    DateTime? until;
    switch (choice) {
      case '10':
        until = now.add(const Duration(minutes: 10));
      case '30':
        until = now.add(const Duration(minutes: 30));
      default:
        until = await pickDateTime(
          context,
          initial: now.add(const Duration(hours: 1)),
          first: now,
        );
    }
    if (until == null || !context.mounted) return;
    if (!until.isAfter(now)) {
      showStatus(context, 'Waktu tunda harus sesudah sekarang.');
      return;
    }
    await services.repository.snooze(o.id, until);
    if (!context.mounted) return;
    showStatus(
      context,
      'Pengingat ditunda ke ${IdFormat.time(until)}'
      '${isSameDayNow(until, now) ? '' : ', ${IdFormat.fullDate(until)}'}. '
      '${ReminderFeedback.afterSnooze(services)}',
    );
  }

  static bool isSameDayNow(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Hapus dengan konfirmasi; kegiatan berulang menawarkan cakupan.
  /// Mengembalikan true bila sesuatu dihapus.
  static Future<bool> delete(BuildContext context, Occurrence o) async {
    final repo = AppScope.of(context).repository;
    EditScope scope = EditScope.thisOccurrence;
    if (o.isRecurring) {
      final picked = await chooseScope(
        context,
        title: 'Hapus kegiatan berulang?',
        actionLabel: 'Hapus',
        seriesNote:
            '"${o.title}" berulang. Riwayat yang sudah selesai tetap '
            'dipertahankan.',
      );
      if (picked == null) return false;
      scope = picked;
    } else {
      if (!context.mounted) return false;
      final ok = await confirmAction(
        context,
        title: 'Hapus kegiatan?',
        message:
            '"${o.title}" pada ${IdFormat.fullDate(o.start)} akan dihapus.',
        confirmLabel: 'Hapus',
        destructive: true,
      );
      if (!ok) return false;
    }
    final count = await repo.deleteEvent(o.id, scope);
    if (context.mounted) {
      showStatus(
        context,
        count == 1 ? 'Kegiatan dihapus.' : '$count kemunculan dihapus.',
      );
    }
    return true;
  }

  static Future<DateTime?> pickDateTime(
    BuildContext context, {
    required DateTime initial,
    required DateTime first,
  }) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(first.year, first.month, first.day),
      lastDate: DateTime(first.year + 2),
      helpText: 'Pilih tanggal',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (date == null || !context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'Pilih jam',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }
}
