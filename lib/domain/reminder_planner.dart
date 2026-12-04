import 'models.dart';

/// Aturan penjadwalan pengingat (PRD §10), murni tanpa platform.
///
/// - Hanya kemunculan aktif dengan waktu pengingat di masa depan.
/// - Kegiatan seharian tidak berbunyi kecuali ditunda ke jam tertentu.
/// - Hanya jendela terdekat yang dipasang ([ReminderPlanner.horizon],
///   [ReminderPlanner.maxScheduled]); sisanya diisi ulang bergulir.
/// - Identitas notifikasi stabil per occurrence sehingga penyelarasan ulang
///   bersifat idempoten dan tidak menimbulkan notifikasi ganda.
abstract final class ReminderPlanner {
  /// Jendela alarm yang dipasang ke Android.
  static const Duration horizon = Duration(days: 30);

  /// Batas alarm terpasang. Android membatasi ±500 alarm per aplikasi.
  static const int maxScheduled = 200;

  /// ID notifikasi di bawah angka ini dicadangkan (ringkasan, dll.).
  static const int firstNotificationId = 1000;

  /// ID notifikasi ringkasan pengingat terlewat.
  static const int missedSummaryId = 1;

  /// ID notifikasi "Uji suara pengingat" dari layar Kesiapan pengingat.
  static const int testNotificationId = 2;

  /// Catatan pengingat yang sudah berbunyi disimpan selama ini agar
  /// notifikasinya bisa ditutup saat kegiatan ditandai selesai/dihapus.
  static const Duration keepFired = Duration(days: 2);

  /// Pengingat yang seharusnya terpasang sekarang, urut waktu.
  static List<DesiredReminder> desired(
    Iterable<Occurrence> occurrences, {
    required DateTime now,
    required int Function(DateTime localWall) epochOf,
    int maxCount = maxScheduled,
  }) {
    final nowMs = now.millisecondsSinceEpoch;
    final horizonMs = now.add(horizon).millisecondsSinceEpoch;
    final result = <DesiredReminder>[];
    for (final o in occurrences) {
      if (!o.isActive) continue;
      final snoozed = o.snoozedUntil;
      if (o.allDay && snoozed == null) continue;
      final at = o.reminderAt;
      if (at == null) continue;
      final fireAt = epochOf(at);
      if (fireAt <= nowMs || fireAt > horizonMs) continue;
      result.add(
        DesiredReminder(
          occurrenceId: o.id,
          fireAtMs: fireAt,
          fireAtLocal: at,
          title: o.title,
          body: describeReminderBody(o),
          alarm: o.details.alert == AlertType.alarm,
        ),
      );
    }
    result.sort((a, b) => a.fireAtMs.compareTo(b.fireAtMs));
    return result.length > maxCount ? result.sublist(0, maxCount) : result;
  }

  /// Membandingkan yang diinginkan dengan yang sudah terpasang.
  ///
  /// [isStillActive] dipakai untuk pengingat yang sudah berbunyi: jika
  /// kegiatannya masih aktif, notifikasi yang tampil dibiarkan (catatannya
  /// disimpan [keepFired]); jika sudah selesai/dihapus, notifikasinya
  /// dibersihkan.
  static ReminderDiff diff({
    required List<DesiredReminder> desired,
    required List<ScheduledReminder> existing,
    required int nowMs,
    required String Function(DesiredReminder d) hashOf,
    required bool Function(String occurrenceId) isStillActive,
  }) {
    final byOccurrence = {for (final e in existing) e.occurrenceId: e};
    final desiredIds = {for (final d in desired) d.occurrenceId};
    final used = {for (final e in existing) e.notificationId};

    final cancel = <ScheduledReminder>[];
    final forget = <ScheduledReminder>[];
    final fired = <ScheduledReminder>[];
    final schedule = <PlannedReminder>[];
    final keepLimit = nowMs - keepFired.inMilliseconds;

    for (final e in existing) {
      if (desiredIds.contains(e.occurrenceId)) continue;
      if (e.fireAtMs > nowMs || !isStillActive(e.occurrenceId)) {
        cancel.add(e);
        used.remove(e.notificationId);
      } else if (e.fireAtMs < keepLimit) {
        forget.add(e);
        used.remove(e.notificationId);
      } else {
        fired.add(e); // sudah berbunyi; biarkan notifikasinya tampil
      }
    }

    var nextId = firstNotificationId;
    int allocate() {
      while (used.contains(nextId)) {
        nextId++;
      }
      used.add(nextId);
      return nextId;
    }

    for (final d in desired) {
      final hash = hashOf(d);
      final current = byOccurrence[d.occurrenceId];
      if (current != null) {
        if (current.contentHash == hash) continue;
        schedule.add(
          PlannedReminder(d, current.notificationId, hash, replaces: true),
        );
      } else {
        schedule.add(PlannedReminder(d, allocate(), hash, replaces: false));
      }
    }
    return ReminderDiff(
      cancel: cancel,
      forget: forget,
      fired: fired,
      schedule: schedule,
    );
  }
}

/// Teks isi notifikasi, tanpa catatan pribadi.
String describeReminderBody(Occurrence o) {
  String hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';
  final time = o.allDay
      ? 'Tanpa jam'
      : o.end == null
      ? hm(o.start)
      : '${hm(o.start)}–${hm(o.end!)}';
  final snoozed = o.snoozedUntil;
  final prefix = snoozed != null ? 'Ditunda · ' : '';
  return '$prefix$time · ${o.category.label}';
}

class DesiredReminder {
  const DesiredReminder({
    required this.occurrenceId,
    required this.fireAtMs,
    required this.fireAtLocal,
    required this.title,
    required this.body,
    this.alarm = false,
  });

  final String occurrenceId;
  final int fireAtMs;
  final DateTime fireAtLocal;
  final String title;
  final String body;

  /// Dibunyikan sebagai alarm layar penuh, bukan notifikasi biasa.
  final bool alarm;
}

/// Baris tabel `triggers`: apa yang sudah didaftarkan ke Android.
class ScheduledReminder {
  const ScheduledReminder({
    required this.occurrenceId,
    required this.notificationId,
    required this.fireAtMs,
    required this.contentHash,
    this.exact = false,
  });

  final String occurrenceId;
  final int notificationId;
  final int fireAtMs;
  final String contentHash;
  final bool exact;
}

class PlannedReminder {
  const PlannedReminder(
    this.reminder,
    this.notificationId,
    this.contentHash, {
    required this.replaces,
  });

  final DesiredReminder reminder;
  final int notificationId;
  final String contentHash;

  /// Menggantikan alarm lama dengan ID yang sama (isi/waktu berubah).
  final bool replaces;
}

class ReminderDiff {
  const ReminderDiff({
    required this.cancel,
    required this.forget,
    required this.fired,
    required this.schedule,
  });

  /// Dibatalkan di Android (alarm tertunda dan notifikasi yang tampil).
  final List<ScheduledReminder> cancel;

  /// Sudah berbunyi lama dan kegiatan masih aktif: dihapus dari tabel saja.
  final List<ScheduledReminder> forget;

  /// Sudah berbunyi, kegiatan masih aktif: dibiarkan (catatan tetap ada).
  final List<ScheduledReminder> fired;

  final List<PlannedReminder> schedule;

  bool get isEmpty => cancel.isEmpty && forget.isEmpty && schedule.isEmpty;
}
