import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/reminder_setting.dart';

/// Sumber data lokal untuk preferensi pengingat harian via SharedPreferences.
class ReminderLocalDataSource {
  static const _enabledKey = 'reminder_enabled';
  static const _hourKey = 'reminder_hour';
  static const _minuteKey = 'reminder_minute';
  static const _updatedAtKey = 'reminder_updated_at';
  static const _syncPendingKey = 'reminder_sync_pending';

  final SharedPreferences sharedPreferences;

  ReminderLocalDataSource({required this.sharedPreferences});

  Future<ReminderSetting> getReminderSetting() async {
    final enabled = sharedPreferences.getBool(_enabledKey) ?? false;
    final hour = sharedPreferences.getInt(_hourKey) ?? 20;
    final minute = sharedPreferences.getInt(_minuteKey) ?? 0;
    return ReminderSetting(
      enabled: enabled,
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
    );
  }

  Future<void> saveReminderSetting(ReminderSetting setting) async {
    await sharedPreferences.setBool(_enabledKey, setting.enabled);
    await sharedPreferences.setInt(_hourKey, setting.hour);
    await sharedPreferences.setInt(_minuteKey, setting.minute);
    await sharedPreferences.setString(
      _updatedAtKey,
      DateTime.now().toIso8601String(),
    );
    await sharedPreferences.setBool(_syncPendingKey, true);
  }

  DateTime? getUpdatedAt() {
    final raw = sharedPreferences.getString(_updatedAtKey);
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  bool get isPendingSync =>
      sharedPreferences.getBool(_syncPendingKey) ?? false;

  Future<void> markSynced() async {
    await sharedPreferences.setBool(_syncPendingKey, false);
  }

  Future<bool> upsertFromRemote({
    required ReminderSetting setting,
    required DateTime remoteUpdatedAt,
  }) async {
    if (isPendingSync) return false;
    final localUpdatedAt = getUpdatedAt();
    if (localUpdatedAt != null && localUpdatedAt.isAfter(remoteUpdatedAt)) {
      return false;
    }
    await sharedPreferences.setBool(_enabledKey, setting.enabled);
    await sharedPreferences.setInt(_hourKey, setting.hour);
    await sharedPreferences.setInt(_minuteKey, setting.minute);
    await sharedPreferences.setString(
      _updatedAtKey,
      remoteUpdatedAt.toIso8601String(),
    );
    await sharedPreferences.setBool(_syncPendingKey, false);
    return true;
  }
}
