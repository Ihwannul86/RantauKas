import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/cycle_helper.dart';
import '../models/user_settings_model.dart';

class SettingsService {
  static const String tableName = 'user_settings';

  final SupabaseClient _client;

  SettingsService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  String _requireUserId() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const SettingsFailure(
        'Sesi login berakhir. Silakan masuk kembali.',
      );
    }
    return user.id;
  }

  /// Mengambil pengaturan pengguna dari `user_settings`, atau menginisialisasi baris default jika belum ada.
  Future<UserSettingsModel> fetchOrCreateSettings() async {
    final userId = _requireUserId();

    try {
      final row = await _client
          .from(tableName)
          .select()
          .eq('user_id', userId)
          .maybeSingle();

      if (row != null) {
        return UserSettingsModel.fromJson(row);
      }

      final defaults = UserSettingsModel.defaults(userId);
      final inserted = await _client
          .from(tableName)
          .upsert(defaults.toUpsertMap(), onConflict: 'user_id')
          .select()
          .single();

      return UserSettingsModel.fromJson(inserted);
    } catch (e) {
      throw SettingsFailure(_mapError(e));
    }
  }

  /// Menyimpan (upsert) perubahan `billing_cycle_day` (1-28) dan `reminder_hour` (0-23).
  Future<UserSettingsModel> upsertSettings({
    required int billingCycleDay,
    required int reminderHour,
  }) async {
    final userId = _requireUserId();
    final payload = UserSettingsModel(
      userId: userId,
      billingCycleDay: CycleHelper.sanitizeCycleDay(billingCycleDay),
      reminderHour: reminderHour.clamp(0, 23),
      updatedAt: DateTime.now(),
    );

    try {
      final saved = await _client
          .from(tableName)
          .upsert(payload.toUpsertMap(), onConflict: 'user_id')
          .select()
          .single();

      return UserSettingsModel.fromJson(saved);
    } catch (e) {
      throw SettingsFailure(_mapError(e));
    }
  }

  static String _mapError(Object error) {
    if (error is SettingsFailure) return error.message;
    if (error is PostgrestException) {
      return 'Gagal menyimpan pengaturan ke server: ${error.message}';
    }
    final raw = error.toString().toLowerCase();
    if (raw.contains('socketexception') || raw.contains('failed host lookup')) {
      return 'Koneksi internet terputus. Periksa jaringan Anda lalu coba lagi.';
    }
    return 'Terjadi kesalahan saat memuat atau menyimpan pengaturan.';
  }
}

class SettingsFailure implements Exception {
  final String message;
  const SettingsFailure(this.message);

  @override
  String toString() => message;
}
