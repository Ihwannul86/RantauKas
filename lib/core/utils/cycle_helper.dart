import 'date_formatter.dart';

class CyclePeriod {
  final DateTime startDate;
  final DateTime endDate;
  final DateTime nextCycleStartDate;
  final int billingCycleDay;
  final int monthOffset;

  const CyclePeriod({
    required this.startDate,
    required this.endDate,
    required this.nextCycleStartDate,
    required this.billingCycleDay,
    required this.monthOffset,
  });

  /// Contoh: `27 Nov 2026 - 26 Des 2026`
  String get formattedRange =>
      '${DateFormatter.formatShort(startDate)} - ${DateFormatter.formatShort(endDate)}';

  int get totalDays => endDate.difference(startDate).inDays + 1;

  bool contains(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return !normalized.isBefore(startDate) && !normalized.isAfter(endDate);
  }

  /// Jumlah hari tersisa menuju tanggal rekap (`nextCycleStartDate`).
  int daysUntilRecap(DateTime referenceDate) {
    final today = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final diff = nextCycleStartDate.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  /// Hari ke-berapa dalam siklus berjalan (1..totalDays).
  int elapsedDays(DateTime referenceDate) {
    final today = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    if (today.isBefore(startDate)) return 0;
    if (today.isAfter(endDate)) return totalDays;
    return today.difference(startDate).inDays + 1;
  }

  /// Bernilai true apabila hari ini adalah tanggal jatuh tempo rekap
  /// (hari pergantian siklus `startDate` atau hari terakhir siklus `endDate`).
  bool isDueForRecap(DateTime referenceDate) {
    final today = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final isCycleStartDay = today.year == startDate.year &&
        today.month == startDate.month &&
        today.day == startDate.day;
    final isCycleEndDay = today.year == endDate.year &&
        today.month == endDate.month &&
        today.day == endDate.day;
    return isCycleStartDay || isCycleEndDay;
  }

  bool isCycleRolloverDay(DateTime referenceDate) {
    final today = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    return today.year == startDate.year &&
        today.month == startDate.month &&
        today.day == startDate.day;
  }
}

class CycleHelper {
  CycleHelper._();

  static int sanitizeCycleDay(int day) => day.clamp(1, 28);

  /// Menghitung periode siklus 1 bulan berdasarkan `billingCycleDay` (1-28)
  /// dan `monthOffset` (`0` = siklus aktif, `-1` = 1 siklus sebelumnya, dst.).
  static CyclePeriod getCyclePeriod({
    required int billingCycleDay,
    DateTime? referenceDate,
    int monthOffset = 0,
  }) {
    final safeDay = sanitizeCycleDay(billingCycleDay);
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    int activeYear = today.year;
    int activeMonth = today.month;

    if (today.day < safeDay) {
      if (activeMonth == 1) {
        activeYear -= 1;
        activeMonth = 12;
      } else {
        activeMonth -= 1;
      }
    }

    final targetMonthIndex = (activeYear * 12) + (activeMonth - 1) + monthOffset;
    final startYear = _floorDiv(targetMonthIndex, 12);
    final startMonth = _positiveMod(targetMonthIndex, 12) + 1;

    final nextMonthIndex = targetMonthIndex + 1;
    final nextYear = _floorDiv(nextMonthIndex, 12);
    final nextMonth = _positiveMod(nextMonthIndex, 12) + 1;

    final startDate = DateTime(startYear, startMonth, safeDay);
    final nextCycleStartDate = DateTime(nextYear, nextMonth, safeDay);
    final endDate = nextCycleStartDate.subtract(const Duration(days: 1));

    return CyclePeriod(
      startDate: startDate,
      endDate: endDate,
      nextCycleStartDate: nextCycleStartDate,
      billingCycleDay: safeDay,
      monthOffset: monthOffset,
    );
  }

  static int _floorDiv(int a, int b) => (a / b).floor();

  static int _positiveMod(int a, int b) {
    final mod = a % b;
    return mod < 0 ? mod + b : mod;
  }
}
