import '../entities/reminder_setting.dart';

/// Kontrak repository untuk penyimpanan preferensi pengingat harian.
abstract class ReminderRepository {
  Future<ReminderSetting> getReminderSetting();
  Future<void> saveReminderSetting(ReminderSetting setting);
}
