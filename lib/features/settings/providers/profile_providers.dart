import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../models/user_profile_model.dart';

class UserProfileNotifier extends AsyncNotifier<UserProfileModel?> {
  @override
  Future<UserProfileModel?> build() async {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return null;
    }
    return ref.read(profileServiceProvider).fetchProfile();
  }

  Future<void> refresh() async {
    final user = ref.read(currentUserProvider);
    if (user == null) {
      state = const AsyncData(null);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(profileServiceProvider).fetchProfile(),
    );
  }

  Future<UserProfileModel> updateProfile({
    required UserProfileModel existing,
    required String username,
    Uint8List? newAvatarBytes,
    bool removeAvatar = false,
  }) async {
    final saved = await ref.read(profileServiceProvider).updateProfile(
          existing: existing,
          username: username,
          newAvatarBytes: newAvatarBytes,
          removeAvatar: removeAvatar,
        );
    state = AsyncData(saved);
    return saved;
  }
}

final userProfileProvider =
    AsyncNotifierProvider<UserProfileNotifier, UserProfileModel?>(
  UserProfileNotifier.new,
);

/// Menghasilkan URL tampilan avatar berdasarkan `avatarPath` / `avatarUrl` unik (bebas masalah cache).
final avatarDisplayUrlProvider =
    FutureProvider.autoDispose.family<String?, String>((ref, cacheKey) async {
  final profile = ref.watch(userProfileProvider).asData?.value;
  if (profile == null || !profile.hasAvatar) return null;
  return ref.read(profileServiceProvider).resolveAvatarDisplayUrl(profile);
});
