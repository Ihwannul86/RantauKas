import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/transaction_categories.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/cycle_helper.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../models/cycle_summary_model.dart';
import '../../../models/transaction_model.dart';
import '../../../models/user_profile_model.dart';
import '../../settings/presentation/widgets/user_avatar_button.dart';
import '../../settings/providers/profile_providers.dart';
import '../../settings/providers/settings_providers.dart';
import '../../transactions/presentation/transaction_form_page.dart';
import '../../transactions/presentation/widgets/transaction_card.dart';
import '../../transactions/providers/transaction_providers.dart';
import '../providers/dashboard_providers.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  int _touchedCategoryIndex = -1;

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(userProfileProvider.notifier).refresh(),
      ref.read(userSettingsProvider.notifier).refresh(),
      ref.read(transactionsProvider.notifier).refresh(),
    ]);
  }

  void _openEditTransaction(TransactionModel tx) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TransactionFormPage(existing: tx),
      ),
    );
  }

  void _goToAllHistory({int monthOffset = 0}) {
    if (monthOffset == 0) {
      ref.read(historyMonthOffsetProvider.notifier).resetToActive();
    } else {
      ref.read(historyMonthOffsetProvider.notifier).resetToActive();
      for (int i = 0; i < monthOffset.abs(); i++) {
        ref.read(historyMonthOffsetProvider.notifier).previousCycle();
      }
    }
    ref.read(selectedNavIndexProvider.notifier).selectTab(1);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final period = ref.watch(activeCyclePeriodProvider);
    final summaryAsync = ref.watch(activeCycleSummaryProvider);
    final user = ref.watch(currentUserProvider);
    final profile = ref.watch(userProfileProvider).asData?.value;
    final greetingName = profile?.username ??
        UserProfileModel.fallback(
          userId: user?.id ?? '',
          email: user?.email,
          metadataUsername: user?.userMetadata?['username']?.toString(),
        ).username;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Halo, $greetingName',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Siklus: ${period.formattedRange}',
              style: theme.textTheme.labelMedium?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Mode Terang' : 'Mode Gelap',
            onPressed: () {
              ref.read(themeModeProvider.notifier).toggle(theme.brightness);
            },
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
          ),
          const ReadOnlyProfileAppBarAvatar(),
          const SizedBox(width: 4),
        ],
      ),
      body: summaryAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (err, _) => Center(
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
                  err.toString(),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(140, 44),
                  ),
                  onPressed: _refreshAll,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Muat Ulang'),
                ),
              ],
            ),
          ),
        ),
        data: (summary) {
          return RefreshIndicator(
            onRefresh: _refreshAll,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                _CycleStatusBanner(
                  period: period,
                  onViewPreviousCycle: () => _goToAllHistory(monthOffset: -1),
                ),
                const SizedBox(height: 14),
                _BalanceSummaryCard(summary: summary),
                const SizedBox(height: 16),
                _ExpenseCategoryChartCard(
                  summary: summary,
                  touchedIndex: _touchedCategoryIndex,
                  onTouchIndexChanged: (index) {
                    setState(() => _touchedCategoryIndex = index);
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Transaksi Terbaru',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => _goToAllHistory(),
                      icon: const Text('Lihat Semua'),
                      label: const Icon(Icons.arrow_forward_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                if (summary.recentTransactions.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 28,
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.receipt_long_outlined,
                            size: 38,
                            color: colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Belum ada transaksi pada siklus ini',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Ketuk tombol "+ Catat Transaksi" untuk mencatat kiriman orang tua atau pengeluaran harian.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...summary.recentTransactions.map(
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
    );
  }
}

class _CycleStatusBanner extends StatelessWidget {
  final CyclePeriod period;
  final VoidCallback onViewPreviousCycle;

  const _CycleStatusBanner({
    required this.period,
    required this.onViewPreviousCycle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final now = DateTime.now();

    final daysLeft = period.daysUntilRecap(now);
    final elapsed = period.elapsedDays(now);
    final totalDays = period.totalDays;
    final progress = totalDays > 0
        ? (elapsed / totalDays).clamp(0.0, 1.0)
        : 0.0;

    final isRolloverToday = period.isCycleRolloverDay(now);
    final isLastDayOfCycle = daysLeft <= 1 && !isRolloverToday;
    final isApproachingDue = daysLeft <= 3 && !isRolloverToday;

    final Color bgColor;
    final Color fgColor;
    final IconData statusIcon;
    final String headline;
    final String subtitle;

    if (isLastDayOfCycle) {
      bgColor = colorScheme.errorContainer;
      fgColor = colorScheme.onErrorContainer;
      statusIcon = Icons.notifications_active_rounded;
      headline = 'Siklus 1 Bulan Sudah Jatuh Tempo!';
      subtitle =
          'Periode ${period.formattedRange} segera berakhir. Waktunya menyiapkan rekap bulanan untuk orang tua.';
    } else if (isRolloverToday) {
      bgColor = colorScheme.tertiaryContainer;
      fgColor = colorScheme.onTertiaryContainer;
      statusIcon = Icons.event_available_rounded;
      headline = 'Tanggal Rekap Bulanan Tiba (Tgl ${period.billingCycleDay})';
      subtitle =
          'Siklus 1 bulan sebelumnya telah selesai! Siklus aktif baru (${period.formattedRange}) dimulai hari ini • $daysLeft hari menuju rekap berikutnya.';
    } else if (isApproachingDue) {
      bgColor = colorScheme.secondaryContainer;
      fgColor = colorScheme.onSecondaryContainer;
      statusIcon = Icons.schedule_rounded;
      headline = 'Mendekati Tanggal Rekap ($daysLeft Hari Lagi)';
      subtitle =
          'Periode aktif: ${period.formattedRange} • Rekap berikutnya pada ${DateFormatter.formatShort(period.nextCycleStartDate)}.';
    } else {
      bgColor = colorScheme.primaryContainer.withValues(alpha: 0.65);
      fgColor = colorScheme.onPrimaryContainer;
      statusIcon = Icons.date_range_rounded;
      headline = 'Tinggal $daysLeft Hari Menuju Tanggal Rekap';
      subtitle =
          'Periode aktif: ${period.formattedRange} (Hari ke-$elapsed dari $totalDays hari).';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(statusIcon, color: fgColor, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      headline,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: fgColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: fgColor.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: fgColor.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(fgColor),
            ),
          ),
          if (isRolloverToday) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: fgColor,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onViewPreviousCycle,
                icon: const Icon(Icons.history_rounded, size: 16),
                label: const Text('Cek Rekap Siklus Bulan Lalu'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BalanceSummaryCard extends StatelessWidget {
  final CycleSummaryModel summary;

  const _BalanceSummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final balance = summary.remainingBalance;
    final isNegative = balance < 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Sisa Saldo Siklus Ini',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (isNegative
                            ? AppTheme.expenseColor
                            : AppTheme.incomeColor)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    isNegative ? 'Defisit' : 'Aman',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isNegative
                          ? AppTheme.expenseColor
                          : AppTheme.incomeColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              CurrencyFormatter.format(balance),
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: isNegative
                    ? AppTheme.expenseColor
                    : colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    label: 'Total Pemasukan',
                    amount: CurrencyFormatter.format(summary.totalIncome),
                    badge: '${summary.remittanceCount}x kiriman',
                    accentColor: AppTheme.incomeColor,
                    icon: Icons.south_west_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MetricTile(
                    label: 'Total Pengeluaran',
                    amount: CurrencyFormatter.format(summary.totalExpense),
                    badge:
                        '${summary.transactions.where((t) => t.type == TransactionType.expense).length} transaksi',
                    accentColor: AppTheme.expenseColor,
                    icon: Icons.north_east_rounded,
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

class _MetricTile extends StatelessWidget {
  final String label;
  final String amount;
  final String badge;
  final Color accentColor;
  final IconData icon;

  const _MetricTile({
    required this.label,
    required this.amount,
    required this.badge,
    required this.accentColor,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(icon, size: 15, color: accentColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            amount,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: accentColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            badge,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpenseCategoryChartCard extends StatelessWidget {
  final CycleSummaryModel summary;
  final int touchedIndex;
  final ValueChanged<int> onTouchIndexChanged;

  const _ExpenseCategoryChartCard({
    required this.summary,
    required this.touchedIndex,
    required this.onTouchIndexChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final items = summary.expenseByCategory;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pengeluaran per Kategori',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Distribusi pengeluaran Anda pada siklus bulan aktif',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Column(
                    children: [
                      Icon(
                        Icons.pie_chart_outline_rounded,
                        size: 40,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Belum ada data pengeluaran untuk ditampilkan',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              SizedBox(
                height: 190,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 54,
                        pieTouchData: PieTouchData(
                          touchCallback: (FlTouchEvent event, response) {
                            if (!event.isInterestedForInteractions ||
                                response == null ||
                                response.touchedSection == null) {
                              if (touchedIndex != -1) {
                                onTouchIndexChanged(-1);
                              }
                              return;
                            }
                            onTouchIndexChanged(
                              response.touchedSection!.touchedSectionIndex,
                            );
                          },
                        ),
                        sections: List.generate(items.length, (index) {
                          final item = items[index];
                          final meta = TransactionCategories.resolve(
                            item.category,
                            TransactionType.expense,
                          );
                          final isTouched = index == touchedIndex;
                          return PieChartSectionData(
                            color: meta.color,
                            value: item.totalAmount.toDouble(),
                            radius: isTouched ? 42 : 34,
                            showTitle: item.percentage >= 10,
                            title: '${item.percentage.toStringAsFixed(0)}%',
                            titleStyle: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          );
                        }),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Total Keluar',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          CurrencyFormatter.format(summary.totalExpense),
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ...List.generate(items.length, (index) {
                final item = items[index];
                final meta = TransactionCategories.resolve(
                  item.category,
                  TransactionType.expense,
                );
                final pctText =
                    '${item.percentage.toStringAsFixed(1).replaceAll('.', ',')}%';

                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == items.length - 1 ? 0 : 12,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: meta.color.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              meta.icon,
                              size: 16,
                              color: meta.color,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.category,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            pctText,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            CurrencyFormatter.format(item.totalAmount),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (item.percentage / 100.0).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor:
                              colorScheme.surfaceContainerHighest,
                          valueColor: AlwaysStoppedAnimation<Color>(meta.color),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
