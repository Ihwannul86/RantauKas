import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/cycle_helper.dart';
import '../../../models/cycle_summary_model.dart';
import '../../settings/providers/settings_providers.dart';
import '../../transactions/providers/transaction_providers.dart';

/// Periode siklus 1 bulan yang sedang aktif saat ini (`monthOffset = 0`).
final activeCyclePeriodProvider = Provider<CyclePeriod>((ref) {
  final cycleDay = ref.watch(billingCycleDayProvider);
  return CycleHelper.getCyclePeriod(
    billingCycleDay: cycleDay,
    monthOffset: 0,
  );
});

/// Ringkasan lengkap untuk siklus 1 bulan aktif di halaman Beranda.
final activeCycleSummaryProvider = Provider<AsyncValue<CycleSummaryModel>>((ref) {
  final period = ref.watch(activeCyclePeriodProvider);
  final txAsync = ref.watch(transactionsProvider);

  return txAsync.whenData(
    (transactions) => CycleSummaryModel.fromTransactions(
      period: period,
      allTransactions: transactions,
    ),
  );
});

/// Mengatur offset siklus bulanan pada halaman Riwayat (`0` = siklus ini, `-1` = bulan lalu, dst.).
class HistoryMonthOffsetNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void previousCycle() => state = state - 1;

  void nextCycle() => state = state + 1;

  void resetToActive() => state = 0;
}

final historyMonthOffsetProvider =
    NotifierProvider<HistoryMonthOffsetNotifier, int>(
  HistoryMonthOffsetNotifier.new,
);

/// Periode siklus bulanan yang sedang dipilih di halaman Riwayat.
final selectedHistoryCyclePeriodProvider = Provider<CyclePeriod>((ref) {
  final cycleDay = ref.watch(billingCycleDayProvider);
  final offset = ref.watch(historyMonthOffsetProvider);
  return CycleHelper.getCyclePeriod(
    billingCycleDay: cycleDay,
    monthOffset: offset,
  );
});

/// Ringkasan dan daftar transaksi untuk periode yang dipilih di halaman Riwayat.
final selectedHistorySummaryProvider =
    Provider<AsyncValue<CycleSummaryModel>>((ref) {
  final period = ref.watch(selectedHistoryCyclePeriodProvider);
  final txAsync = ref.watch(transactionsProvider);

  return txAsync.whenData(
    (transactions) => CycleSummaryModel.fromTransactions(
      period: period,
      allTransactions: transactions,
    ),
  );
});
