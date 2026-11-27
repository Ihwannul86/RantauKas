import 'package:flutter/material.dart';

enum TransactionType {
  income,
  expense;

  String get dbValue => this == TransactionType.income ? 'income' : 'expense';

  String get label =>
      this == TransactionType.income ? 'Pemasukan' : 'Pengeluaran';

  static TransactionType fromString(String value) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'income' || normalized == 'pemasukan') {
      return TransactionType.income;
    }
    return TransactionType.expense;
  }
}

class CategoryItem {
  final String name;
  final TransactionType type;
  final IconData icon;
  final Color color;

  const CategoryItem({
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
  });
}

class TransactionCategories {
  TransactionCategories._();

  static const String parentRemittance = 'Kiriman Orang Tua';
  static const String otherIncome = 'Tambahan Lain';

  static const List<CategoryItem> incomeCategories = [
    CategoryItem(
      name: parentRemittance,
      type: TransactionType.income,
      icon: Icons.family_restroom_rounded,
      color: Color(0xFF16A34A),
    ),
    CategoryItem(
      name: otherIncome,
      type: TransactionType.income,
      icon: Icons.account_balance_wallet_rounded,
      color: Color(0xFF0D9488),
    ),
  ];

  static const List<CategoryItem> expenseCategories = [
    CategoryItem(
      name: 'Makan & Minum',
      type: TransactionType.expense,
      icon: Icons.restaurant_rounded,
      color: Color(0xFFEA580C),
    ),
    CategoryItem(
      name: 'Kost & Listrik',
      type: TransactionType.expense,
      icon: Icons.home_work_rounded,
      color: Color(0xFF2563EB),
    ),
    CategoryItem(
      name: 'Transport/Bensin',
      type: TransactionType.expense,
      icon: Icons.two_wheeler_rounded,
      color: Color(0xFF7C3AED),
    ),
    CategoryItem(
      name: 'Kuliah',
      type: TransactionType.expense,
      icon: Icons.school_rounded,
      color: Color(0xFF0284C7),
    ),
    CategoryItem(
      name: 'Kebutuhan Harian',
      type: TransactionType.expense,
      icon: Icons.shopping_bag_rounded,
      color: Color(0xFFDB2777),
    ),
    CategoryItem(
      name: 'Lainnya',
      type: TransactionType.expense,
      icon: Icons.more_horiz_rounded,
      color: Color(0xFF64748B),
    ),
  ];

  static List<CategoryItem> byType(TransactionType type) {
    return type == TransactionType.income
        ? incomeCategories
        : expenseCategories;
  }

  static CategoryItem resolve(String categoryName, TransactionType type) {
    final list = byType(type);
    for (final item in list) {
      if (item.name.toLowerCase() == categoryName.trim().toLowerCase()) {
        return item;
      }
    }
    return CategoryItem(
      name: categoryName,
      type: type,
      icon: type == TransactionType.income
          ? Icons.savings_rounded
          : Icons.receipt_long_rounded,
      color: type == TransactionType.income
          ? const Color(0xFF16A34A)
          : const Color(0xFF64748B),
    );
  }
}
