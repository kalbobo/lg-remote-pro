import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/tv_models.dart';

class StorageService {
  static const String _kProfilesKey = 'tv_profiles_v1';
  static const String _kActiveTvIdKey = 'active_tv_id_v1';
  static const String _kRemoteModeKey = 'remote_mode_v1';
  static const String _kAirMouseSensitivityKey = 'air_mouse_sensitivity_v1';
  static const String _kDarkThemeKey = 'ui3_dark_theme_v1';

  Future<List<TvProfile>> loadProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kProfilesKey);
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return [];
      return list
          .whereType<Map>()
          .map((m) => TvProfile.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveProfiles(List<TvProfile> profiles) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(profiles.map((p) => p.toJson()).toList());
    await prefs.setString(_kProfilesKey, encoded);
  }

  Future<String?> loadActiveTvId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kActiveTvIdKey);
  }

  Future<void> saveActiveTvId(String? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null || id.isEmpty) {
      await prefs.remove(_kActiveTvIdKey);
    } else {
      await prefs.setString(_kActiveTvIdKey, id);
    }
  }

  Future<RemoteMode> loadRemoteMode() async {
    final prefs = await SharedPreferences.getInstance();
    return RemoteMode.fromName(prefs.getString(_kRemoteModeKey));
  }

  Future<void> saveRemoteMode(RemoteMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kRemoteModeKey, mode.name);
  }

  Future<double> loadAirMouseSensitivity() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getDouble(_kAirMouseSensitivityKey) ?? 1.0).clamp(0.5, 3.0);
  }

  Future<void> saveAirMouseSensitivity(double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kAirMouseSensitivityKey, value.clamp(0.5, 3.0));
  }

  Future<bool> loadDarkTheme() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kDarkThemeKey) ?? false;
  }

  Future<void> saveDarkTheme(bool isDark) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDarkThemeKey, isDark);
  }
}
