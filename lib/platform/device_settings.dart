import 'package:flutter/services.dart';

/// Status dan pintasan pengaturan sistem untuk layar Kesiapan pengingat.
/// Kanal ini didefinisikan di `MainActivity.kt`.
class DeviceSettings {
  const DeviceSettings();

  static const MethodChannel _channel = MethodChannel(
    'com.antech.ritme/device',
  );

  Future<bool> _call(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// True bila aplikasi dikecualikan dari optimasi baterai.
  Future<bool> isIgnoringBatteryOptimizations() =>
      _call('isIgnoringBatteryOptimizations');

  Future<bool> requestIgnoreBatteryOptimizations() =>
      _call('requestIgnoreBatteryOptimizations');

  Future<bool> openNotificationSettings() => _call('openNotificationSettings');

  Future<bool> openAppSettings() => _call('openAppSettings');

  /// Android 14+: izin "notifikasi layar penuh" untuk layar alarm.
  Future<bool> canUseFullScreenIntent() => _call('canUseFullScreenIntent');

  Future<bool> openFullScreenIntentSettings() =>
      _call('openFullScreenIntentSettings');

  /// Membunyikan alarm uji [seconds] detik lagi.
  Future<void> testAlarm({int seconds = 5}) async {
    try {
      await _channel.invokeMethod<void>('testAlarm', {'seconds': seconds});
    } on PlatformException {
      // Tidak fatal.
    } on MissingPluginException {
      // Test/emulator tanpa kanal.
    }
  }
}
