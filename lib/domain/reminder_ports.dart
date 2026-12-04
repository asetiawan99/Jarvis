import 'models.dart';
import 'reminder_planner.dart';

/// ID tombol aksi pada notifikasi pengingat.
abstract final class NotificationActionIds {
  static const String done = 'selesai';
  static const String snooze10 = 'tunda10';
}

/// Sumber kemunculan untuk penjadwalan (diimplementasikan repository SQLite).
abstract interface class ReminderSource {
  /// Kemunculan aktif yang mulai atau ditunda pada rentang `[from, to)`.
  Future<List<Occurrence>> activeBetween(DateTime from, DateTime to);

  /// Occurrence apa pun statusnya; null bila sudah tidak ada.
  Future<Occurrence?> occurrenceAnyStatus(String id);
}

/// Penyimpanan apa yang sudah didaftarkan ke Android + keadaan kecil.
abstract interface class ReminderStore {
  Future<List<ScheduledReminder>> loadScheduled();

  /// Menerapkan hasil penyelarasan ke tabel dalam satu transaksi.
  Future<void> applyScheduled({
    required Iterable<String> removedOccurrenceIds,
    required Iterable<ScheduledReminder> upserts,
  });

  Future<String?> readState(String key);

  Future<void> writeState(String key, String? value);
}

/// Jembatan ke notifikasi Android. Implementasi nyata memakai
/// flutter_local_notifications; test memakai versi palsu.
abstract interface class NotificationGateway {
  /// ID zona IANA perangkat saat ini, mis. `Asia/Makassar`.
  Future<String> currentZoneId();

  /// Instant (epoch ms) untuk jam lokal dinding pada zona perangkat.
  int epochOf(DateTime localWall);

  Future<bool> notificationsEnabled();

  Future<bool> canScheduleExact();

  /// Memasang pengingat. Mengembalikan false bila tidak bisa dipasang
  /// sekarang (mis. alarm dari tugas latar tanpa kanal Android); pengingat
  /// itu dipasang pada penyelarasan berikutnya saat aplikasi dibuka.
  Future<bool> schedule({
    required int id,
    required String title,
    required String body,
    required String payload,
    required DateTime fireAtLocal,
    required bool exact,
    required bool hideOnLockScreen,
    bool alarm = false,
  });

  Future<void> show({
    required int id,
    required String title,
    required String body,
    required bool hideOnLockScreen,
  });

  Future<void> cancel(int id);

  /// ID notifikasi yang sedang tampil di panel notifikasi.
  Future<Set<int>> activeIds();

  /// Tunda yang dipilih di layar alarm sejak penyelarasan terakhir
  /// (diambil sekali lalu dikosongkan).
  Future<List<AlarmSnooze>> takeAlarmSnoozes();
}

/// Tunda dari layar alarm: kemunculan [occurrenceId] diingatkan lagi
/// pada [until] (jam lokal).
class AlarmSnooze {
  const AlarmSnooze(this.occurrenceId, this.until);

  final String occurrenceId;
  final DateTime until;
}
