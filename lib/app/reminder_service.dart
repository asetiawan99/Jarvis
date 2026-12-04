import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/agenda_repository.dart';
import '../domain/clock.dart';
import '../domain/reminder_planner.dart';
import '../domain/reminder_ports.dart';
import '../domain/widget_snapshot.dart';

export '../domain/reminder_ports.dart';

/// Keadaan kesiapan pengingat untuk layar UI-12 dan penanda "terhambat".
@immutable
class ReminderStatus {
  const ReminderStatus({
    this.checked = false,
    this.notificationsEnabled = false,
    this.exactAllowed = false,
    this.scheduledCount = 0,
    this.lastReconciled,
    this.zoneId,
    this.zoneChangedFrom,
    this.error,
  });

  /// False sampai pemeriksaan pertama selesai (jangan tampilkan status palsu).
  final bool checked;
  final bool notificationsEnabled;
  final bool exactAllowed;
  final int scheduledCount;
  final DateTime? lastReconciled;
  final String? zoneId;

  /// Zona sebelumnya bila zona HP berubah dan belum dikonfirmasi pengguna.
  final String? zoneChangedFrom;
  final String? error;

  /// Pengingat tidak bisa tampil sama sekali.
  bool get blocked => checked && !notificationsEnabled;
}

/// Menyelaraskan jadwal notifikasi Android dengan database (PRD §10, §15).
///
/// Aman diulang: dipanggil setelah setiap perubahan data, saat aplikasi
/// dibuka/kembali aktif, dan oleh tugas latar belakang. Operasi OS dan
/// database tidak atomik bersama, jadi tabel `triggers` hanya ditulis untuk
/// operasi yang berhasil; sisanya akan dicoba lagi pada penyelarasan berikut.
class ReminderService extends ChangeNotifier {
  ReminderService({
    required this.clock,
    required this.source,
    required this.store,
    required this.gateway,
    required this.hideOnLockScreen,
    this.repository,
    this.debounce = const Duration(milliseconds: 400),
    this.widget,
  }) {
    repository?.addListener(_onDataChanged);
  }

  static const String keyZone = 'zone_id';
  static const String keyZoneNoticeFrom = 'zone_notice_from';
  static const String keyLastReconcile = 'last_reconcile';

  /// Pengingat terlewat yang masih tampil sebanyak ini atau lebih diringkas
  /// menjadi satu notifikasi (PRD §10: jangan membanjiri).
  static const int missedSummaryThreshold = 3;

  /// Notifikasi yang tampil lebih lama dari ini dianggap terlewat.
  static const Duration missedAfter = Duration(minutes: 30);

  final Clock clock;
  final ReminderSource source;
  final ReminderStore store;
  final NotificationGateway gateway;
  final Duration debounce;
  final bool Function() hideOnLockScreen;

  /// Bila diisi, setiap perubahan data memicu penyelarasan (debounce).
  final AgendaRepository? repository;

  /// Widget layar utama "Berikutnya"; diperbarui setiap penyelarasan.
  final AgendaWidgetSink? widget;

  ReminderStatus _status = const ReminderStatus();
  ReminderStatus get status => _status;

  Timer? _debounceTimer;
  Future<void>? _running;
  bool _again = false;

  void _onDataChanged() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () => unawaited(reconcile()));
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    repository?.removeListener(_onDataChanged);
    super.dispose();
  }

  /// Menjalankan penyelarasan; panggilan saat sedang berjalan digabung.
  Future<void> reconcile() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    final run = _loop();
    _running = run;
    return run.whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      try {
        await _reconcileOnce();
      } catch (e, st) {
        debugPrint('Penyelarasan pengingat gagal: ${e.runtimeType}');
        if (kDebugMode) debugPrintStack(stackTrace: st);
        _status = ReminderStatus(
          checked: _status.checked,
          notificationsEnabled: _status.notificationsEnabled,
          exactAllowed: _status.exactAllowed,
          scheduledCount: _status.scheduledCount,
          lastReconciled: _status.lastReconciled,
          zoneId: _status.zoneId,
          zoneChangedFrom: _status.zoneChangedFrom,
          error:
              'Jadwal pengingat belum bisa disusun. Coba buka ulang aplikasi.',
        );
        notifyListeners();
      }
    } while (_again);
  }

  Future<void> _reconcileOnce() async {
    await _applyAlarmSnoozes();
    final now = clock.now();
    final zone = await gateway.currentZoneId();
    final zoneFrom = await _trackZone(zone);
    await repository?.extendHorizon();

    final enabled = await gateway.notificationsEnabled();
    final exact = await gateway.canScheduleExact();
    final hide = hideOnLockScreen();

    final occurrences = await source.activeBetween(
      now.subtract(const Duration(days: 2)),
      now.add(ReminderPlanner.horizon + const Duration(days: 2)),
    );
    final w = widget;
    if (w != null) {
      try {
        await w.publish(occurrences, now);
      } on Object {
        // Widget tidak boleh menggagalkan jadwal pengingat.
      }
    }
    final desired = ReminderPlanner.desired(
      occurrences,
      now: now,
      epochOf: gateway.epochOf,
    );
    final existing = await store.loadScheduled();

    // Status occurrence lama yang tidak lagi diinginkan.
    final desiredIds = {for (final d in desired) d.occurrenceId};
    final stillActive = <String>{};
    for (final e in existing) {
      if (desiredIds.contains(e.occurrenceId)) continue;
      final o = await source.occurrenceAnyStatus(e.occurrenceId);
      if (o != null && o.isActive) stillActive.add(e.occurrenceId);
    }

    final diff = ReminderPlanner.diff(
      desired: desired,
      existing: existing,
      nowMs: now.millisecondsSinceEpoch,
      hashOf: (d) =>
          '${d.fireAtMs}|${d.title}|${d.body}|${exact ? 1 : 0}|${hide ? 1 : 0}'
          '${d.alarm ? '|alarm' : ''}',
      isStillActive: stillActive.contains,
    );

    final removed = <String>[];
    final upserts = <ScheduledReminder>[];
    for (final e in diff.cancel) {
      await gateway.cancel(e.notificationId);
      removed.add(e.occurrenceId);
    }
    for (final e in diff.forget) {
      removed.add(e.occurrenceId);
    }
    for (final p in diff.schedule) {
      final r = p.reminder;
      // Ganti isi: batalkan dulu agar notifikasi lama yang tampil hilang.
      if (p.replaces) await gateway.cancel(p.notificationId);
      final ok = await gateway.schedule(
        id: p.notificationId,
        title: r.title,
        body: r.body,
        payload: r.occurrenceId,
        fireAtLocal: r.fireAtLocal,
        exact: exact,
        hideOnLockScreen: hide,
        alarm: r.alarm,
      );
      if (!ok) {
        // Belum terpasang (mis. alarm dari tugas latar): jangan dicatat
        // agar dipasang pada penyelarasan berikutnya.
        if (p.replaces) removed.add(r.occurrenceId);
        continue;
      }
      upserts.add(
        ScheduledReminder(
          occurrenceId: r.occurrenceId,
          notificationId: p.notificationId,
          fireAtMs: r.fireAtMs,
          contentHash: p.contentHash,
          exact: exact,
        ),
      );
    }
    if (!diff.isEmpty) {
      await store.applyScheduled(
        removedOccurrenceIds: removed,
        upserts: upserts,
      );
    }

    await _summarizeMissed(diff.fired, now, hide);
    await store.writeState(keyLastReconcile, localKey(now));

    _status = ReminderStatus(
      checked: true,
      notificationsEnabled: enabled,
      exactAllowed: exact,
      scheduledCount: desired.length,
      lastReconciled: now,
      zoneId: zone,
      zoneChangedFrom: zoneFrom,
    );
    notifyListeners();
  }

  /// Mencatat zona perangkat. Jika berubah, jam kegiatan tetap dan pemicu
  /// dihitung ulang pada zona baru; pengguna diberi tahu (PRD §8).
  Future<String?> _trackZone(String zone) async {
    final previous = await store.readState(keyZone);
    if (previous == null) {
      await store.writeState(keyZone, zone);
      return null;
    }
    if (previous != zone) {
      await store.writeState(keyZone, zone);
      await store.writeState(keyZoneNoticeFrom, previous);
      return previous;
    }
    return store.readState(keyZoneNoticeFrom);
  }

  /// Membatalkan semua alarm yang pernah didaftarkan (sebelum pemulihan
  /// cadangan mengganti data), lalu mengosongkan catatannya.
  Future<void> cancelAll() async {
    final existing = await store.loadScheduled();
    for (final e in existing) {
      await gateway.cancel(e.notificationId);
    }
    await store.applyScheduled(
      removedOccurrenceIds: [for (final e in existing) e.occurrenceId],
      upserts: const [],
    );
  }

  /// Menutup pemberitahuan perubahan zona.
  Future<void> dismissZoneNotice() async {
    await store.writeState(keyZoneNoticeFrom, null);
    _status = ReminderStatus(
      checked: _status.checked,
      notificationsEnabled: _status.notificationsEnabled,
      exactAllowed: _status.exactAllowed,
      scheduledCount: _status.scheduledCount,
      lastReconciled: _status.lastReconciled,
      zoneId: _status.zoneId,
    );
    notifyListeners();
  }

  /// Notifikasi uji dari layar Kesiapan pengingat: memakai kanal yang sama
  /// dengan pengingat sungguhan agar bunyinya bisa diperiksa.
  Future<void> sendTestNotification() => gateway.show(
    id: ReminderPlanner.testNotificationId,
    title: 'Uji suara pengingat',
    body: 'Bila HP berbunyi, pengingat RITME siap.',
    hideOnLockScreen: false,
  );

  /// Menerapkan "Tunda" yang dipilih di layar alarm ke agenda. Alarm
  /// tundaannya sudah dipasang Android; di sini hanya waktunya dicatat
  /// agar tampilan dan penyelarasan berikutnya sesuai. Hanya di aplikasi
  /// (tugas latar tidak punya repository untuk menulis).
  Future<void> _applyAlarmSnoozes() async {
    final repo = repository;
    if (repo == null) return;
    final List<AlarmSnooze> snoozes;
    try {
      snoozes = await gateway.takeAlarmSnoozes();
    } on Object {
      return;
    }
    for (final s in snoozes) {
      try {
        final o = await repo.occurrence(s.occurrenceId);
        if (o != null && o.isActive) await repo.snooze(o.id, s.until);
      } on Object {
        // Kegiatan sudah dihapus/selesai: abaikan.
      }
    }
  }

  /// Setelah HP mati/terlewat lama, beberapa pengingat lama bisa tampil
  /// sekaligus. Jika banyak, ganti dengan satu ringkasan.
  Future<void> _summarizeMissed(
    List<ScheduledReminder> fired,
    DateTime now,
    bool hide,
  ) async {
    if (fired.length < missedSummaryThreshold) return;
    final limit = now.subtract(missedAfter).millisecondsSinceEpoch;
    final active = await gateway.activeIds();
    final stale = [
      for (final e in fired)
        if (e.fireAtMs < limit && active.contains(e.notificationId)) e,
    ];
    if (stale.length < missedSummaryThreshold) return;
    for (final e in stale) {
      await gateway.cancel(e.notificationId);
    }
    await gateway.show(
      id: ReminderPlanner.missedSummaryId,
      title: '${stale.length} pengingat terlewat',
      body: 'Buka RITME untuk melihat bagian Terlewat.',
      hideOnLockScreen: hide,
    );
  }
}
