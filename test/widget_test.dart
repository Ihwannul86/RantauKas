import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:rantaukas/core/constants/transaction_categories.dart';
import 'package:rantaukas/core/utils/currency_formatter.dart';
import 'package:rantaukas/core/utils/cycle_helper.dart';
import 'package:rantaukas/models/cycle_summary_model.dart';
import 'package:rantaukas/models/transaction_model.dart';
import 'package:rantaukas/models/user_settings_model.dart';
import 'package:rantaukas/services/export_excel_service.dart';
import 'package:rantaukas/services/export_pdf_service.dart';
import 'package:rantaukas/services/notification_service.dart';
import 'package:rantaukas/services/receipt_storage_service.dart';
import 'package:rantaukas/services/share_report_service.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
  });

  group('Fase 1 Unit Tests — RantauKas', () {
    test('CurrencyFormatter memformat nominal ke Rupiah Indonesia', () {
      expect(CurrencyFormatter.format(150000), 'Rp 150.000');
      expect(CurrencyFormatter.format(1500000), 'Rp 1.500.000');
      expect(CurrencyFormatter.parseDigits('150.000'), 150000);
    });

    test('Kategori default Pemasukan dan Pengeluaran sesuai spesifikasi', () {
      final incomeNames = TransactionCategories.incomeCategories
          .map((e) => e.name)
          .toList();
      final expenseNames = TransactionCategories.expenseCategories
          .map((e) => e.name)
          .toList();

      expect(incomeNames, ['Kiriman Orang Tua', 'Tambahan Lain']);
      expect(expenseNames, [
        'Makan & Minum',
        'Kost & Listrik',
        'Transport/Bensin',
        'Kuliah',
        'Kebutuhan Harian',
        'Lainnya',
      ]);
    });

    test('ReceiptStorageService.extractStoragePath mengekstrak path struk', () {
      const url =
          'https://example.supabase.co/storage/v1/object/public/receipts/user-123/1700000000.jpg';
      expect(
        ReceiptStorageService.extractStoragePath(url),
        'user-123/1700000000.jpg',
      );
      expect(
        ReceiptStorageService.extractStoragePath('user-123/1700000000.jpg'),
        'user-123/1700000000.jpg',
      );
    });

    test('TransactionModel serialisasi dari dan ke JSON dengan tepat', () {
      final model = TransactionModel.fromJson({
        'id': 'tx-1',
        'user_id': 'user-1',
        'type': 'income',
        'category': 'Kiriman Orang Tua',
        'amount': 1500000,
        'transaction_date': '2026-11-27',
        'note': 'Kiriman bulan ini',
        'receipt_url': 'user-1/1700000000.jpg',
        'created_at': '2026-11-27T05:00:00Z',
      });

      expect(model.type, TransactionType.income);
      expect(model.amount, 1500000);
      expect(model.hasReceipt, isTrue);

      final insertMap = model.toInsertMap();
      expect(insertMap['type'], 'income');
      expect(insertMap['transaction_date'], '2026-11-27');
      expect(insertMap['receipt_url'], 'user-1/1700000000.jpg');
    });
  });

  group('Fase 2 Unit Tests — Siklus Bulanan & Rekap', () {
    test('CycleHelper menghitung rentang siklus aktif & historis dengan tepat', () {
      final refDate = DateTime(2026, 11, 27);

      final active = CycleHelper.getCyclePeriod(
        billingCycleDay: 27,
        referenceDate: refDate,
        monthOffset: 0,
      );
      expect(active.startDate, DateTime(2026, 11, 27));
      expect(active.endDate, DateTime(2026, 12, 26));
      expect(active.formattedRange, '27 Nov 2026 - 26 Des 2026');

      final prev = CycleHelper.getCyclePeriod(
        billingCycleDay: 27,
        referenceDate: refDate,
        monthOffset: -1,
      );
      expect(prev.startDate, DateTime(2026, 10, 27));
      expect(prev.endDate, DateTime(2026, 11, 26));

      final beforeCycleDay = CycleHelper.getCyclePeriod(
        billingCycleDay: 25,
        referenceDate: DateTime(2026, 11, 10),
      );
      expect(beforeCycleDay.startDate, DateTime(2026, 10, 25));
      expect(beforeCycleDay.endDate, DateTime(2026, 11, 24));
    });

    test('CycleSummaryModel menghitung saldo, frekuensi kiriman, & kategori', () {
      final period = CycleHelper.getCyclePeriod(
        billingCycleDay: 1,
        referenceDate: DateTime(2026, 11, 15),
      );

      final txs = [
        TransactionModel(
          id: '1',
          userId: 'u1',
          type: TransactionType.income,
          category: 'Kiriman Orang Tua',
          amount: 1500000,
          transactionDate: DateTime(2026, 11, 1),
          createdAt: DateTime(2026, 11, 1),
        ),
        TransactionModel(
          id: '2',
          userId: 'u1',
          type: TransactionType.income,
          category: 'Kiriman Orang Tua',
          amount: 500000,
          transactionDate: DateTime(2026, 11, 15),
          createdAt: DateTime(2026, 11, 15),
        ),
        TransactionModel(
          id: '3',
          userId: 'u1',
          type: TransactionType.income,
          category: 'Tambahan Lain',
          amount: 200000,
          transactionDate: DateTime(2026, 11, 16),
          createdAt: DateTime(2026, 11, 16),
        ),
        TransactionModel(
          id: '4',
          userId: 'u1',
          type: TransactionType.expense,
          category: 'Makan & Minum',
          amount: 600000,
          transactionDate: DateTime(2026, 11, 10),
          createdAt: DateTime(2026, 11, 10),
        ),
        TransactionModel(
          id: '5',
          userId: 'u1',
          type: TransactionType.expense,
          category: 'Kost & Listrik',
          amount: 400000,
          transactionDate: DateTime(2026, 11, 12),
          createdAt: DateTime(2026, 11, 12),
        ),
        TransactionModel(
          id: '6',
          userId: 'u1',
          type: TransactionType.expense,
          category: 'Kuliah',
          amount: 999000,
          transactionDate: DateTime(2026, 10, 20),
          createdAt: DateTime(2026, 10, 20),
        ),
      ];

      final summary = CycleSummaryModel.fromTransactions(
        period: period,
        allTransactions: txs,
      );

      expect(summary.totalIncome, 2200000);
      expect(summary.remittanceCount, 2);
      expect(summary.totalExpense, 1000000);
      expect(summary.remainingBalance, 1200000);
      expect(summary.expenseByCategory.length, 2);
      expect(summary.expenseByCategory.first.category, 'Makan & Minum');
      expect(summary.expenseByCategory.first.percentage, 60.0);
    });

    test('UserSettingsModel membatasi billing_cycle_day 1-28 dan reminder_hour 0-23', () {
      final parsed = UserSettingsModel.fromJson({
        'user_id': 'u1',
        'billing_cycle_day': 31,
        'reminder_hour': 25,
        'updated_at': '2026-11-27T07:00:00Z',
      });
      expect(parsed.billingCycleDay, 28);
      expect(parsed.reminderHour, 23);
      expect(parsed.formattedReminderHour, '23:00');
    });
  });

  group('Fase 3 Unit Tests — Notifikasi, Excel, PDF & Share WA', () {
    CycleSummaryModel sampleSummary() {
      final period = CycleHelper.getCyclePeriod(
        billingCycleDay: 27,
        referenceDate: DateTime(2026, 11, 27),
      );
      return CycleSummaryModel.fromTransactions(
        period: period,
        allTransactions: [
          TransactionModel(
            id: 'tx-a',
            userId: 'u1',
            type: TransactionType.income,
            category: 'Kiriman Orang Tua',
            amount: 2000000,
            transactionDate: DateTime(2026, 11, 27),
            note: 'Kiriman awal bulan',
            createdAt: DateTime(2026, 11, 27),
          ),
          TransactionModel(
            id: 'tx-b',
            userId: 'u1',
            type: TransactionType.expense,
            category: 'Makan & Minum',
            amount: 350000,
            transactionDate: DateTime(2026, 11, 28),
            note: 'Belanja makan mingguan',
            receiptUrl: 'u1/17000001.jpg',
            createdAt: DateTime(2026, 11, 28),
          ),
        ],
      );
    }

    test('ExportExcelService menghasilkan 2 sheet Ringkasan & Detail Transaksi', () {
      final summary = sampleSummary();
      // Uji fungsi murni encodeMonthlyExcelBytes tanpa perlu koneksi Supabase
      final excelService = _TestableExportExcelService();
      final bytes = excelService.encodeMonthlyExcelBytes(
        summary: summary,
        resolvedReceiptUrls: {'tx-b': 'https://signed.example/receipt.jpg'},
        userEmail: 'mahasiswa@rantaukas.id',
      );

      expect(bytes, isNotEmpty);
      final decoded = Excel.decodeBytes(bytes);
      expect(
        decoded.tables.keys.toList(),
        ['Ringkasan', 'Detail Transaksi'],
      );
    });

    test('ExportPdfService menghasilkan dokumen PDF valid', () async {
      final summary = sampleSummary();
      final pdfService = ExportPdfService();
      final pdfBytes = await pdfService.buildMonthlyPdfBytes(
        summary: summary,
        userEmail: 'mahasiswa@rantaukas.id',
      );

      expect(pdfBytes.length, greaterThan(500));
      final header = String.fromCharCodes(pdfBytes.sublist(0, 4));
      expect(header, '%PDF');
    });

    test('ShareReportService menyusun pesan WhatsApp berbahasa Indonesia lengkap', () {
      final summary = sampleSummary();
      final text = ShareReportService.buildWhatsAppSummaryText(summary);

      expect(text, contains('27 Nov 2026 - 26 Des 2026'));
      expect(text, contains('1x kiriman'));
      expect(text, contains('Rp 2.000.000'));
      expect(text, contains('Rp 1.650.000'));
    });

    test('NotificationService menghitung waktu jadwal bulanan berikutnya', () {
      final now = tz.TZDateTime(tz.local, 2026, 11, 27, 20, 0);
      final next = NotificationService.nextMonthlyTriggerTime(
        billingCycleDay: 27,
        reminderHour: 19,
        nowOverride: now,
      );
      expect(next.year, 2026);
      expect(next.month, 12);
      expect(next.day, 27);
      expect(next.hour, 19);
    });
  });
}

class _TestableExportExcelService extends ExportExcelService {
  _TestableExportExcelService()
      : super(receiptStorageService: _NullSafeReceiptService());
}

class _NullSafeReceiptService implements ReceiptStorageService {
  @override
  Future<CompressedReceipt> compressReceiptFile(dynamic file) =>
      throw UnimplementedError();

  @override
  Future<void> deleteReceiptIfExists(String? receiptUrlOrPath) async {}

  @override
  Future<String?> resolveDisplayUrl(
    String? receiptUrlOrPath, {
    int expiresInSeconds = 3600,
  }) async =>
      receiptUrlOrPath;

  @override
  Future<String> uploadCompressedReceipt({
    required String userId,
    required dynamic compressedBytes,
  }) =>
      throw UnimplementedError();
}
