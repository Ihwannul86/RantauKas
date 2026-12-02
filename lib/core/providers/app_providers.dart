import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/auth_service.dart';
import '../../services/export_excel_service.dart';
import '../../services/export_pdf_service.dart';
import '../../services/notification_service.dart';
import '../../services/profile_service.dart';
import '../../services/receipt_storage_service.dart';
import '../../services/settings_service.dart';
import '../../services/share_report_service.dart';
import '../../services/transaction_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

final profileServiceProvider = Provider<ProfileService>((ref) {
  return ProfileService();
});

final receiptStorageServiceProvider = Provider<ReceiptStorageService>((ref) {
  return ReceiptStorageService();
});

final transactionServiceProvider = Provider<TransactionService>((ref) {
  return TransactionService(
    receiptStorageService: ref.watch(receiptStorageServiceProvider),
  );
});

final settingsServiceProvider = Provider<SettingsService>((ref) {
  return SettingsService();
});

final exportExcelServiceProvider = Provider<ExportExcelService>((ref) {
  return ExportExcelService(
    receiptStorageService: ref.watch(receiptStorageServiceProvider),
  );
});

final exportPdfServiceProvider = Provider<ExportPdfService>((ref) {
  return ExportPdfService();
});

final shareReportServiceProvider = Provider<ShareReportService>((ref) {
  return ShareReportService();
});

final authStateStreamProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authServiceProvider).authStateChanges;
});

final currentUserProvider = Provider<User?>((ref) {
  final authAsync = ref.watch(authStateStreamProvider);
  return authAsync.maybeWhen(
    data: (state) => state.session?.user,
    orElse: () => ref.watch(authServiceProvider).currentUser,
  );
});

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String _prefKey = 'rantaukas_theme_mode';

  @override
  ThemeMode build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final saved = prefs?.getString(_prefKey);
    return switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> toggle(Brightness currentBrightness) async {
    final next = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    await setThemeMode(next);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await prefs?.setString(_prefKey, raw);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

/// Mengatur indeks tab aktif pada Bottom Navigation Bar
/// (0: Beranda, 1: Riwayat, 2: Laporan, 3: Pengaturan).
class SelectedNavIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void selectTab(int index) {
    state = index.clamp(0, 3);
  }
}

final selectedNavIndexProvider =
    NotifierProvider<SelectedNavIndexNotifier, int>(
  SelectedNavIndexNotifier.new,
);
