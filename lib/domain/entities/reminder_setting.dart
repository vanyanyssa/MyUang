/// Pengaturan pengingat harian pencatatan transaksi.
class ReminderSetting {
  final bool enabled;
  final int hour; // 0-23
  final int minute; // 0-59

  const ReminderSetting({
    this.enabled = false,
    this.hour = 20,
    this.minute = 0,
  });

  String get formattedTime {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  ReminderSetting copyWith({
    bool? enabled,
    int? hour,
    int? minute,
  }) {
    return ReminderSetting(
      enabled: enabled ?? this.enabled,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReminderSetting &&
          runtimeType == other.runtimeType &&
          enabled == other.enabled &&
          hour == other.hour &&
          minute == other.minute;

  @override
  int get hashCode => enabled.hashCode ^ hour.hashCode ^ minute.hashCode;
}
