class UserProfileModel {
  static const Duration editCooldown = Duration(days: 7);

  final String userId;
  final String username;
  final String? avatarUrl;
  final String? avatarPath;
  final DateTime? profileUpdatedAt;

  const UserProfileModel({
    required this.userId,
    required this.username,
    this.avatarUrl,
    this.avatarPath,
    this.profileUpdatedAt,
  });

  factory UserProfileModel.fallback({
    required String userId,
    String? email,
    String? metadataUsername,
  }) {
    final fromMeta = metadataUsername?.trim() ?? '';
    final fromEmail = (email != null && email.contains('@'))
        ? email.split('@').first.trim()
        : '';
    final resolvedName = fromMeta.isNotEmpty
        ? fromMeta
        : (fromEmail.isNotEmpty ? fromEmail : 'Pengguna');

    return UserProfileModel(
      userId: userId,
      username: resolvedName,
    );
  }

  bool get hasAvatar =>
      (avatarUrl != null && avatarUrl!.trim().isNotEmpty) ||
      (avatarPath != null && avatarPath!.trim().isNotEmpty);

  /// Menghasilkan inisial 1-2 huruf dari `username`.
  String get initials {
    final parts = username
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'R';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  /// Tanggal & waktu kapan profil dapat diubah kembali (7 hari sejak `profileUpdatedAt`).
  DateTime? get nextEditableAt => profileUpdatedAt?.add(editCooldown);

  /// Bernilai `true` jika `profileUpdatedAt == null` atau sudah lewat 7 hari.
  bool canEditProfile({DateTime? now}) {
    final unlockAt = nextEditableAt;
    if (unlockAt == null) return true;
    final current = now ?? DateTime.now();
    return !current.isBefore(unlockAt);
  }

  /// Sisa hari menuju akhir masa tunggu 7 hari (dibulatkan ke atas, minimal 1 saat masih terkunci).
  int remainingCooldownDays({DateTime? now}) {
    final unlockAt = nextEditableAt;
    if (unlockAt == null) return 0;
    final current = now ?? DateTime.now();
    if (!current.isBefore(unlockAt)) return 0;

    final remainingMinutes = unlockAt.difference(current).inMinutes;
    final days = (remainingMinutes / (60.0 * 24.0)).ceil();
    return days.clamp(1, 7);
  }

  /// Membersihkan username untuk nama file laporan (tanpa spasi atau karakter khusus).
  static String sanitizeForFilename(String rawUsername) {
    final cleaned = rawUsername.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    if (cleaned.isEmpty) return 'Pengguna';
    return cleaned.length > 24 ? cleaned.substring(0, 24) : cleaned;
  }

  factory UserProfileModel.fromJson(Map<String, dynamic> json) {
    final rawUrl = json['avatar_url'] as String?;
    final rawPath = json['avatar_path'] as String?;
    final rawUpdated = json['profile_updated_at']?.toString();

    return UserProfileModel(
      userId: json['user_id']?.toString() ?? '',
      username: (json['username']?.toString().trim().isNotEmpty ?? false)
          ? json['username'].toString().trim()
          : 'Pengguna',
      avatarUrl: (rawUrl != null && rawUrl.trim().isNotEmpty)
          ? rawUrl.trim()
          : null,
      avatarPath: (rawPath != null && rawPath.trim().isNotEmpty)
          ? rawPath.trim()
          : null,
      profileUpdatedAt:
          rawUpdated != null ? DateTime.tryParse(rawUpdated)?.toLocal() : null,
    );
  }

  UserProfileModel copyWith({
    String? userId,
    String? username,
    String? avatarUrl,
    bool clearAvatar = false,
    String? avatarPath,
    DateTime? profileUpdatedAt,
  }) {
    return UserProfileModel(
      userId: userId ?? this.userId,
      username: username ?? this.username,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      avatarPath: clearAvatar ? null : (avatarPath ?? this.avatarPath),
      profileUpdatedAt: profileUpdatedAt ?? this.profileUpdatedAt,
    );
  }
}
