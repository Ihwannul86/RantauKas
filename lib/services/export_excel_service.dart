import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/constants/transaction_categories.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../models/cycle_summary_model.dart';
import '../models/user_profile_model.dart';
import 'receipt_storage_service.dart';

class ExportExcelService {
  final ReceiptStorageService _receiptStorageService;

  ExportExcelService({ReceiptStorageService? receiptStorageService})
      : _receiptStorageService =
            receiptStorageService ?? ReceiptStorageService();

  /// Contoh nama file: `RantauKas_BudiSantoso_Des2026.xlsx`
  static String buildReportFileName({
    required CycleSummaryModel summary,
    String? username,
    required String extension,
  }) {
    final cleanUser = UserProfileModel.sanitizeForFilename(
      username ?? 'Pengguna',
    );
    final rawPeriodTag = DateFormat(
      'MMMyyyy',
      'id_ID',
    ).format(summary.period.endDate);
    final cleanPeriodTag = rawPeriodTag.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    final ext = extension.startsWith('.') ? extension.substring(1) : extension;
    return 'RantauKas_${cleanUser}_$cleanPeriodTag.$ext';
  }

  /// Membuat file `.xlsx` 2 sheet (`Ringkasan` dan `Detail Transaksi`) untuk 1 periode siklus.
  Future<File> generateMonthlyExcel({
    required CycleSummaryModel summary,
    String? username,
    String? userEmail,
    Directory? outputDirectory,
  }) async {
    final Map<String, String> resolvedReceiptUrls = {};
    for (final tx in summary.transactions) {
      if (tx.hasReceipt) {
        final resolved = await _receiptStorageService.resolveDisplayUrl(
          tx.receiptUrl,
          expiresInSeconds: 60 * 60 * 24 * 30, // Berlaku 30 hari untuk orang tua
        );
        if (resolved != null && resolved.isNotEmpty) {
          resolvedReceiptUrls[tx.id] = resolved;
        }
      }
    }

    final bytes = encodeMonthlyExcelBytes(
      summary: summary,
      resolvedReceiptUrls: resolvedReceiptUrls,
      username: username,
      userEmail: userEmail,
    );

    final dir = outputDirectory ?? await getApplicationDocumentsDirectory();
    final fileName = buildReportFileName(
      summary: summary,
      username: username,
      extension: 'xlsx',
    );
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Menghasilkan bytes `.xlsx` dengan Sheet 1 `Ringkasan` dan Sheet 2 `Detail Transaksi`.
  Uint8List encodeMonthlyExcelBytes({
    required CycleSummaryModel summary,
    required Map<String, String> resolvedReceiptUrls,
    String? username,
    String? userEmail,
  }) {
    final excel = Excel.createExcel();

    excel.rename('Sheet1', 'Ringkasan');
    final summarySheet = excel['Ringkasan'];
    final detailSheet = excel['Detail Transaksi'];

    _populateSummarySheet(
      sheet: summarySheet,
      summary: summary,
      username: username,
      userEmail: userEmail,
    );

    _populateDetailSheet(
      sheet: detailSheet,
      summary: summary,
      resolvedReceiptUrls: resolvedReceiptUrls,
    );

    final encoded = excel.encode();
    if (encoded == null || encoded.isEmpty) {
      throw const ExportExcelException(
        'Gagal menyusun berkas Excel laporan bulanan.',
      );
    }
    return Uint8List.fromList(encoded);
  }

  void _populateSummarySheet({
    required Sheet sheet,
    required CycleSummaryModel summary,
    String? username,
    String? userEmail,
  }) {
    final titleStyle = CellStyle(
      bold: true,
      fontSize: 14,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.fromHexString('#0F766E'),
    );
    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.fromHexString('#0F766E'),
    );
    final boldLabelStyle = CellStyle(bold: true);
    final incomeStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.fromHexString('#15803D'),
    );
    final expenseStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.fromHexString('#B91C1C'),
    );

    final resolvedUsername =
        (username != null && username.trim().isNotEmpty) ? username.trim() : '-';
    final resolvedEmail =
        (userEmail != null && userEmail.trim().isNotEmpty)
            ? userEmail.trim()
            : '-';

    // Judul Laporan & Identitas
    _setCell(
      sheet,
      col: 0,
      row: 0,
      value: TextCellValue('LAPORAN KEUANGAN BULANAN RANTAUKAS'),
      style: titleStyle,
    );

    _setCell(
      sheet,
      col: 0,
      row: 2,
      value: TextCellValue('Nama / Username'),
      style: boldLabelStyle,
    );
    _setCell(
      sheet,
      col: 1,
      row: 2,
      value: TextCellValue(resolvedUsername),
      style: boldLabelStyle,
    );

    _setCell(
      sheet,
      col: 0,
      row: 3,
      value: TextCellValue('Email Akun'),
      style: boldLabelStyle,
    );
    _setCell(
      sheet,
      col: 1,
      row: 3,
      value: TextCellValue(resolvedEmail),
    );

    _setCell(
      sheet,
      col: 0,
      row: 4,
      value: TextCellValue('Periode Siklus'),
      style: boldLabelStyle,
    );
    _setCell(
      sheet,
      col: 1,
      row: 4,
      value: TextCellValue(summary.period.formattedRange),
    );

    _setCell(
      sheet,
      col: 0,
      row: 5,
      value: TextCellValue('Tanggal Dibuat'),
      style: boldLabelStyle,
    );
    _setCell(
      sheet,
      col: 1,
      row: 5,
      value: TextCellValue(DateFormatter.formatFull(DateTime.now())),
    );

    // Tabel Ringkasan Utama
    _setCell(
      sheet,
      col: 0,
      row: 7,
      value: TextCellValue('Komponen Ringkasan'),
      style: headerStyle,
    );
    _setCell(
      sheet,
      col: 1,
      row: 7,
      value: TextCellValue('Nominal (Rp)'),
      style: headerStyle,
    );
    _setCell(
      sheet,
      col: 2,
      row: 7,
      value: TextCellValue('Nominal Terformat'),
      style: headerStyle,
    );
    _setCell(
      sheet,
      col: 3,
      row: 7,
      value: TextCellValue('Keterangan'),
      style: headerStyle,
    );

    // Total Pemasukan
    _setCell(
      sheet,
      col: 0,
      row: 8,
      value: TextCellValue('Total Pemasukan'),
      style: boldLabelStyle,
    );
    _setCell(
      sheet,
      col: 1,
      row: 8,
      value: IntCellValue(summary.totalIncome),
      style: incomeStyle,
    );
    _setCell(
      sheet,
      col: 2,
      row: 8,
      value: TextCellValue(CurrencyFormatter.format(summary.totalIncome)),
      style: incomeStyle,
    );
    _setCell(
      sheet,
      col: 3,
      row: 8,
      value: TextCellValue('${summary.remittanceCount}x kiriman orang tua'),
    );

    // Total Pengeluaran
    final expenseTxCount = summary.transactions
        .where((tx) => tx.type == TransactionType.expense)
        .length;
    _setCell(
      sheet,
      col: 0,
      row: 9,
      value: TextCellValue('Total Pengeluaran'),
      style: boldLabelStyle,
    );
    _setCell(
      sheet,
      col: 1,
      row: 9,
      value: IntCellValue(summary.totalExpense),
      style: expenseStyle,
    );
    _setCell(
      sheet,
      col: 2,
      row: 9,
      value: TextCellValue(CurrencyFormatter.format(summary.totalExpense)),
      style: expenseStyle,
    );
    _setCell(
      sheet,
      col: 3,
      row: 9,
      value: TextCellValue('$expenseTxCount transaksi pengeluaran'),
    );

    // Sisa Saldo
    _setCell(
      sheet,
      col: 0,
      row: 10,
      value: TextCellValue('Sisa Saldo Siklus Ini'),
      style: boldLabelStyle,
    );
    _setCell(
      sheet,
      col: 1,
      row: 10,
      value: IntCellValue(summary.remainingBalance),
      style: summary.remainingBalance < 0 ? expenseStyle : incomeStyle,
    );
    _setCell(
      sheet,
      col: 2,
      row: 10,
      value: TextCellValue(CurrencyFormatter.format(summary.remainingBalance)),
      style: summary.remainingBalance < 0 ? expenseStyle : incomeStyle,
    );
    _setCell(
      sheet,
      col: 3,
      row: 10,
      value: TextCellValue(
        summary.remainingBalance < 0 ? 'Defisit' : 'Saldo Positif',
      ),
    );

    // Rekap Pengeluaran per Kategori
    _setCell(
      sheet,
      col: 0,
      row: 12,
      value: TextCellValue('Kategori Pengeluaran'),
      style: headerStyle,
    );
    _setCell(
      sheet,
      col: 1,
      row: 12,
      value: TextCellValue('Frekuensi'),
      style: headerStyle,
    );
    _setCell(
      sheet,
      col: 2,
      row: 12,
      value: TextCellValue('Persentase'),
      style: headerStyle,
    );
    _setCell(
      sheet,
      col: 3,
      row: 12,
      value: TextCellValue('Total Nominal'),
      style: headerStyle,
    );

    if (summary.expenseByCategory.isEmpty) {
      _setCell(
        sheet,
        col: 0,
        row: 13,
        value: TextCellValue('Belum ada pengeluaran pada periode ini'),
      );
    } else {
      for (int i = 0; i < summary.expenseByCategory.length; i++) {
        final cat = summary.expenseByCategory[i];
        final rowIdx = 13 + i;
        _setCell(
          sheet,
          col: 0,
          row: rowIdx,
          value: TextCellValue(cat.category),
        );
        _setCell(
          sheet,
          col: 1,
          row: rowIdx,
          value: TextCellValue('${cat.transactionCount}x transaksi'),
        );
        _setCell(
          sheet,
          col: 2,
          row: rowIdx,
          value: TextCellValue(
            '${cat.percentage.toStringAsFixed(1).replaceAll('.', ',')}%',
          ),
        );
        _setCell(
          sheet,
          col: 3,
          row: rowIdx,
          value: TextCellValue(CurrencyFormatter.format(cat.totalAmount)),
        );
      }
    }

    sheet.setColumnWidth(0, 28);
    sheet.setColumnWidth(1, 22);
    sheet.setColumnWidth(2, 22);
    sheet.setColumnWidth(3, 30);
  }

  void _populateDetailSheet({
    required Sheet sheet,
    required CycleSummaryModel summary,
    required Map<String, String> resolvedReceiptUrls,
  }) {
    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.fromHexString('#0F766E'),
    );

    final headers = [
      'Tanggal',
      'Jenis',
      'Kategori',
      'Nominal (Rp)',
      'Nominal Terformat',
      'Catatan',
      'URL Foto Struk',
    ];

    for (int col = 0; col < headers.length; col++) {
      _setCell(
        sheet,
        col: col,
        row: 0,
        value: TextCellValue(headers[col]),
        style: headerStyle,
      );
    }

    final chronological = [...summary.transactions]..sort((a, b) {
      final byDate = a.transactionDate.compareTo(b.transactionDate);
      if (byDate != 0) return byDate;
      return a.createdAt.compareTo(b.createdAt);
    });

    if (chronological.isEmpty) {
      _setCell(
        sheet,
        col: 0,
        row: 1,
        value: TextCellValue('Belum ada transaksi pada periode ini'),
      );
    } else {
      for (int i = 0; i < chronological.length; i++) {
        final tx = chronological[i];
        final row = i + 1;
        final receiptLink =
            resolvedReceiptUrls[tx.id] ?? (tx.receiptUrl ?? '-');

        _setCell(
          sheet,
          col: 0,
          row: row,
          value: TextCellValue(DateFormatter.formatShort(tx.transactionDate)),
        );
        _setCell(
          sheet,
          col: 1,
          row: row,
          value: TextCellValue(tx.type.label),
        );
        _setCell(
          sheet,
          col: 2,
          row: row,
          value: TextCellValue(tx.category),
        );
        _setCell(
          sheet,
          col: 3,
          row: row,
          value: IntCellValue(tx.amount),
        );
        _setCell(
          sheet,
          col: 4,
          row: row,
          value: TextCellValue(CurrencyFormatter.format(tx.amount)),
        );
        _setCell(
          sheet,
          col: 5,
          row: row,
          value: TextCellValue(tx.note ?? '-'),
        );
        _setCell(
          sheet,
          col: 6,
          row: row,
          value: TextCellValue(tx.hasReceipt ? receiptLink : '-'),
        );
      }
    }

    sheet.setColumnWidth(0, 16);
    sheet.setColumnWidth(1, 15);
    sheet.setColumnWidth(2, 22);
    sheet.setColumnWidth(3, 16);
    sheet.setColumnWidth(4, 20);
    sheet.setColumnWidth(5, 32);
    sheet.setColumnWidth(6, 48);
  }

  void _setCell(
    Sheet sheet, {
    required int col,
    required int row,
    required CellValue value,
    CellStyle? style,
  }) {
    final cell = sheet.cell(
      CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
    );
    cell.value = value;
    if (style != null) {
      cell.cellStyle = style;
    }
  }
}

class ExportExcelException implements Exception {
  final String message;
  const ExportExcelException(this.message);

  @override
  String toString() => message;
}
