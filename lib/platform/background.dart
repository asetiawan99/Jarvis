import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../app/bootstrap.dart';
import '../data/settings_store.dart';
import '../domain/clock.dart';

/// Tugas latar belakang yang menyelaraskan ulang jadwal pengingat tanpa
/// perlu membuka aplikasi (PRD §10): mengisi jendela alarm berikutnya,
/// memperpanjang horizon kegiatan berulang, dan menyesuaikan perubahan zona.
abstract final class BackgroundReconcile {
  static const String uniqueName = 'penyelarasan-pengingat';
  static const String taskName = 'penyelarasan';
  static const Duration frequency = Duration(hours: 3);

  static Future<void> register() async {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      uniqueName,
      taskName,
      frequency: frequency,
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  /// Satu kali penyelarasan: dipakai tugas latar dan test manual.
  static Future<void> runOnce() async {
    const clock = SystemClock();
    // Koneksi terpisah: menutupnya tidak boleh menutup database aplikasi
    // yang mungkin sedang terbuka di proses yang sama (bug "Gagal memuat
    // data" ditemukan 29 Nov 2026).
    final core = await CoreServices.open(clock, background: true);
    try {
      await core.gateway.initialize();
      final prefs = await SharedPreferences.getInstance();
      final settings = SettingsStore(prefs);
      final service = core.reminderService(
        clock,
        hideOnLockScreen: () => settings.hideOnLockScreen,
        listen: false,
      );
      await service.reconcile();
      service.dispose();
    } finally {
      await core.db.close();
    }
  }
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      await BackgroundReconcile.runOnce();
      return true;
    } catch (_) {
      // Coba lagi pada jadwal berikutnya; isi kegiatan tidak dicatat di log.
      return false;
    }
  });
}
