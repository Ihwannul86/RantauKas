import '../core/constants/transaction_categories.dart';
import '../core/utils/date_formatter.dart';

class TransactionModel {
  final String id;
  final String userId;
  final TransactionType type;
  final String category;
  final int amount;
  final DateTime transactionDate;
  final String? note;
  final String? receiptUrl;
  final DateTime createdAt;

  const TransactionModel({
    required this.id,
    required this.userId,
    required this.type,
    required this.category,
    required this.amount,
    required this.transactionDate,
    this.note,
    this.receiptUrl,
    required this.createdAt,
  });

  bool get hasReceipt =>
      receiptUrl != null && receiptUrl!.trim().isNotEmpty;

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'];
    final parsedAmount = switch (rawAmount) {
      int v => v,
      num v => v.round(),
      String v => num.tryParse(v)?.round() ?? 0,
      _ => 0,
    };

    final rawNote = json['note'] as String?;
    final rawReceipt = json['receipt_url'] as String?;

    return TransactionModel(
      id: json['id'].toString(),
      userId: json['user_id'].toString(),
      type: TransactionType.fromString(json['type']?.toString() ?? 'expense'),
      category: json['category']?.toString() ?? 'Lainnya',
      amount: parsedAmount,
      transactionDate: DateFormatter.fromDbDate(
        json['transaction_date']?.toString() ?? '',
      ),
      note: (rawNote != null && rawNote.trim().isNotEmpty)
          ? rawNote.trim()
          : null,
      receiptUrl: (rawReceipt != null && rawReceipt.trim().isNotEmpty)
          ? rawReceipt.trim()
          : null,
      createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '')
              ?.toLocal() ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toInsertMap() {
    return {
      'user_id': userId,
      'type': type.dbValue,
      'category': category,
      'amount': amount,
      'transaction_date': DateFormatter.toDbDate(transactionDate),
      'note': (note != null && note!.trim().isNotEmpty) ? note!.trim() : null,
      'receipt_url': (receiptUrl != null && receiptUrl!.trim().isNotEmpty)
          ? receiptUrl!.trim()
          : null,
    };
  }

  Map<String, dynamic> toUpdateMap({bool clearReceipt = false}) {
    return {
      'type': type.dbValue,
      'category': category,
      'amount': amount,
      'transaction_date': DateFormatter.toDbDate(transactionDate),
      'note': (note != null && note!.trim().isNotEmpty) ? note!.trim() : null,
      'receipt_url': clearReceipt
          ? null
          : ((receiptUrl != null && receiptUrl!.trim().isNotEmpty)
              ? receiptUrl!.trim()
              : null),
    };
  }

  TransactionModel copyWith({
    String? id,
    String? userId,
    TransactionType? type,
    String? category,
    int? amount,
    DateTime? transactionDate,
    String? note,
    bool clearNote = false,
    String? receiptUrl,
    bool clearReceipt = false,
    DateTime? createdAt,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      type: type ?? this.type,
      category: category ?? this.category,
      amount: amount ?? this.amount,
      transactionDate: transactionDate ?? this.transactionDate,
      note: clearNote ? null : (note ?? this.note),
      receiptUrl: clearReceipt ? null : (receiptUrl ?? this.receiptUrl),
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
