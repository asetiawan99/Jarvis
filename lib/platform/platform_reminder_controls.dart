import '../app/reminder_controls.dart';
import 'device_settings.dart';
import 'local_notifications_gateway.dart';

class PlatformReminderControls implements ReminderControls {
  PlatformReminderControls(
    this._gateway, [
    this._device = const DeviceSettings(),
  ]);

  final LocalNotificationsGateway _gateway;
  final DeviceSettings _device;

  @override
  Future<bool> requestNotifications() async {
    final granted = await _gateway.requestNotificationsPermission();
    if (granted) return true;
    // Sudah ditolak permanen: arahkan ke pengaturan notifikasi aplikasi.
    if (!await _gateway.notificationsEnabled()) {
      await _device.openNotificationSettings();
    }
    return _gateway.notificationsEnabled();
  }

  @override
  Future<void> requestExactAlarms() => _gateway.requestExactAlarmsPermission();

  @override
  Future<bool> batteryUnrestricted() =>
      _device.isIgnoringBatteryOptimizations();

  @override
  Future<void> requestBatteryUnrestricted() =>
      _device.requestIgnoreBatteryOptimizations();

  @override
  Future<void> openNotificationSettings() => _device.openNotificationSettings();

  @override
  Future<bool> fullScreenAllowed() => _device.canUseFullScreenIntent();

  @override
  Future<void> requestFullScreen() => _device.openFullScreenIntentSettings();

  @override
  Future<void> testAlarm() => _device.testAlarm();
}
