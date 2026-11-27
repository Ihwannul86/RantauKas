import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/cycle_helper.dart';
import '../../../models/user_settings_model.dart';

class UserSettingsNotifier extends AsyncNotifier<UserSettingsModel> {
  @override
  Future<UserSettingsModel> build() async {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return UserSettingsModel.defaults('');
    }
    final settings =
        await ref.read(settingsServiceProvider).fetchOrCreateSettings();
    await _syncMonthlyReminderSchedule(settings);
    return settings;
  }

  Future<void> refresh() async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final settings =
          await ref.read(settingsServiceProvider).fetchOrCreateSettings();
      await _syncMonthlyReminderSchedule(settings);
      return settings;
    });
  }

  Future<UserSettingsModel> saveSettings({
    required int billingCycleDay,
    required int reminderHour,
  }) async {
    final saved = await ref.read(settingsServiceProvider).upsertSettings(
          billingCycleDay: billingCycleDay,
          reminderHour: reminderHour,
        );
    state = AsyncData(saved);
    await _syncMonthlyReminderSchedule(saved);
    return saved;
  }

  Future<void> _syncMonthlyReminderSchedule(UserSettingsModel settings) async {
    try {
      await ref.read(notificationServiceProvider).scheduleMonthlyRecapReminder(
            billingCycleDay: settings.billingCycleDay,
            reminderHour: settings.reminderHour,
          );
    } catch (_) {
      // Jangan gagalkan pemuatan pengaturan jika izin jadwal notifikasi ditolak sistem.
    }
  }
}

final userSettingsProvider =
    AsyncNotifierProvider<UserSettingsNotifier, UserSettingsModel>(
  UserSettingsNotifier.new,
);

/// Menghasilkan tanggal mulai siklus aktif (default 1 jika sedang memuat).
final billingCycleDayProvider = Provider<int>((ref) {
  final settingsAsync = ref.watch(userSettingsProvider);
  return settingsAsync.maybeWhen(
    data: (s) => CycleHelper.sanitizeCycleDay(s.billingCycleDay),
    orElse: () => 1,
  );
});
