import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../core/utils/currency_formatter.dart';
import '../models/cycle_summary_model.dart';

class ShareReportService {
  /// Menyusun teks ringkasan otomatis berbahasa Indonesia yang sopan untuk WhatsApp orang tua.
  static String buildWhatsAppSummaryText(
    CycleSummaryModel summary, {
    String? username,
  }) {
    final cleanName = username?.trim() ?? '';
    final greetingLine = cleanName.isNotEmpty
        ? 'Halo Ayah/Ibu, berikut rekap laporan keuangan bulanan RantauKas dari $cleanName:'
        : 'Halo Ayah/Ibu, berikut rekap laporan keuangan bulanan RantauKas saya:';

    final lines = <String>[
      greetingLine,
      '',
      'Periode Siklus: ${summary.period.formattedRange}',
      'Total Pemasukan: ${CurrencyFormatter.format(summary.totalIncome)} (${summary.remittanceCount}x kiriman)',
      'Total Pengeluaran: ${CurrencyFormatter.format(summary.totalExpense)}',
      'Sisa Saldo: ${CurrencyFormatter.format(summary.remainingBalance)}',
    ];

    if (summary.expenseByCategory.isNotEmpty) {
      lines.add('');
      lines.add('Rincian Pengeluaran per Kategori:');
      for (final cat in summary.expenseByCategory) {
        final pct = cat.percentage.toStringAsFixed(0);
        lines.add(
          '- ${cat.category}: ${CurrencyFormatter.format(cat.totalAmount)} ($pct%)',
        );
      }
    }

    lines.add('');
    lines.add(
      'Dokumen laporan lengkap terlampir pada pesan ini. Terima kasih Ayah & Ibu.',
    );

    return lines.join('\n');
  }

  /// Membagikan file laporan (`.xlsx` / `.pdf`) beserta teks ringkasan otomatis ke WhatsApp / aplikasi lain.
  Future<ShareResult> shareReportFiles({
    required List<File> files,
    required CycleSummaryModel summary,
    String? username,
  }) async {
    final xFiles = files.map((file) {
      final ext = p.extension(file.path).toLowerCase();
      final mime = switch (ext) {
        '.pdf' => 'application/pdf',
        '.xlsx' =>
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        _ => null,
      };
      return XFile(file.path, mimeType: mime);
    }).toList();

    final cleanName = username?.trim() ?? '';
    final subjectPrefix = cleanName.isNotEmpty
        ? 'Laporan Keuangan RantauKas - $cleanName'
        : 'Laporan Keuangan RantauKas';

    return SharePlus.instance.share(
      ShareParams(
        files: xFiles,
        text: buildWhatsAppSummaryText(summary, username: username),
        subject: '$subjectPrefix (${summary.period.formattedRange})',
      ),
    );
  }

  /// Membuka file hasil ekspor menggunakan penampil dokumen di perangkat Android.
  Future<OpenResult> openFile(File file) {
    return OpenFilex.open(file.path);
  }

  /// Menyalin file laporan ke folder Download Android (jika diizinkan sistem) agar mudah diakses di File Manager.
  Future<File?> tryCopyToAndroidDownloads(File sourceFile) async {
    if (!Platform.isAndroid) return null;
    try {
      final downloadDir = Directory('/storage/emulated/0/Download');
      if (!await downloadDir.exists()) return null;

      final fileName = p.basename(sourceFile.path);
      final targetPath = p.join(downloadDir.path, fileName);
      return await sourceFile.copy(targetPath);
    } catch (_) {
      return null;
    }
  }
}
