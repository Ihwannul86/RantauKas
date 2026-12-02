import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/constants/transaction_categories.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../models/cycle_summary_model.dart';
import 'export_excel_service.dart';

class ExportPdfService {
  static const PdfColor _tealPrimary = PdfColor.fromInt(0xFF0F766E);
  static const PdfColor _tealLight = PdfColor.fromInt(0xFFF0FDFA);
  static const PdfColor _greenIncome = PdfColor.fromInt(0xFF15803D);
  static const PdfColor _redExpense = PdfColor.fromInt(0xFFB91C1C);
  static const PdfColor _slateBorder = PdfColor.fromInt(0xFFCBD5E1);
  static const PdfColor _slateMuted = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _rowAltBg = PdfColor.fromInt(0xFFF8FAFC);

  /// Membuat berkas PDF laporan keuangan 1 bulan yang rapi untuk dibaca orang tua.
  Future<File> generateMonthlyPdf({
    required CycleSummaryModel summary,
    String? username,
    String? userEmail,
    Directory? outputDirectory,
  }) async {
    final bytes = await buildMonthlyPdfBytes(
      summary: summary,
      username: username,
      userEmail: userEmail,
    );

    final dir = outputDirectory ?? await getApplicationDocumentsDirectory();
    final fileName = ExportExcelService.buildReportFileName(
      summary: summary,
      username: username,
      extension: 'pdf',
    );
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Menghasilkan bytes dokumen PDF A4.
  Future<Uint8List> buildMonthlyPdfBytes({
    required CycleSummaryModel summary,
    String? username,
    String? userEmail,
  }) async {
    final doc = pw.Document(
      title: 'Laporan Bulanan RantauKas (${summary.period.formattedRange})',
      author: username ?? userEmail ?? 'RantauKas',
    );

    final chronological = [...summary.transactions]..sort((a, b) {
      final byDate = a.transactionDate.compareTo(b.transactionDate);
      if (byDate != 0) return byDate;
      return a.createdAt.compareTo(b.createdAt);
    });

    final expenseCount = summary.transactions
        .where((tx) => tx.type == TransactionType.expense)
        .length;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 12),
          padding: const pw.EdgeInsets.only(top: 8),
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: _slateBorder, width: 0.6),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Laporan Keuangan Bulanan RantauKas',
                style: const pw.TextStyle(fontSize: 8.5, color: _slateMuted),
              ),
              pw.Text(
                'Halaman ${context.pageNumber} dari ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8.5, color: _slateMuted),
              ),
            ],
          ),
        ),
        build: (context) => [
          // Header Laporan
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: _tealPrimary,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'LAPORAN KEUANGAN BULANAN',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'RantauKas - Rekap Pemasukan & Pengeluaran Anak Rantau',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Periode: ${_sanitizeAscii(summary.period.formattedRange)}',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (username != null && username.trim().isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(
                        _sanitizeAscii(username.trim()),
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                    if (userEmail != null && userEmail.trim().isNotEmpty) ...[
                      pw.SizedBox(height: 1.5),
                      pw.Text(
                        _sanitizeAscii(userEmail),
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 8.2,
                        ),
                      ),
                    ],
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Dicetak: ${_sanitizeAscii(DateFormatter.formatShort(DateTime.now()))}',
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 8,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Kotak 3 Metrik Utama
          pw.Row(
            children: [
              pw.Expanded(
                child: _buildSummaryBox(
                  title: 'Total Pemasukan',
                  value: CurrencyFormatter.format(summary.totalIncome),
                  subtitle: '${summary.remittanceCount}x kiriman orang tua',
                  accentColor: _greenIncome,
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _buildSummaryBox(
                  title: 'Total Pengeluaran',
                  value: CurrencyFormatter.format(summary.totalExpense),
                  subtitle: '$expenseCount transaksi keluar',
                  accentColor: _redExpense,
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: _buildSummaryBox(
                  title: 'Sisa Saldo Akhir',
                  value: CurrencyFormatter.format(summary.remainingBalance),
                  subtitle: summary.remainingBalance < 0
                      ? 'Status: Defisit'
                      : 'Status: Saldo Positif',
                  accentColor: summary.remainingBalance < 0
                      ? _redExpense
                      : _tealPrimary,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 18),

          // Rekap Pengeluaran per Kategori
          pw.Text(
            'Ringkasan Pengeluaran per Kategori',
            style: pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 6),
          if (summary.expenseByCategory.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _rowAltBg,
                border: pw.Border.all(color: _slateBorder, width: 0.6),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                'Belum ada transaksi pengeluaran pada periode ini.',
                style: const pw.TextStyle(fontSize: 9.5, color: _slateMuted),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: _slateBorder, width: 0.5),
              headerStyle: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: _tealPrimary),
              cellStyle: const pw.TextStyle(fontSize: 9.5),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 5,
              ),
              oddRowDecoration: const pw.BoxDecoration(color: _rowAltBg),
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.center,
                2: pw.Alignment.centerRight,
                3: pw.Alignment.centerRight,
              },
              headers: const [
                'Kategori',
                'Frekuensi',
                'Persentase',
                'Total Nominal',
              ],
              data: summary.expenseByCategory.map((item) {
                return [
                  _sanitizeAscii(item.category),
                  '${item.transactionCount}x',
                  '${item.percentage.toStringAsFixed(1).replaceAll('.', ',')}%',
                  CurrencyFormatter.format(item.totalAmount),
                ];
              }).toList(),
            ),
          pw.SizedBox(height: 18),

          // Tabel Rincian Transaksi
          pw.Text(
            'Rincian Transaksi (${chronological.length} Catatan)',
            style: pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 6),
          if (chronological.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: _rowAltBg,
                border: pw.Border.all(color: _slateBorder, width: 0.6),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                'Belum ada catatan transaksi pada periode ini.',
                style: const pw.TextStyle(fontSize: 9.5, color: _slateMuted),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: _slateBorder, width: 0.5),
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: _tealPrimary),
              cellStyle: const pw.TextStyle(fontSize: 8.8),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              oddRowDecoration: const pw.BoxDecoration(color: _rowAltBg),
              columnWidths: {
                0: const pw.FixedColumnWidth(66),
                1: const pw.FixedColumnWidth(62),
                2: const pw.FixedColumnWidth(88),
                3: const pw.FlexColumnWidth(1.5),
                4: const pw.FixedColumnWidth(38),
                5: const pw.FixedColumnWidth(82),
              },
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.centerLeft,
                4: pw.Alignment.center,
                5: pw.Alignment.centerRight,
              },
              headers: const [
                'Tanggal',
                'Jenis',
                'Kategori',
                'Catatan',
                'Struk',
                'Nominal',
              ],
              data: chronological.map((tx) {
                final prefix = tx.type == TransactionType.income ? '+ ' : '- ';
                return [
                  _sanitizeAscii(DateFormatter.formatShort(tx.transactionDate)),
                  tx.type.label,
                  _sanitizeAscii(tx.category),
                  _sanitizeAscii(tx.note ?? '-'),
                  tx.hasReceipt ? 'Ada' : '-',
                  '$prefix${CurrencyFormatter.format(tx.amount)}',
                ];
              }).toList(),
            ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _buildSummaryBox({
    required String title,
    required String value,
    required String subtitle,
    required PdfColor accentColor,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _tealLight,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _slateBorder, width: 0.7),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: const pw.TextStyle(fontSize: 8.5, color: _slateMuted),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 11.5,
              fontWeight: pw.FontWeight.bold,
              color: accentColor,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            subtitle,
            style: const pw.TextStyle(fontSize: 8, color: _slateMuted),
          ),
        ],
      ),
    );
  }

  /// Menjaga teks tetap aman pada font standar Helvetica PDF.
  static String _sanitizeAscii(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      if (rune == 0x00A0 || rune == 0x202F) {
        buffer.write(' ');
      } else if (rune >= 32 && rune <= 255) {
        buffer.writeCharCode(rune);
      } else if (rune == 0x2013 || rune == 0x2014) {
        buffer.write('-');
      } else if (rune == 0x2022) {
        buffer.write('*');
      }
    }
    final cleaned = buffer.toString().trim();
    return cleaned.isEmpty ? '-' : cleaned;
  }
}
