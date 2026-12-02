import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../../models/user_profile_model.dart';
import '../../providers/profile_providers.dart';

class UserProfileAvatar extends ConsumerWidget {
  final UserProfileModel? profile;
  final String? fallbackEmail;
  final double radius;
  final Uint8List? overrideBytes;
  final bool forceInitials;

  const UserProfileAvatar({
    super.key,
    required this.profile,
    this.fallbackEmail,
    this.radius = 20,
    this.overrideBytes,
    this.forceInitials = false,
  });

  String _computeInitials() {
    if (profile != null) {
      return profile!.initials;
    }
    final email = fallbackEmail?.trim() ?? '';
    if (email.isNotEmpty) {
      return email[0].toUpperCase();
    }
    return 'R';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final diameter = radius * 2;
    final initials = _computeInitials();

    Widget buildFallback() {
      return Container(
        width: diameter,
        height: diameter,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          shape: BoxShape.circle,
        ),
        child: Text(
          initials,
          style: TextStyle(
            fontSize: radius * 0.78,
            fontWeight: FontWeight.w800,
            color: colorScheme.onPrimaryContainer,
          ),
        ),
      );
    }

    if (overrideBytes != null) {
      return ClipOval(
        child: Image.memory(
          overrideBytes!,
          width: diameter,
          height: diameter,
          fit: BoxFit.cover,
        ),
      );
    }

    if (forceInitials || profile == null || !profile!.hasAvatar) {
      return buildFallback();
    }

    final cacheKey = profile!.avatarPath ?? profile!.avatarUrl ?? '';
    final avatarUrlAsync = ref.watch(avatarDisplayUrlProvider(cacheKey));

    return avatarUrlAsync.when(
      loading: buildFallback,
      error: (_, _) => buildFallback(),
      data: (url) {
        if (url == null || url.isEmpty) {
          return buildFallback();
        }
        return ClipOval(
          child: Image.network(
            url,
            width: diameter,
            height: diameter,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => buildFallback(),
          ),
        );
      },
    );
  }
}

/// Tombol ikon avatar read-only untuk AppBar halaman Beranda, Riwayat, dan Laporan.
/// Saat diketuk hanya menampilkan informasi profil ringkas tanpa tombol edit.
class ReadOnlyProfileAppBarAvatar extends ConsumerWidget {
  const ReadOnlyProfileAppBarAvatar({super.key});

  void _showReadOnlyProfileDialog(
    BuildContext context, {
    required UserProfileModel? profile,
    required String email,
  }) {
    final displayName = profile?.username ??
        (email.contains('@') ? email.split('@').first : 'Pengguna');

    showDialog<void>(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        final colorScheme = theme.colorScheme;

        return AlertDialog(
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              UserProfileAvatar(
                profile: profile,
                fallbackEmail: email,
                radius: 36,
              ),
              const SizedBox(height: 14),
              Text(
                displayName,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                email.isNotEmpty ? email : '-',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Tutup'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final profile = ref.watch(userProfileProvider).asData?.value;
    final email = user?.email ?? '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => _showReadOnlyProfileDialog(
          context,
          profile: profile,
          email: email,
        ),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: UserProfileAvatar(
            profile: profile,
            fallbackEmail: email,
            radius: 17,
          ),
        ),
      ),
    );
  }
}
