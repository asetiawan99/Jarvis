/// Tindakan izin/pengaturan sistem untuk pengingat (PRD §4, §10).
/// Implementasi nyata ada di `platform/`; test memakai versi palsu.
abstract interface class ReminderControls {
  /// Meminta izin notifikasi; true bila sekarang diizinkan.
  Future<bool> requestNotifications();

  /// Membuka pengaturan alarm presisi untuk aplikasi ini.
  Future<void> requestExactAlarms();

  Future<bool> batteryUnrestricted();

  Future<void> requestBatteryUnrestricted();

  Future<void> openNotificationSettings();

  /// Izin layar alarm penuh (Android 14+); true di versi lebih lama.
  Future<bool> fullScreenAllowed();

  Future<void> requestFullScreen();

  /// Membunyikan alarm uji beberapa detik lagi.
  Future<void> testAlarm();
}
