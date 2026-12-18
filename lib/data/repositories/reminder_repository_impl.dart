import '../../domain/entities/reminder_setting.dart';
import '../../domain/repositories/reminder_repository.dart';
import '../datasources/reminder_local_data_source.dart';

/// Implementasi [ReminderRepository] menggunakan [ReminderLocalDataSource].
class ReminderRepositoryImpl implements ReminderRepository {
  final ReminderLocalDataSource localDataSource;
  final Future<void> Function()? onLocalMutation;

  ReminderRepositoryImpl({
    required this.localDataSource,
    this.onLocalMutation,
  });

  @override
  Future<ReminderSetting> getReminderSetting() =>
      localDataSource.getReminderSetting();

  @override
  Future<void> saveReminderSetting(ReminderSetting setting) async {
    await localDataSource.saveReminderSetting(setting);
    if (onLocalMutation != null) {
      await onLocalMutation!();
    }
  }
}
