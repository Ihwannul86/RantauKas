import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CompressedReceipt {
  final Uint8List bytes;

  const CompressedReceipt({required this.bytes});

  int get sizeInBytes => bytes.lengthInBytes;
  double get sizeInKb => sizeInBytes / 1024.0;
}

class ReceiptStorageService {
  static const String bucketName = 'receipts';
  static const int targetMaxBytes = 200 * 1024; // ~200 KB

  final SupabaseClient _client;

  ReceiptStorageService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  /// Mengompres foto struk secara bertahap di perangkat dengan target ~100-200 KB.
  Future<CompressedReceipt> compressReceiptFile(File file) async {
    final sourcePath = file.absolute.path;
    if (!await file.exists()) {
      throw const ReceiptException('File foto struk tidak ditemukan.');
    }

    const attempts = <({int dimension, int quality})>[
      (dimension: 1280, quality: 72),
      (dimension: 1080, quality: 56),
      (dimension: 900, quality: 42),
      (dimension: 768, quality: 30),
    ];

    Uint8List? latestBytes;

    for (final step in attempts) {
      final result = await FlutterImageCompress.compressWithFile(
        sourcePath,
        minWidth: step.dimension,
        minHeight: step.dimension,
        quality: step.quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );

      if (result != null && result.isNotEmpty) {
        latestBytes = result;
        if (result.lengthInBytes <= targetMaxBytes) {
          break;
        }
      }
    }

    if (latestBytes == null || latestBytes.isEmpty) {
      throw const ReceiptException(
        'Gagal mengompres foto struk. Silakan pilih gambar lain.',
      );
    }

    return CompressedReceipt(bytes: latestBytes);
  }

  /// Mengunggah bytes struk terkompresi ke bucket `receipts` pada path `<user_id>/<timestamp>.jpg`.
  Future<String> uploadCompressedReceipt({
    required String userId,
    required Uint8List compressedBytes,
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final storagePath = '$userId/$timestamp.jpg';

    try {
      await _client.storage.from(bucketName).uploadBinary(
            storagePath,
            compressedBytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );

      return _client.storage.from(bucketName).getPublicUrl(storagePath);
    } on StorageException catch (e) {
      throw ReceiptException(
        'Gagal mengunggah foto struk ke penyimpanan: ${e.message}',
      );
    } catch (_) {
      throw const ReceiptException(
        'Gagal mengunggah foto struk. Periksa koneksi internet Anda.',
      );
    }
  }

  /// Menghasilkan URL yang dapat ditampilkan baik pada bucket privat (Signed URL) maupun publik.
  Future<String?> resolveDisplayUrl(
    String? receiptUrlOrPath, {
    int expiresInSeconds = 3600,
  }) async {
    final storagePath = extractStoragePath(receiptUrlOrPath);
    if (storagePath == null) return null;

    try {
      return await _client.storage
          .from(bucketName)
          .createSignedUrl(storagePath, expiresInSeconds);
    } catch (_) {
      return _client.storage.from(bucketName).getPublicUrl(storagePath);
    }
  }

  /// Menghapus objek struk lama dari Supabase Storage jika ada.
  Future<void> deleteReceiptIfExists(String? receiptUrlOrPath) async {
    final storagePath = extractStoragePath(receiptUrlOrPath);
    if (storagePath == null) return;

    try {
      await _client.storage.from(bucketName).remove([storagePath]);
    } catch (_) {
      // Abaikan jika file sudah terhapus agar tidak menghambat transaksi utama.
    }
  }

  /// Mengekstrak `<user_id>/<timestamp>.jpg` dari path langsung maupun URL penuh Supabase Storage.
  static String? extractStoragePath(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    const marker = '/$bucketName/';
    final markerIndex = trimmed.indexOf(marker);
    if (markerIndex != -1) {
      final afterBucket = trimmed.substring(markerIndex + marker.length);
      final queryIndex = afterBucket.indexOf('?');
      final cleanPath = queryIndex != -1
          ? afterBucket.substring(0, queryIndex)
          : afterBucket;
      return Uri.decodeFull(cleanPath);
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null && uri.pathSegments.length >= 2) {
        final len = uri.pathSegments.length;
        return '${uri.pathSegments[len - 2]}/${uri.pathSegments[len - 1]}';
      }
    }

    return trimmed;
  }
}

class ReceiptException implements Exception {
  final String message;
  const ReceiptException(this.message);

  @override
  String toString() => message;
}
