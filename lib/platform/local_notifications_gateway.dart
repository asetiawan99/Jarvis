import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../domain/reminder_ports.dart';

/// Notifikasi Android lewat flutter_local_notifications (PRD §10).
///
/// Waktu pemicu dihitung dari jam lokal kegiatan pada zona perangkat saat
/// ini, sehingga bila zona berubah, jam kegiatan tetap dan pemicunya
/// mengikuti zona baru (PRD §8).
class LocalNotificationsGateway implements NotificationGateway {
  LocalNotificationsGateway([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  static bool _tzLoaded = false;

  /// Kanal pengingat berbunyi seperti alarm (keputusan pengguna 29 Nov 2026,
  /// setelah uji Galaxy A26: notifikasi muncul tanpa suara saat volume
  /// notifikasi kecil atau mode getar). Pengaturan kanal Android tidak bisa
  /// diubah setelah dibuat, jadi kanal baru memakai ID baru.
  static const String channelId = 'pengingat_alarm';
  static const String channelName = 'Pengingat kegiatan';
  static const String channelDescription =
      'Pengingat jadwal pribadi, kuliah, dan pekerjaan. Berbunyi memakai '
      'volume alarm.';

  /// Kanal lama (bunyi notifikasi biasa), dihapus saat aplikasi dibuka.
  static const String legacyChannelId = 'pengingat_kegiatan';

  /// Nada alarm bawaan HP.
  static const AndroidNotificationSound alarmSound =
      UriAndroidNotificationSound('content://settings/system/alarm_alert');

  /// Konfigurasi kanal pengingat (dipakai juga oleh test).
  static const AndroidNotificationChannel channel = AndroidNotificationChannel(
    channelId,
    channelName,
    description: channelDescription,
    importance: Importance.max,
    sound: alarmSound,
    audioAttributesUsage: AudioAttributesUsage.alarm,
  );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Wajib dipanggil sekali per isolate sebelum dipakai.
  Future<NotificationAppLaunchDetails?> initialize({
    DidReceiveNotificationResponseCallback? onResponse,
  }) async {
    if (!_tzLoaded) {
      tzdata.initializeTimeZones();
      _tzLoaded = true;
    }
    await _refreshLocation();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(
          '@drawable/ic_ritme_notification',
        ),
      ),
      onDidReceiveNotificationResponse: onResponse,
    );
    await _android?.deleteNotificationChannel(channelId: legacyChannelId);
    await _android?.createNotificationChannel(channel);
    return _plugin.getNotificationAppLaunchDetails();
  }

  String _zoneId = 'UTC';

  Future<void> _refreshLocation() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      _zoneId = info.identifier;
      tz.setLocalLocation(tz.getLocation(_zoneId));
    } catch (_) {
      // Zona tidak dikenal database tz: pakai offset sistem lewat DateTime.
      _zoneId = DateTime.now().timeZoneName;
    }
  }

  @override
  Future<String> currentZoneId() async {
    await _refreshLocation();
    return _zoneId;
  }

  tz.TZDateTime _tzOf(DateTime localWall) {
    try {
      return tz.TZDateTime(
        tz.local,
        localWall.year,
        localWall.month,
        localWall.day,
        localWall.hour,
        localWall.minute,
      );
    } catch (_) {
      return tz.TZDateTime.from(localWall, tz.UTC);
    }
  }

  @override
  int epochOf(DateTime localWall) => _tzLoaded
      ? _tzOf(localWall).millisecondsSinceEpoch
      : localWall.millisecondsSinceEpoch;

  @override
  Future<bool> notificationsEnabled() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> canScheduleExact() async =>
      await _android?.canScheduleExactNotifications() ?? false;

  /// Meminta izin notifikasi (Android 13+). Dipanggil hanya setelah
  /// penjelasan manfaatnya ditampilkan (PRD §4).
  Future<bool> requestNotificationsPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  /// Membuka pengaturan "Alarm & pengingat" untuk aplikasi ini.
  Future<bool> requestExactAlarmsPermission() async =>
      await _android?.requestExactAlarmsPermission() ?? false;

  AndroidNotificationDetails _details({
    required bool hideOnLockScreen,
    bool withActions = true,
  }) => AndroidNotificationDetails(
    channelId,
    channelName,
    channelDescription: channelDescription,
    importance: Importance.max,
    priority: Priority.high,
    sound: alarmSound,
    audioAttributesUsage: AudioAttributesUsage.alarm,
    category: AndroidNotificationCategory.reminder,
    // Isi disembunyikan di layar kunci secara default (PRD §10).
    visibility: hideOnLockScreen
        ? NotificationVisibility.private
        : NotificationVisibility.public,
    actions: withActions
        ? const [
            // showsUserInterface: membuka aplikasi sehingga Android meminta
            // buka kunci lebih dulu (aksi sensitif saat terkunci).
            AndroidNotificationAction(
              NotificationActionIds.done,
              'Selesai',
              showsUserInterface: true,
            ),
            AndroidNotificationAction(
              NotificationActionIds.snooze10,
              'Tunda 10 menit',
              showsUserInterface: true,
            ),
          ]
        : null,
  );

  /// Kanal ke penjadwal alarm native (AlarmScheduler.kt). Hanya ada di
  /// aplikasi; tugas latar tidak punya kanal ini.
  static const MethodChannel _device = MethodChannel('com.antech.ritme/device');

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
    if (alarm) {
      try {
        await _device.invokeMethod<void>('scheduleAlarm', {
          'id': id,
          'at': epochOf(fireAtLocal),
          'title': title,
          'body': body,
          'payload': payload,
          'hide': hideOnLockScreen,
        });
        return true;
      } on MissingPluginException {
        return false;
      } on PlatformException {
        return false;
      }
    }
    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: _tzOf(fireAtLocal),
      payload: payload,
      notificationDetails: NotificationDetails(
        android: _details(hideOnLockScreen: hideOnLockScreen),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return true;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    required bool hideOnLockScreen,
  }) => _plugin.show(
    id: id,
    title: title,
    body: body,
    notificationDetails: NotificationDetails(
      android: _details(hideOnLockScreen: hideOnLockScreen, withActions: false),
    ),
  );

  @override
  Future<void> cancel(int id) async {
    await _plugin.cancel(id: id);
    try {
      await _device.invokeMethod<void>('cancelAlarm', {'id': id});
    } on MissingPluginException {
      // Tugas latar: alarm native dibatalkan saat aplikasi dibuka.
    } on PlatformException {
      // Tidak fatal.
    }
  }

  @override
  Future<List<AlarmSnooze>> takeAlarmSnoozes() async {
    final String? raw;
    try {
      raw = await _device.invokeMethod<String>('takeAlarmActions');
    } on MissingPluginException {
      return const [];
    }
    if (raw == null || raw.isEmpty) return const [];
    final list = jsonDecode(raw) as List;
    return [
      for (final a in list.cast<Map<String, Object?>>())
        if (a['type'] == 'snooze' && a['payload'] is String)
          AlarmSnooze(
            a['payload'] as String,
            DateTime.fromMillisecondsSinceEpoch((a['until'] as num).toInt()),
          ),
    ];
  }

  @override
  Future<Set<int>> activeIds() async {
    final list = await _plugin.getActiveNotifications();
    return {
      for (final n in list)
        if (n.id != null) n.id!,
    };
  }
}
