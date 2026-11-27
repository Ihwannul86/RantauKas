import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/constants/transaction_categories.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/cycle_helper.dart';

class NotificationService {
  static const String _txChannelId = 'rantaukas_transactions_channel';
  static const String _txChannelName = 'Catatan Transaksi';
  static const String _txChannelDesc =
      'Notifikasi konfirmasi saat pemasukan atau pengeluaran berhasil dicatat.';

  static const String _reminderChannelId = 'rantaukas_monthly_reminder_channel';
  static const String _reminderChannelName = 'Pengingat Rekap Bulanan';
  static const String _reminderChannelDesc =
      'Pengingat otomatis setiap siklus 1 bulan jatuh tempo untuk rekap laporan ke orang tua.';

  static const int monthlyReminderNotificationId = 1001;

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    await _configureLocalTimezone();

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
    );

    await _plugin.initialize(settings: initSettings);
    _initialized = true;

    await requestPermissionsIfNeeded();
  }

  Future<void> _configureLocalTimezone() async {
    try {
      final timezoneInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));
    } catch (_) {
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
      } catch (_) {
        // Gunakan lokasi default timezone apabila gagal mendeteksi zona waktu perangkat.
      }
    }
  }

  Future<bool> requestPermissionsIfNeeded() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin == null) return false;

    final granted = await androidPlugin.requestNotificationsPermission();
    return granted ?? true;
  }

  /// Menampilkan notifikasi konfirmasi instan setiap kali transaksi baru berhasil disimpan.
  Future<void> showTransactionSavedNotification({
    required TransactionType type,
    required String category,
    required int amount,
  }) async {
    await initialize();

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _txChannelId,
        _txChannelName,
        channelDescription: _txChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );

    final notificationId =
        DateTime.now().millisecondsSinceEpoch.remainder(100000) + 2000;

    await _plugin.show(
      id: notificationId,
      title: 'Transaksi Berhasil Dicatat',
      body:
          '${type.label} ${CurrencyFormatter.format(amount)} berhasil dicatat ($category).',
      notificationDetails: details,
    );
  }

  /// Menampilkan notifikasi konfirmasi saat file laporan selesai dibuat.
  Future<void> showExportCompletedNotification({
    required String formatLabel,
    required String fileName,
  }) async {
    await initialize();

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _txChannelId,
        _txChannelName,
        channelDescription: _txChannelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
        icon: '@mipmap/ic_launcher',
      ),
    );

    final notificationId =
        DateTime.now().millisecondsSinceEpoch.remainder(100000) + 3000;

    await _plugin.show(
      id: notificationId,
      title: 'Laporan $formatLabel Siap Dibagikan',
      body: 'File $fileName berhasil dibuat dan siap dikirim ke orang tua.',
      notificationDetails: details,
    );
  }

  /// Menampilkan notifikasi uji coba dari halaman Pengaturan.
  Future<void> showTestNotification() async {
    await initialize();
    await requestPermissionsIfNeeded();

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _reminderChannelId,
        _reminderChannelName,
        channelDescription: _reminderChannelDesc,
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );

    final notificationId =
        DateTime.now().millisecondsSinceEpoch.remainder(100000) + 4000;

    await _plugin.show(
      id: notificationId,
      title: 'Tes Notifikasi RantauKas Berhasil!',
      body:
          'Notifikasi pengingat rekap bulanan dan konfirmasi transaksi aktif di perangkat ini.',
      notificationDetails: details,
    );
  }

  /// Menjadwalkan notifikasi berulang setiap tanggal `billingCycleDay` (1-28)
  /// pada jam `reminderHour:00` waktu lokal perangkat.
  Future<void> scheduleMonthlyRecapReminder({
    required int billingCycleDay,
    required int reminderHour,
  }) async {
    await initialize();

    final safeDay = CycleHelper.sanitizeCycleDay(billingCycleDay);
    final safeHour = reminderHour.clamp(0, 23);

    await _plugin.cancel(id: monthlyReminderNotificationId);

    final scheduledDate = nextMonthlyTriggerTime(
      billingCycleDay: safeDay,
      reminderHour: safeHour,
    );

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    bool canExact = false;
    try {
      canExact = await androidPlugin?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      canExact = false;
    }

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _reminderChannelId,
        _reminderChannelName,
        channelDescription: _reminderChannelDesc,
        importance: Importance.max,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );

    await _plugin.zonedSchedule(
      id: monthlyReminderNotificationId,
      title: 'Waktunya Rekap Bulanan RantauKas!',
      body: 'Waktunya rekap & kirim laporan keuangan bulanan ke orang tua!',
      scheduledDate: scheduledDate,
      notificationDetails: details,
      androidScheduleMode: canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
    );
  }

  /// Menghitung jadwal kemunculan berikutnya pada tanggal `billingCycleDay` dan jam `reminderHour:00`.
  static tz.TZDateTime nextMonthlyTriggerTime({
    required int billingCycleDay,
    required int reminderHour,
    tz.TZDateTime? nowOverride,
  }) {
    final safeDay = CycleHelper.sanitizeCycleDay(billingCycleDay);
    final safeHour = reminderHour.clamp(0, 23);
    final now = nowOverride ?? tz.TZDateTime.now(tz.local);

    var candidate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      safeDay,
      safeHour,
    );

    if (!candidate.isAfter(now)) {
      final nextYear = now.month == 12 ? now.year + 1 : now.year;
      final nextMonth = now.month == 12 ? 1 : now.month + 1;
      candidate = tz.TZDateTime(
        tz.local,
        nextYear,
        nextMonth,
        safeDay,
        safeHour,
      );
    }

    return candidate;
  }
}
