import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/ai/local_ai_ports.dart';

/// Pilihan model aktif dan penanda verifikasi di SharedPreferences.
class PrefsAiStore implements AiPrefs {
  PrefsAiStore(this._prefs);

  final SharedPreferences _prefs;

  static const _kActive = 'ai_active_model';
  static String _kMarker(String id) => 'ai_verified_$id';

  @override
  String? get activeModelId => _prefs.getString(_kActive);

  @override
  Future<void> setActiveModelId(String? id) async {
    if (id == null) {
      await _prefs.remove(_kActive);
    } else {
      await _prefs.setString(_kActive, id);
    }
  }

  @override
  String? verifiedMarker(String modelId) => _prefs.getString(_kMarker(modelId));

  @override
  Future<void> setVerifiedMarker(String modelId, String? marker) async {
    if (marker == null) {
      await _prefs.remove(_kMarker(modelId));
    } else {
      await _prefs.setString(_kMarker(modelId), marker);
    }
  }
}
