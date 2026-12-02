import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/cycle_helper.dart';
import '../../../models/cycle_summary_model.dart';
import '../../../models/user_profile_model.dart';
import '../../../services/share_report_service.dart';
import '../../dashboard/providers/dashboard_providers.dart';
import '../../settings/presentation/widgets/user_avatar_button.dart';
import '../../settings/providers/profile_providers.dart';
import '../../transactions/providers/transaction_providers.dart';

enum _ShareAttachmentMode { pdf, excel, both }

class ReportsExportPage extends ConsumerStatefulWidget {
  const ReportsExportPage({super.key});

  @override
  ConsumerState<ReportsExportPage> createState() => _ReportsExportPageState();
}

class _ReportsExportPageState extends ConsumerState<ReportsExportPage> {
  _ShareAttachmentMode _attachmentMode = _ShareAttachmentMode.pdf;
  bool _isExportingExcel = false;
  bool _isExportingPdf = false;
  bool _isSharing = false;

  File? _lastGeneratedFile;
  String? _lastGeneratedLabel;

  bool get _isBusy => _isExportingExcel || _isExportingPdf || _isSharing;

  String _offsetSubtitle(int offset) {
    if (offset == 0) return 'Siklus Aktif Saat Ini';
    if (offset < 0) return '${offset.abs()} Siklus Sebelumnya';
    return '$offset Siklus Berikutnya';
  }

  String _resolveUsername() {
    final user = ref.read(currentUserProvider);
    final profile = ref.read(userProfileProvider).asData?.value;
    if (profile != null && profile.username.trim().isNotEmpty) {
      return profile.username.trim();
    }
    return UserProfileModel.fallback(
      userId: user?.id ?? '',
      email: user?.email,
      metadataUsername: user?.userMetadata?['username']?.toString(),
    ).username;
  }

  Future<void> _handleExportExcel(CycleSummaryModel summary) async {
    setState(() => _isExportingExcel = true);
    try {
      final email = ref.read(currentUserProvider)?.email;
      final username = _resolveUsername();
      final file = await ref
          .read(exportExcelServiceProvider)
          .generateMonthlyExcel(
            summary: summary,
            username: username,
            userEmail: email,
          );

      final copiedToDownload = await ref
          .read(shareReportServiceProvider)
          .tryCopyToAndroidDownloads(file);
      final targetFile = copiedToDownload ?? file;
      final fileName = p.basename(targetFile.path);

      try {
        await ref
            .read(notificationServiceProvider)
            .showExportCompletedNotification(
              formatLabel: 'Excel (.xlsx)',
              fileName: fileName,
            );
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _lastGeneratedFile = targetFile;
        _lastGeneratedLabel = 'Excel (.xlsx)';
      });

      _showExportSuccessSnackBar(
        file: targetFile,
        savedInDownloads: copiedToDownload != null,
      );
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar('Gagal membuat file Excel: $e');
    } finally {
      if (mounted) {
        setState(() => _isExportingExcel = false);
      }
    }
  }

  Future<void> _handleExportPdf(CycleSummaryModel summary) async {
    setState(() => _isExportingPdf = true);
    try {
      final email = ref.read(currentUserProvider)?.email;
      final username = _resolveUsername();
      final file = await ref
          .read(exportPdfServiceProvider)
          .generateMonthlyPdf(
            summary: summary,
            username: username,
            userEmail: email,
          );

      final copiedToDownload = await ref
          .read(shareReportServiceProvider)
          .tryCopyToAndroidDownloads(file);
      final targetFile = copiedToDownload ?? file;
      final fileName = p.basename(targetFile.path);

      try {
        await ref
            .read(notificationServiceProvider)
            .showExportCompletedNotification(
              formatLabel: 'PDF',
              fileName: fileName,
            );
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _lastGeneratedFile = targetFile;
        _lastGeneratedLabel = 'PDF (.pdf)';
      });

      _showExportSuccessSnackBar(
        file: targetFile,
        savedInDownloads: copiedToDownload != null,
      );
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar('Gagal membuat file PDF: $e');
    } finally {
      if (mounted) {
        setState(() => _isExportingPdf = false);
      }
    }
  }

  Future<void> _handleShareToWhatsApp(CycleSummaryModel summary) async {
    setState(() => _isSharing = true);
    try {
      final email = ref.read(currentUserProvider)?.email;
      final username = _resolveUsername();
      final filesToShare = <File>[];

      if (_attachmentMode == _ShareAttachmentMode.pdf ||
          _attachmentMode == _ShareAttachmentMode.both) {
        final pdfFile = await ref
            .read(exportPdfServiceProvider)
            .generateMonthlyPdf(
              summary: summary,
              username: username,
              userEmail: email,
            );
        filesToShare.add(pdfFile);
      }

      if (_attachmentMode == _ShareAttachmentMode.excel ||
          _attachmentMode == _ShareAttachmentMode.both) {
        final excelFile = await ref
            .read(exportExcelServiceProvider)
            .generateMonthlyExcel(
              summary: summary,
              username: username,
              userEmail: email,
            );
        filesToShare.add(excelFile);
      }

      await ref.read(shareReportServiceProvider).shareReportFiles(
            files: filesToShare,
            summary: summary,
            username: username,
          );
    } catch (e) {
      if (!mounted) return;
      _showErrorSnackBar('Gagal membagikan laporan: $e');
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  void _showExportSuccessSnackBar({
    required File file,
    required bool savedInDownloads,
  }) {
    final fileName = p.basename(file.path);
    final locationHint =
        savedInDownloads ? 'di folder Download' : 'di penyimpanan aplikasi';

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text('Berhasil disimpan $locationHint: $fileName'),
        action: SnackBarAction(
          label: 'Buka',
          onPressed: () {
            ref.read(shareReportServiceProvider).openFile(file);
          },
        ),
      ),
    );
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final offset = ref.watch(historyMonthOffsetProvider);
    final period = ref.watch(selectedHistoryCyclePeriodProvider);
    final summaryAsync = ref.watch(selectedHistorySummaryProvider);
    final user = ref.watch(currentUserProvider);
    final profile = ref.watch(userProfileProvider).asData?.value;
    final activeUsername = profile?.username ??
        UserProfileModel.fallback(
          userId: user?.id ?? '',
          email: user?.email,
          metadataUsername: user?.userMetadata?['username']?.toString(),
        ).username;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan & Export'),
        actions: [
          if (offset != 0)
            TextButton.icon(
              onPressed: () {
                ref.read(historyMonthOffsetProvider.notifier).resetToActive();
              },
              icon: const Icon(Icons.today_rounded, size: 18),
              label: const Text('Siklus Ini'),
            ),
          const ReadOnlyProfileAppBarAvatar(),
          const SizedBox(width: 4),
        ],
      ),
      body: summaryAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  size: 48,
                  color: colorScheme.error,
                ),
                const SizedBox(height: 12),
                Text(err.toString(), textAlign: TextAlign.center),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(140, 44),
                  ),
                  onPressed: () {
                    ref.read(transactionsProvider.notifier).refresh();
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Muat Ulang'),
                ),
              ],
            ),
          ),
        ),
        data: (summary) {
          final previewMessage = ShareReportService.buildWhatsAppSummaryText(
            summary,
            username: activeUsername,
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              _PeriodPickerCard(
                period: period,
                subtitle: _offsetSubtitle(offset),
                onPrevious: _isBusy
                    ? null
                    : () => ref
                          .read(historyMonthOffsetProvider.notifier)
                          .previousCycle(),
                onNext: _isBusy
                    ? null
                    : () => ref
                          .read(historyMonthOffsetProvider.notifier)
                          .nextCycle(),
              ),
              const SizedBox(height: 14),
              _ReportSummaryPreviewCard(summary: summary),
              if (_lastGeneratedFile != null) ...[
                const SizedBox(height: 14),
                _LastExportedFileBanner(
                  file: _lastGeneratedFile!,
                  formatLabel: _lastGeneratedLabel ?? 'Laporan',
                  onOpen: () {
                    ref
                        .read(shareReportServiceProvider)
                        .openFile(_lastGeneratedFile!);
                  },
                  onSaveOrShare: () {
                    ref.read(shareReportServiceProvider).shareReportFiles(
                          files: [_lastGeneratedFile!],
                          summary: summary,
                          username: activeUsername,
                        );
                  },
                ),
              ],
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Unduh Dokumen Laporan 1 Bulan',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Buat file Excel 2 sheet (Ringkasan & Detail Transaksi beserta link struk) atau dokumen PDF siap baca.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isBusy
                                  ? null
                                  : () => _handleExportExcel(summary),
                              icon: _isExportingExcel
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                      ),
                                    )
                                  : const Icon(Icons.table_view_rounded),
                              label: Text(
                                _isExportingExcel
                                    ? 'Membuat...'
                                    : 'Export Excel',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _isBusy
                                  ? null
                                  : () => _handleExportPdf(summary),
                              icon: _isExportingPdf
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                      ),
                                    )
                                  : const Icon(Icons.picture_as_pdf_rounded),
                              label: Text(
                                _isExportingPdf ? 'Membuat...' : 'Export PDF',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.send_rounded,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Bagikan Cepat ke WhatsApp Orang Tua',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Pilih format file lampiran, lalu kirim ke WhatsApp beserta teks ringkasan otomatis di bawah ini.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SegmentedButton<_ShareAttachmentMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<_ShareAttachmentMode>(
                            value: _ShareAttachmentMode.pdf,
                            icon: Icon(Icons.picture_as_pdf_outlined, size: 18),
                            label: Text('PDF'),
                          ),
                          ButtonSegment<_ShareAttachmentMode>(
                            value: _ShareAttachmentMode.excel,
                            icon: Icon(Icons.table_chart_outlined, size: 18),
                            label: Text('Excel'),
                          ),
                          ButtonSegment<_ShareAttachmentMode>(
                            value: _ShareAttachmentMode.both,
                            icon: Icon(Icons.folder_copy_outlined, size: 18),
                            label: Text('Semua'),
                          ),
                        ],
                        selected: {_attachmentMode},
                        onSelectionChanged: _isBusy
                            ? null
                            : (selection) {
                                setState(
                                  () => _attachmentMode = selection.first,
                                );
                              },
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pratinjau Pesan Ringkasan Otomatis:',
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              previewMessage,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.incomeColor,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _isBusy
                            ? null
                            : () => _handleShareToWhatsApp(summary),
                        icon: _isSharing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.3,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.share_rounded),
                        label: Text(
                          _isSharing
                              ? 'Menyiapkan Lampiran...'
                              : 'Bagikan ke WhatsApp / Share',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PeriodPickerCard extends StatelessWidget {
  final CyclePeriod period;
  final String subtitle;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _PeriodPickerCard({
    required this.period,
    required this.subtitle,
    this.onPrevious,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Siklus Sebelumnya',
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    period.formattedRange,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: period.monthOffset == 0
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Siklus Berikutnya',
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportSummaryPreviewCard extends StatelessWidget {
  final CycleSummaryModel summary;

  const _ReportSummaryPreviewCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final balance = summary.remainingBalance;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Pratinjau Rekap 1 Bulan',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${summary.transactions.length} Transaksi',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SummaryRow(
              label: 'Total Pemasukan (${summary.remittanceCount}x kiriman)',
              value: CurrencyFormatter.format(summary.totalIncome),
              valueColor: AppTheme.incomeColor,
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'Total Pengeluaran',
              value: CurrencyFormatter.format(summary.totalExpense),
              valueColor: AppTheme.expenseColor,
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1),
            ),
            _SummaryRow(
              label: 'Sisa Saldo Siklus Ini',
              value: CurrencyFormatter.format(balance),
              valueColor:
                  balance < 0 ? AppTheme.expenseColor : colorScheme.onSurface,
              isBold: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final bool isBold;

  const _SummaryRow({
    required this.label,
    required this.value,
    required this.valueColor,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            style: isBold
                ? theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  )
                : theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
          ),
        ),
        Text(
          value,
          style: (isBold
                  ? theme.textTheme.titleMedium
                  : theme.textTheme.titleSmall)
              ?.copyWith(
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class _LastExportedFileBanner extends StatelessWidget {
  final File file;
  final String formatLabel;
  final VoidCallback onOpen;
  final VoidCallback onSaveOrShare;

  const _LastExportedFileBanner({
    required this.file,
    required this.formatLabel,
    required this.onOpen,
    required this.onSaveOrShare,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_rounded,
            color: colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'File $formatLabel Siap',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  p.basename(file.path),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onOpen,
            child: const Text('Buka'),
          ),
          TextButton(
            onPressed: onSaveOrShare,
            child: const Text('Simpan/Share'),
          ),
        ],
      ),
    );
  }
}
