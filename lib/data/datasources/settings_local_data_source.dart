import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsLocalDataSource {
  static const String _themeKey = 'app_theme_mode';
  static const String _themeUpdatedAtKey = 'app_theme_updated_at';
  static const String _themeSyncPendingKey = 'app_theme_sync_pending';

  final SharedPreferences sharedPreferences;

  SettingsLocalDataSource({required this.sharedPreferences});

  Future<ThemeMode> getThemeMode() async {
    final themeString = sharedPreferences.getString(_themeKey);
    switch (themeString) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  Future<void> setThemeMode(ThemeMode themeMode) async {
    await sharedPreferences.setString(_themeKey, themeMode.name);
    await sharedPreferences.setString(
      _themeUpdatedAtKey,
      DateTime.now().toIso8601String(),
    );
    await sharedPreferences.setBool(_themeSyncPendingKey, true);
  }

  DateTime? getUpdatedAt() {
    final raw = sharedPreferences.getString(_themeUpdatedAtKey);
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  bool get isPendingSync =>
      sharedPreferences.getBool(_themeSyncPendingKey) ?? false;

  Future<void> markSynced() async {
    await sharedPreferences.setBool(_themeSyncPendingKey, false);
  }

  Future<bool> upsertFromRemote({
    required ThemeMode mode,
    required DateTime remoteUpdatedAt,
  }) async {
    if (isPendingSync) return false;
    final localUpdatedAt = getUpdatedAt();
    if (localUpdatedAt != null && localUpdatedAt.isAfter(remoteUpdatedAt)) {
      return false;
    }
    await sharedPreferences.setString(_themeKey, mode.name);
    await sharedPreferences.setString(
      _themeUpdatedAtKey,
      remoteUpdatedAt.toIso8601String(),
    );
    await sharedPreferences.setBool(_themeSyncPendingKey, false);
    return true;
  }
}
