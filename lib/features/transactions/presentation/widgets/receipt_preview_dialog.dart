import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/transaction_providers.dart';

class ReceiptPreviewDialog extends ConsumerWidget {
  final String receiptUrl;
  final String title;

  const ReceiptPreviewDialog({
    super.key,
    required this.receiptUrl,
    this.title = 'Foto Struk Transaksi',
  });

  static Future<void> show(
    BuildContext context, {
    required String receiptUrl,
    String title = 'Foto Struk Transaksi',
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ReceiptPreviewDialog(
          receiptUrl: receiptUrl,
          title: title,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resolvedUrlAsync = ref.watch(receiptDisplayUrlProvider(receiptUrl));
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          title,
          style: const TextStyle(color: Colors.white, fontSize: 18),
        ),
      ),
      body: SafeArea(
        child: resolvedUrlAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
          error: (_, _) => _buildError(colorScheme),
          data: (url) {
            if (url == null || url.isEmpty) {
              return _buildError(colorScheme);
            }
            return Column(
              children: [
                Expanded(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.5,
                    child: Center(
                      child: Image.network(
                        url,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          );
                        },
                        errorBuilder: (_, _, _) => _buildError(colorScheme),
                      ),
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Text(
                    'Cubit layar untuk memperbesar atau memperkecil foto struk.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildError(ColorScheme colorScheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.broken_image_outlined,
              size: 52,
              color: colorScheme.error,
            ),
            const SizedBox(height: 12),
            const Text(
              'Gagal memuat foto struk. Pastikan koneksi internet aktif dan kebijakan Storage sudah sesuai.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
          ],
        ),
      ),
    );
  }
}
