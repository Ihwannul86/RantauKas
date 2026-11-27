import '../core/constants/transaction_categories.dart';
import '../core/utils/cycle_helper.dart';
import 'transaction_model.dart';

class CategoryExpenseSummary {
  final String category;
  final int totalAmount;
  final int transactionCount;
  final double percentage;

  const CategoryExpenseSummary({
    required this.category,
    required this.totalAmount,
    required this.transactionCount,
    required this.percentage,
  });
}

class CycleSummaryModel {
  final CyclePeriod period;
  final List<TransactionModel> transactions;
  final int totalIncome;
  final int totalExpense;
  final int remittanceCount;
  final List<CategoryExpenseSummary> expenseByCategory;

  const CycleSummaryModel({
    required this.period,
    required this.transactions,
    required this.totalIncome,
    required this.totalExpense,
    required this.remittanceCount,
    required this.expenseByCategory,
  });

  int get remainingBalance => totalIncome - totalExpense;

  List<TransactionModel> get recentTransactions =>
      transactions.take(5).toList();

  factory CycleSummaryModel.fromTransactions({
    required CyclePeriod period,
    required List<TransactionModel> allTransactions,
  }) {
    final inPeriod = allTransactions
        .where((tx) => period.contains(tx.transactionDate))
        .toList()
      ..sort((a, b) {
        final byDate = b.transactionDate.compareTo(a.transactionDate);
        if (byDate != 0) return byDate;
        return b.createdAt.compareTo(a.createdAt);
      });

    int incomeSum = 0;
    int expenseSum = 0;
    int remittances = 0;
    final Map<String, ({int amount, int count})> categoryMap = {};

    for (final tx in inPeriod) {
      if (tx.type == TransactionType.income) {
        incomeSum += tx.amount;
        if (tx.category.trim().toLowerCase() ==
            TransactionCategories.parentRemittance.toLowerCase()) {
          remittances += 1;
        }
      } else {
        expenseSum += tx.amount;
        final prev = categoryMap[tx.category];
        categoryMap[tx.category] = (
          amount: (prev?.amount ?? 0) + tx.amount,
          count: (prev?.count ?? 0) + 1,
        );
      }
    }

    final breakdown = categoryMap.entries.map((entry) {
      final pct = expenseSum > 0
          ? (entry.value.amount / expenseSum) * 100.0
          : 0.0;
      return CategoryExpenseSummary(
        category: entry.key,
        totalAmount: entry.value.amount,
        transactionCount: entry.value.count,
        percentage: pct,
      );
    }).toList()
      ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

    return CycleSummaryModel(
      period: period,
      transactions: inPeriod,
      totalIncome: incomeSum,
      totalExpense: expenseSum,
      remittanceCount: remittances,
      expenseByCategory: breakdown,
    );
  }
}
