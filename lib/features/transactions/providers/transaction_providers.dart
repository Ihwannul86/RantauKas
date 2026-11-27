import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/transaction_categories.dart';
import '../../../core/providers/app_providers.dart';
import '../../../models/transaction_model.dart';

class TransactionsNotifier extends AsyncNotifier<List<TransactionModel>> {
  @override
  Future<List<TransactionModel>> build() async {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return const [];
    }
    return ref.read(transactionServiceProvider).fetchTransactions();
  }

  Future<void> refresh() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      state = const AsyncData([]);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(transactionServiceProvider).fetchTransactions(),
    );
  }

  Future<TransactionModel> addTransaction({
    required TransactionType type,
    required String category,
    required int amount,
    required DateTime transactionDate,
    String? note,
    Uint8List? compressedReceiptBytes,
  }) async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      throw StateError('Sesi pengguna tidak ditemukan. Silakan masuk kembali.');
    }

    String? receiptUrl;
    if (compressedReceiptBytes != null) {
      receiptUrl = await ref
          .read(receiptStorageServiceProvider)
          .uploadCompressedReceipt(
            userId: user.id,
            compressedBytes: compressedReceiptBytes,
          );
    }

    final created = await ref.read(transactionServiceProvider).createTransaction(
          type: type,
          category: category,
          amount: amount,
          transactionDate: transactionDate,
          note: note,
          receiptUrl: receiptUrl,
        );

    final currentList = state.asData?.value ?? const <TransactionModel>[];
    final updated = [created, ...currentList]..sort(_compareTransactions);
    state = AsyncData(updated);

    try {
      await ref
          .read(notificationServiceProvider)
          .showTransactionSavedNotification(
            type: created.type,
            category: created.category,
            amount: created.amount,
          );
    } catch (_) {
      // Abaikan kegagalan izin notifikasi lokal agar transaksi tetap tersimpan lancar.
    }

    return created;
  }

  Future<TransactionModel> editTransaction({
    required TransactionModel existing,
    required TransactionType type,
    required String category,
    required int amount,
    required DateTime transactionDate,
    String? note,
    Uint8List? newCompressedReceiptBytes,
    bool removeExistingReceipt = false,
  }) async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      throw StateError('Sesi pengguna tidak ditemukan. Silakan masuk kembali.');
    }

    String? newReceiptUrl;
    if (newCompressedReceiptBytes != null) {
      newReceiptUrl = await ref
          .read(receiptStorageServiceProvider)
          .uploadCompressedReceipt(
            userId: user.id,
            compressedBytes: newCompressedReceiptBytes,
          );
    }

    final saved = await ref.read(transactionServiceProvider).updateTransaction(
          existing: existing,
          type: type,
          category: category,
          amount: amount,
          transactionDate: transactionDate,
          note: note,
          newReceiptUrl: newReceiptUrl,
          removeExistingReceipt:
              removeExistingReceipt && newCompressedReceiptBytes == null,
        );

    final currentList = state.asData?.value ?? const <TransactionModel>[];
    final updated = [
      for (final item in currentList)
        if (item.id == saved.id) saved else item,
    ]..sort(_compareTransactions);
    state = AsyncData(updated);
    return saved;
  }

  Future<void> removeTransaction(TransactionModel transaction) async {
    await ref.read(transactionServiceProvider).deleteTransaction(transaction);
    final currentList = state.asData?.value ?? const <TransactionModel>[];
    state = AsyncData(
      currentList.where((item) => item.id != transaction.id).toList(),
    );
  }

  static int _compareTransactions(TransactionModel a, TransactionModel b) {
    final byDate = b.transactionDate.compareTo(a.transactionDate);
    if (byDate != 0) return byDate;
    return b.createdAt.compareTo(a.createdAt);
  }
}

final transactionsProvider =
    AsyncNotifierProvider<TransactionsNotifier, List<TransactionModel>>(
  TransactionsNotifier.new,
);

final receiptDisplayUrlProvider =
    FutureProvider.autoDispose.family<String?, String>((ref, rawUrl) async {
  return ref.read(receiptStorageServiceProvider).resolveDisplayUrl(rawUrl);
});
