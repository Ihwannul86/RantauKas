import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/transaction_categories.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/cycle_helper.dart';
import '../../../models/cycle_summary_model.dart';
import '../../../models/transaction_model.dart';
import '../../dashboard/providers/dashboard_providers.dart';
import '../../settings/presentation/widgets/user_avatar_button.dart';
import '../../transactions/presentation/transaction_form_page.dart';
import '../../transactions/presentation/widgets/transaction_card.dart';
import '../../transactions/providers/transaction_providers.dart';

enum _HistoryTypeFilter { all, income, expense }

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final _searchController = TextEditingController();
  _HistoryTypeFilter _typeFilter = _HistoryTypeFilter.all;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openEditTransaction(TransactionModel tx) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TransactionFormPage(existing: tx),
      ),
    );
  }

  String _offsetSubtitle(int offset) {
    if (offset == 0) return 'Siklus Aktif Saat Ini';
    if (offset < 0) {
      final monthsAgo = offset.abs();
      return '$monthsAgo Siklus Sebelumnya (Ketuk untuk ke Siklus Ini)';
    }
    return '$offset Siklus Berikutnya (Ketuk untuk ke Siklus Ini)';
  }

  bool _matchesSearch(TransactionModel tx, String rawQuery) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;

    final categoryMatch = tx.category.toLowerCase().contains(query);
    final noteMatch = (tx.note?.toLowerCase() ?? '').contains(query);
    final formattedAmount = CurrencyFormatter.format(tx.amount).toLowerCase();
    final plainAmount = tx.amount.toString();

    final queryDigitsOnly = query.replaceAll(RegExp(r'[^0-9]'), '');
    final numericMatch =
        formattedAmount.contains(query) ||
        (queryDigitsOnly.isNotEmpty && plainAmount.contains(queryDigitsOnly));

    return categoryMatch || noteMatch || numericMatch;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final offset = ref.watch(historyMonthOffsetProvider);
    final period = ref.watch(selectedHistoryCyclePeriodProvider);
    final summaryAsync = ref.watch(selectedHistorySummaryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat & Rekap Siklus'),
        actions: [
          if (offset != 0)
            TextButton(
              onPressed: () {
                ref.read(historyMonthOffsetProvider.notifier).resetToActive();
              },
              child: const Text('Siklus Ini'),
            ),
          IconButton(
            tooltip: 'Export Laporan Periode Ini',
            onPressed: () {
              ref.read(selectedNavIndexProvider.notifier).selectTab(2);
            },
            icon: const Icon(Icons.ios_share_rounded),
          ),
          const ReadOnlyProfileAppBarAvatar(),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: _CyclePeriodSelectorCard(
              period: period,
              subtitle: _offsetSubtitle(offset),
              onPrevious: () {
                ref.read(historyMonthOffsetProvider.notifier).previousCycle();
              },
              onNext: () {
                ref.read(historyMonthOffsetProvider.notifier).nextCycle();
              },
              onTapCenter: offset == 0
                  ? null
                  : () {
                      ref
                          .read(historyMonthOffsetProvider.notifier)
                          .resetToActive();
                    },
            ),
          ),
          Expanded(
            child: summaryAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.cloud_off_rounded,
                        size: 48,
                        color: colorScheme.error,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        error.toString(),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(140, 44),
                        ),
                        onPressed: () {
                          ref.read(transactionsProvider.notifier).refresh();
                        },
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Muat Ulang'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (summary) {
                final filtered = summary.transactions.where((tx) {
                  final matchesType = switch (_typeFilter) {
                    _HistoryTypeFilter.all => true,
                    _HistoryTypeFilter.income =>
                      tx.type == TransactionType.income,
                    _HistoryTypeFilter.expense =>
                      tx.type == TransactionType.expense,
                  };
                  return matchesType && _matchesSearch(tx, _searchQuery);
                }).toList();

                return RefreshIndicator(
                  onRefresh: () =>
                      ref.read(transactionsProvider.notifier).refresh(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    children: [
                      _PeriodRecapCompactCard(summary: summary),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onChanged: (value) {
                          setState(() => _searchQuery = value);
                        },
                        decoration: InputDecoration(
                          hintText:
                              'Cari transaksi (catatan, kategori, atau nominal)...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Bersihkan pencarian',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  icon: const Icon(Icons.close_rounded),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            FilterChip(
                              selected: _typeFilter == _HistoryTypeFilter.all,
                              label: Text(
                                'Semua (${summary.transactions.length})',
                              ),
                              onSelected: (_) {
                                setState(
                                  () => _typeFilter = _HistoryTypeFilter.all,
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                            FilterChip(
                              selected:
                                  _typeFilter == _HistoryTypeFilter.income,
                              label: const Text('Pemasukan'),
                              onSelected: (_) {
                                setState(
                                  () => _typeFilter = _HistoryTypeFilter.income,
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                            FilterChip(
                              selected:
                                  _typeFilter == _HistoryTypeFilter.expense,
                              label: const Text('Pengeluaran'),
                              onSelected: (_) {
                                setState(
                                  () =>
                                      _typeFilter = _HistoryTypeFilter.expense,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 42),
                          child: Column(
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Icon(
                                  _searchQuery.trim().isNotEmpty
                                      ? Icons.search_off_rounded
                                      : Icons.receipt_long_rounded,
                                  size: 32,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _searchQuery.trim().isNotEmpty
                                    ? 'Pencarian Tidak Ditemukan'
                                    : 'Tidak Ada Transaksi di Periode Ini',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _searchQuery.trim().isNotEmpty
                                    ? 'Tidak ada transaksi yang cocok dengan kata kunci "${_searchController.text.trim()}" pada periode ini.'
                                    : 'Belum ada catatan transaksi yang cocok pada siklus ${period.formattedRange}.',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        ...filtered.map(
                          (tx) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: TransactionCard(
                              transaction: tx,
                              onTap: () => _openEditTransaction(tx),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CyclePeriodSelectorCard extends StatelessWidget {
  final CyclePeriod period;
  final String subtitle;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback? onTapCenter;

  const _CyclePeriodSelectorCard({
    required this.period,
    required this.subtitle,
    required this.onPrevious,
    required this.onNext,
    this.onTapCenter,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Siklus Sebelumnya',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTapCenter,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    children: [
                      Text(
                        period.formattedRange,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: period.monthOffset == 0
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Siklus Berikutnya',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _PeriodRecapCompactCard extends StatelessWidget {
  final CycleSummaryModel summary;

  const _PeriodRecapCompactCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final balance = summary.remainingBalance;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pemasukan (${summary.remittanceCount}x kiriman)',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.format(summary.totalIncome),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.incomeColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Pengeluaran',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        CurrencyFormatter.format(summary.totalExpense),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppTheme.expenseColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Sisa Saldo Periode Ini',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  CurrencyFormatter.format(balance),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: balance < 0
                        ? AppTheme.expenseColor
                        : colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
