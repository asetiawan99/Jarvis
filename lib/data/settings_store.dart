import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sisi tepi tombol chat melayang.
enum DockSide { left, right }

/// Pengaturan kecil yang disimpan di perangkat (SharedPreferences):
/// nama tampilan, posisi tombol chat, petunjuk pertama kali, privasi layar
/// kunci, dan apakah penjelasan izin notifikasi sudah ditampilkan.
/// Data agenda ada di SQLite.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  static const _kName = 'display_name';
  static const _kSide = 'chat_button_side';
  static const _kFraction = 'chat_button_fraction';
  static const _kHintSeen = 'chat_button_hint_seen';
  static const _kHideLock = 'hide_on_lock_screen';
  static const _kNotifAsked = 'notification_rationale_shown';

  static const String defaultName = 'Andi';
  static const DockSide defaultSide = DockSide.right;

  /// 1.0 = paling bawah (tepat di atas dock), 0.0 = paling atas area aman.
  static const double defaultFraction = 1.0;

  String get displayName => _prefs.getString(_kName) ?? defaultName;

  Future<void> setDisplayName(String value) async {
    final trimmed = value.trim();
    await _prefs.setString(_kName, trimmed.isEmpty ? defaultName : trimmed);
    notifyListeners();
  }

  DockSide get chatSide =>
      _prefs.getString(_kSide) == 'left' ? DockSide.left : DockSide.right;

  /// Posisi vertikal proporsional agar tetap valid saat ukuran layar berubah.
  double get chatFraction =>
      (_prefs.getDouble(_kFraction) ?? defaultFraction).clamp(0.0, 1.0);

  Future<void> setChatPosition(DockSide side, double fraction) async {
    await _prefs.setString(_kSide, side.name);
    await _prefs.setDouble(_kFraction, fraction.clamp(0.0, 1.0));
    notifyListeners();
  }

  Future<void> resetChatPosition() async {
    await _prefs.remove(_kSide);
    await _prefs.remove(_kFraction);
    notifyListeners();
  }

  bool get chatHintSeen => _prefs.getBool(_kHintSeen) ?? false;

  Future<void> markChatHintSeen() async {
    await _prefs.setBool(_kHintSeen, true);
    notifyListeners();
  }

  bool get hideOnLockScreen => _prefs.getBool(_kHideLock) ?? true;

  Future<void> setHideOnLockScreen(bool value) async {
    await _prefs.setBool(_kHideLock, value);
    notifyListeners();
  }

  /// Penjelasan izin notifikasi otomatis hanya ditampilkan sekali;
  /// selanjutnya lewat layar Kesiapan pengingat (PRD §4).
  bool get notificationRationaleShown => _prefs.getBool(_kNotifAsked) ?? false;

  Future<void> markNotificationRationaleShown() async {
    await _prefs.setBool(_kNotifAsked, true);
  }
}
