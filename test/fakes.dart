import 'package:jarvis/app/reminder_controls.dart';
import 'package:jarvis/domain/agenda_repository.dart';
import 'package:jarvis/domain/models.dart';
import 'package:jarvis/domain/reminder_planner.dart';
import 'package:jarvis/domain/reminder_ports.dart';

/// Notifikasi Android palsu: mencatat alarm terpasang dan yang tampil.
class FakeGateway implements NotificationGateway {
  String zone = 'Asia/Makassar';
  bool enabled = true;
  bool exact = true;

  /// id → (judul, isi, waktu lokal, exact, sembunyikan)
  final Map<int, ScheduledCall> pending = {};

  /// Notifikasi yang sedang tampil di panel.
  final Map<int, String> shown = {};
  int scheduleCalls = 0;
  int cancelCalls = 0;

  @override
  Future<String> currentZoneId() async => zone;

  @override
  int epochOf(DateTime localWall) => localWall.millisecondsSinceEpoch;

  @override
  Future<bool> notificationsEnabled() async => enabled;

  @override
  Future<bool> canScheduleExact() async => exact;

  /// Simulasi tugas latar: alarm tidak bisa dipasang.
  bool alarmsAvailable = true;

  /// Tunda dari layar alarm yang menunggu diambil.
  final List<AlarmSnooze> alarmSnoozes = [];

  @override
  Future<bool> schedule({
    required int id,
    required String title,
    required String body,
    required String payload,
    required DateTime fireAtLocal,
    required bool exact,
    required bool hideOnLockScreen,
    bool alarm = false,
  }) async {
    if (alarm && !alarmsAvailable) return false;
    scheduleCalls++;
    pending[id] = ScheduledCall(
      title: title,
      body: body,
      payload: payload,
      at: fireAtLocal,
      exact: exact,
      hide: hideOnLockScreen,
      alarm: alarm,
    );
    return true;
  }

  @override
  Future<List<AlarmSnooze>> takeAlarmSnoozes() async {
    final list = [...alarmSnoozes];
    alarmSnoozes.clear();
    return list;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required bool hideOnLockScreen,
  }) async {
    shown[id] = title;
  }

  @override
  Future<void> cancel(int id) async {
    cancelCalls++;
    pending.remove(id);
    shown.remove(id);
  }

  @override
  Future<Set<int>> activeIds() async => shown.keys.toSet();

  /// Simulasi Android: alarm yang waktunya lewat berbunyi dan tampil.
  void fireDue(DateTime now) {
    final due = pending.entries.where((e) => !e.value.at.isAfter(now)).toList();
    for (final e in due) {
      pending.remove(e.key);
      shown[e.key] = e.value.title;
    }
  }

  ScheduledCall? forPayload(String occurrenceId) {
    for (final c in pending.values) {
      if (c.payload == occurrenceId) return c;
    }
    return null;
  }
}

class ScheduledCall {
  const ScheduledCall({
    required this.title,
    required this.body,
    required this.payload,
    required this.at,
    required this.exact,
    required this.hide,
    this.alarm = false,
  });

  final String title;
  final String body;
  final String payload;
  final DateTime at;
  final bool exact;
  final bool hide;
  final bool alarm;
}

class FakeControls implements ReminderControls {
  FakeControls(this.gateway);

  final FakeGateway gateway;
  bool battery = false;
  int notificationRequests = 0;
  int exactRequests = 0;
  int batteryRequests = 0;

  /// Hasil permintaan izin notifikasi berikutnya.
  bool grantNotifications = true;

  bool fullScreen = false;
  int testAlarms = 0;

  @override
  Future<bool> fullScreenAllowed() async => fullScreen;

  @override
  Future<void> requestFullScreen() async => fullScreen = true;

  @override
  Future<void> testAlarm() async => testAlarms++;

  @override
  Future<bool> requestNotifications() async {
    notificationRequests++;
    gateway.enabled = grantNotifications;
    return grantNotifications;
  }

  @override
  Future<void> requestExactAlarms() async {
    exactRequests++;
    gateway.exact = true;
  }

  @override
  Future<bool> batteryUnrestricted() async => battery;

  @override
  Future<void> requestBatteryUnrestricted() async {
    batteryRequests++;
    battery = true;
  }

  @override
  Future<void> openNotificationSettings() async {}
}

/// Penyimpanan pemicu di memori.
class MemoryReminderStore implements ReminderStore {
  final List<ScheduledReminder> rows = [];
  final Map<String, String> state = {};

  @override
  Future<List<ScheduledReminder>> loadScheduled() async => List.of(rows);

  @override
  Future<void> applyScheduled({
    required Iterable<String> removedOccurrenceIds,
    required Iterable<ScheduledReminder> upserts,
  }) async {
    final removed = removedOccurrenceIds.toSet()
      ..addAll(upserts.map((u) => u.occurrenceId));
    rows
      ..removeWhere((r) => removed.contains(r.occurrenceId))
      ..addAll(upserts);
  }

  @override
  Future<String?> readState(String key) async => state[key];

  @override
  Future<void> writeState(String key, String? value) async {
    if (value == null) {
      state.remove(key);
    } else {
      state[key] = value;
    }
  }
}

/// Sumber pengingat dari repository memori (widget test).
class RepositorySource implements ReminderSource {
  RepositorySource(this.repository);

  final AgendaRepository repository;

  @override
  Future<List<Occurrence>> activeBetween(DateTime from, DateTime to) async =>
      (await repository.occurrencesBetween(
        from,
        to,
      )).where((o) => o.isActive).toList();

  @override
  Future<Occurrence?> occurrenceAnyStatus(String id) =>
      repository.occurrence(id);
}
