import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants/transaction_categories.dart';
import '../core/utils/date_formatter.dart';
import '../models/transaction_model.dart';
import 'receipt_storage_service.dart';

class TransactionService {
  static const String tableName = 'transactions';

  final SupabaseClient _client;
  final ReceiptStorageService _receiptStorageService;

  TransactionService({
    SupabaseClient? client,
    ReceiptStorageService? receiptStorageService,
  })  : _client = client ?? Supabase.instance.client,
        _receiptStorageService =
            receiptStorageService ?? ReceiptStorageService(client: client);

  String _requireUserId() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const TransactionFailure(
        'Sesi login berakhir. Silakan masuk kembali.',
      );
    }
    return user.id;
  }

  Future<List<TransactionModel>> fetchTransactions({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final userId = _requireUserId();

    try {
      var query = _client.from(tableName).select().eq('user_id', userId);

      if (startDate != null) {
        query = query.gte(
          'transaction_date',
          DateFormatter.toDbDate(startDate),
        );
      }
      if (endDate != null) {
        query = query.lte(
          'transaction_date',
          DateFormatter.toDbDate(endDate),
        );
      }

      final rows = await query
          .order('transaction_date', ascending: false)
          .order('created_at', ascending: false);

      return (rows as List<dynamic>)
          .map((row) => TransactionModel.fromJson(row as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw TransactionFailure(_mapError(e));
    }
  }

  Future<TransactionModel> createTransaction({
    required TransactionType type,
    required String category,
    required int amount,
    required DateTime transactionDate,
    String? note,
    String? receiptUrl,
  }) async {
    final userId = _requireUserId();

    final draft = TransactionModel(
      id: '',
      userId: userId,
      type: type,
      category: category,
      amount: amount,
      transactionDate: transactionDate,
      note: note,
      receiptUrl: receiptUrl,
      createdAt: DateTime.now(),
    );

    try {
      final inserted = await _client
          .from(tableName)
          .insert(draft.toInsertMap())
          .select()
          .single();

      return TransactionModel.fromJson(inserted);
    } catch (e) {
      throw TransactionFailure(_mapError(e));
    }
  }

  Future<TransactionModel> updateTransaction({
    required TransactionModel existing,
    required TransactionType type,
    required String category,
    required int amount,
    required DateTime transactionDate,
    String? note,
    String? newReceiptUrl,
    bool removeExistingReceipt = false,
  }) async {
    final userId = _requireUserId();

    final shouldDeleteOldReceipt = existing.hasReceipt &&
        (removeExistingReceipt ||
            (newReceiptUrl != null && newReceiptUrl != existing.receiptUrl));

    final resolvedReceiptUrl = removeExistingReceipt
        ? null
        : (newReceiptUrl ?? existing.receiptUrl);

    final updatedDraft = existing.copyWith(
      type: type,
      category: category,
      amount: amount,
      transactionDate: transactionDate,
      note: note,
      clearNote: note == null || note.trim().isEmpty,
      receiptUrl: resolvedReceiptUrl,
      clearReceipt: resolvedReceiptUrl == null,
    );

    try {
      final row = await _client
          .from(tableName)
          .update(
            updatedDraft.toUpdateMap(clearReceipt: resolvedReceiptUrl == null),
          )
          .eq('id', existing.id)
          .eq('user_id', userId)
          .select()
          .single();

      if (shouldDeleteOldReceipt) {
        await _receiptStorageService.deleteReceiptIfExists(existing.receiptUrl);
      }

      return TransactionModel.fromJson(row);
    } catch (e) {
      throw TransactionFailure(_mapError(e));
    }
  }

  Future<void> deleteTransaction(TransactionModel transaction) async {
    final userId = _requireUserId();

    try {
      await _client
          .from(tableName)
          .delete()
          .eq('id', transaction.id)
          .eq('user_id', userId);

      if (transaction.hasReceipt) {
        await _receiptStorageService.deleteReceiptIfExists(
          transaction.receiptUrl,
        );
      }
    } catch (e) {
      throw TransactionFailure(_mapError(e));
    }
  }

  static String _mapError(Object error) {
    if (error is TransactionFailure) return error.message;
    if (error is ReceiptException) return error.message;
    if (error is PostgrestException) {
      return 'Gagal memproses data transaksi: ${error.message}';
    }
    final raw = error.toString().toLowerCase();
    if (raw.contains('socketexception') || raw.contains('failed host lookup')) {
      return 'Koneksi internet terputus. Periksa jaringan Anda lalu coba lagi.';
    }
    return 'Terjadi kesalahan saat menyimpan atau memuat transaksi.';
  }
}

class TransactionFailure implements Exception {
  final String message;
  const TransactionFailure(this.message);

  @override
  String toString() => message;
}
