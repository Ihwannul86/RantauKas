import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/date_formatter.dart';
import '../models/user_profile_model.dart';

class CompressedAvatar {
  final Uint8List bytes;

  const CompressedAvatar({required this.bytes});

  int get sizeInBytes => bytes.lengthInBytes;
  double get sizeInKb => sizeInBytes / 1024.0;
}

class ProfileService {
  static const String tableName = 'profiles';
  static const String avatarBucket = 'avatars';
  static const int targetMaxAvatarBytes = 50 * 1024; // < 50 KB

  final SupabaseClient _client;

  ProfileService({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  User _requireUser() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const ProfileFailure(
        'Sesi login berakhir. Silakan masuk kembali.',
      );
    }
    return user;
  }

  /// Memuat profil pengguna dari tabel `public.profiles`.
  Future<UserProfileModel> fetchProfile() async {
    final user = _requireUser();

    try {
      final row = await _client
          .from(tableName)
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      if (row != null) {
        return UserProfileModel.fromJson(row);
      }

      // Fallback aman apabila baris belum terbentuk oleh trigger
      final fallback = UserProfileModel.fallback(
        userId: user.id,
        email: user.email,
        metadataUsername: user.userMetadata?['username']?.toString(),
      );

      try {
        final inserted = await _client
            .from(tableName)
            .insert({
              'user_id': user.id,
              'username': fallback.username,
            })
            .select()
            .single();
        return UserProfileModel.fromJson(inserted);
      } catch (_) {
        return fallback;
      }
    } catch (e) {
      throw ProfileFailure(_mapError(e));
    }
  }

  /// Mengompres foto profil di perangkat (maks ~256x256 px, target < 50 KB).
  Future<CompressedAvatar> compressAvatarFile(File file) async {
    if (!await file.exists()) {
      throw const ProfileFailure('File gambar tidak ditemukan.');
    }

    const attempts = <({int dimension, int quality})>[
      (dimension: 256, quality: 78),
      (dimension: 256, quality: 58),
      (dimension: 224, quality: 42),
      (dimension: 192, quality: 30),
    ];

    Uint8List? latestBytes;

    for (final step in attempts) {
      final result = await FlutterImageCompress.compressWithFile(
        file.absolute.path,
        minWidth: step.dimension,
        minHeight: step.dimension,
        quality: step.quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );

      if (result != null && result.isNotEmpty) {
        latestBytes = result;
        if (result.lengthInBytes < targetMaxAvatarBytes) {
          break;
        }
      }
    }

    if (latestBytes == null || latestBytes.isEmpty) {
      throw const ProfileFailure(
        'Gagal mengompres foto profil. Silakan pilih gambar lain.',
      );
    }

    return CompressedAvatar(bytes: latestBytes);
  }

  /// Menghasilkan URL tampilan foto profil yang mendukung bucket publik maupun privat.
  Future<String?> resolveAvatarDisplayUrl(UserProfileModel profile) async {
    final path = profile.avatarPath?.trim();
    if (path != null && path.isNotEmpty) {
      try {
        return await _client.storage
            .from(avatarBucket)
            .createSignedUrl(path, 60 * 60 * 24);
      } catch (_) {
        return profile.avatarUrl ??
            _client.storage.from(avatarBucket).getPublicUrl(path);
      }
    }

    final url = profile.avatarUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return url;
    }
    return null;
  }

  /// Memperbarui profil pengguna (`username`, unggah/ganti/hapus foto profil di bucket `avatars`,
  /// serta menghapus `avatar_path` lama agar tidak menyisakan file sampah).
  Future<UserProfileModel> updateProfile({
    required UserProfileModel existing,
    required String username,
    Uint8List? newAvatarBytes,
    bool removeAvatar = false,
  }) async {
    final user = _requireUser();
    final trimmedUsername = username.trim();

    if (trimmedUsername.length < 2 || trimmedUsername.length > 40) {
      throw const ProfileFailure(
        'Nama / Username harus terdiri dari 2 hingga 40 karakter.',
      );
    }

    if (!existing.canEditProfile()) {
      final unlockDate = existing.nextEditableAt!;
      final daysLeft = existing.remainingCooldownDays();
      throw ProfileFailure(
        'Profil baru saja diperbarui. Anda dapat mengubahnya kembali dalam '
        '$daysLeft hari (${DateFormatter.formatShort(unlockDate)}).',
      );
    }

    final oldAvatarPath = existing.avatarPath?.trim();
    String? uploadedNewPath;
    String? resolvedAvatarUrl = existing.avatarUrl;
    String? resolvedAvatarPath = existing.avatarPath;

    try {
      if (newAvatarBytes != null) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        uploadedNewPath = '${user.id}/avatar_$timestamp.jpg';

        await _client.storage.from(avatarBucket).uploadBinary(
              uploadedNewPath,
              newAvatarBytes,
              fileOptions: const FileOptions(
                contentType: 'image/jpeg',
                upsert: false,
              ),
            );

        resolvedAvatarPath = uploadedNewPath;
        resolvedAvatarUrl =
            _client.storage.from(avatarBucket).getPublicUrl(uploadedNewPath);
      } else if (removeAvatar) {
        resolvedAvatarPath = null;
        resolvedAvatarUrl = null;
      }

      final updatePayload = <String, dynamic>{
        'username': trimmedUsername,
        'avatar_url': resolvedAvatarUrl,
        'avatar_path': resolvedAvatarPath,
        'profile_updated_at': DateTime.now().toUtc().toIso8601String(),
      };

      final updatedRow = await _client
          .from(tableName)
          .update(updatePayload)
          .eq('user_id', user.id)
          .select()
          .single();

      // Hapus file avatar lama setelah update database berhasil
      final shouldRemoveOldFile = oldAvatarPath != null &&
          oldAvatarPath.isNotEmpty &&
          (removeAvatar ||
              (uploadedNewPath != null && uploadedNewPath != oldAvatarPath));

      if (shouldRemoveOldFile) {
        try {
          await _client.storage.from(avatarBucket).remove([oldAvatarPath]);
        } catch (_) {
          // Abaikan bila file lama sudah tidak ada di bucket.
        }
      }

      return UserProfileModel.fromJson(updatedRow);
    } catch (e) {
      // Bersihkan file baru jika gagal menyimpan ke tabel profiles (misal tertolak trigger cooldown)
      if (uploadedNewPath != null) {
        try {
          await _client.storage.from(avatarBucket).remove([uploadedNewPath]);
        } catch (_) {}
      }
      throw ProfileFailure(_mapError(e));
    }
  }

  static String _mapError(Object error) {
    if (error is ProfileFailure) return error.message;
    if (error is PostgrestException) {
      final lower = error.message.toLowerCase();
      if (lower.contains('7') ||
          lower.contains('cooldown') ||
          lower.contains('minggu') ||
          lower.contains('hari') ||
          lower.contains('week')) {
        return 'Perubahan profil dibatasi maksimal 1 kali setiap 7 hari (${error.message}).';
      }
      if (lower.contains('unique') || lower.contains('duplicate')) {
        return 'Username tersebut sudah digunakan pengguna lain. Silakan pilih username berbeda.';
      }
      return 'Gagal memperbarui profil: ${error.message}';
    }
    if (error is StorageException) {
      return 'Gagal memproses foto profil di penyimpanan: ${error.message}';
    }
    final raw = error.toString().toLowerCase();
    if (raw.contains('socketexception') || raw.contains('failed host lookup')) {
      return 'Koneksi internet terputus. Periksa jaringan Anda lalu coba lagi.';
    }
    return 'Terjadi kesalahan saat memuat atau menyimpan profil.';
  }
}

class ProfileFailure implements Exception {
  final String message;
  const ProfileFailure(this.message);

  @override
  String toString() => message;
}
