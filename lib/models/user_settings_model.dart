import '../core/utils/cycle_helper.dart';

class UserSettingsModel {
  final String userId;
  final int billingCycleDay;
  final int reminderHour;
  final DateTime updatedAt;

  const UserSettingsModel({
    required this.userId,
    required this.billingCycleDay,
    required this.reminderHour,
    required this.updatedAt,
  });

  factory UserSettingsModel.defaults(String userId) {
    return UserSettingsModel(
      userId: userId,
      billingCycleDay: 1,
      reminderHour: 19,
      updatedAt: DateTime.now(),
    );
  }

  /// Format jam pengingat `00:00` - `23:00`
  String get formattedReminderHour =>
      '${reminderHour.clamp(0, 23).toString().padLeft(2, '0')}:00';

  factory UserSettingsModel.fromJson(Map<String, dynamic> json) {
    final rawDay = json['billing_cycle_day'];
    final parsedDay = switch (rawDay) {
      int v => v,
      num v => v.round(),
      String v => int.tryParse(v) ?? 1,
      _ => 1,
    };

    final rawHour = json['reminder_hour'];
    final parsedHour = switch (rawHour) {
      int v => v,
      num v => v.round(),
      String v => int.tryParse(v) ?? 19,
      _ => 19,
    };

    return UserSettingsModel(
      userId: json['user_id']?.toString() ?? '',
      billingCycleDay: CycleHelper.sanitizeCycleDay(parsedDay),
      reminderHour: parsedHour.clamp(0, 23),
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '')
              ?.toLocal() ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toUpsertMap() {
    return {
      'user_id': userId,
      'billing_cycle_day': CycleHelper.sanitizeCycleDay(billingCycleDay),
      'reminder_hour': reminderHour.clamp(0, 23),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
  }

  UserSettingsModel copyWith({
    String? userId,
    int? billingCycleDay,
    int? reminderHour,
    DateTime? updatedAt,
  }) {
    return UserSettingsModel(
      userId: userId ?? this.userId,
      billingCycleDay: billingCycleDay != null
          ? CycleHelper.sanitizeCycleDay(billingCycleDay)
          : this.billingCycleDay,
      reminderHour: reminderHour != null
          ? reminderHour.clamp(0, 23)
          : this.reminderHour,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
