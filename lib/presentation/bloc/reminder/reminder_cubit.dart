import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/reminder_setting.dart';
import '../../../domain/repositories/reminder_repository.dart';
import '../../services/notification_service.dart';

/// Mengelola state pengaturan pengingat harian dan menjadwalkan/membatalkan
/// notifikasi lokal melalui [NotificationService].
class ReminderCubit extends Cubit<ReminderSetting> {
  final ReminderRepository reminderRepository;
  final NotificationService notificationService;

  ReminderCubit({
    required this.reminderRepository,
    required this.notificationService,
    ReminderSetting initialSetting = const ReminderSetting(),
  }) : super(initialSetting);

  Future<void> loadReminder() async {
    try {
      final setting = await reminderRepository.getReminderSetting();
      emit(setting);
      if (setting.enabled) {
        await notificationService.scheduleDailyReminder(
          hour: setting.hour,
          minute: setting.minute,
        );
      }
    } catch (_) {
      // Abaikan error penyimpanan lokal agar app tetap berjalan
    }
  }

  Future<bool> toggleReminder(bool enabled) async {
    if (enabled) {
      final granted = await notificationService.requestPermission();
      if (!granted) {
        final disabled = state.copyWith(enabled: false);
        emit(disabled);
        await reminderRepository.saveReminderSetting(disabled);
        return false;
      }
      final updated = state.copyWith(enabled: true);
      emit(updated);
      await reminderRepository.saveReminderSetting(updated);
      await notificationService.scheduleDailyReminder(
        hour: updated.hour,
        minute: updated.minute,
      );
      return true;
    } else {
      final updated = state.copyWith(enabled: false);
      emit(updated);
      await reminderRepository.saveReminderSetting(updated);
      await notificationService.cancelDailyReminder();
      return true;
    }
  }

  Future<void> updateTime({required int hour, required int minute}) async {
    final updated = state.copyWith(hour: hour, minute: minute);
    emit(updated);
    await reminderRepository.saveReminderSetting(updated);
    if (updated.enabled) {
      await notificationService.scheduleDailyReminder(
        hour: updated.hour,
        minute: updated.minute,
      );
    }
  }
}
