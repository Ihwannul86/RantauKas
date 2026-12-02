import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../models/user_profile_model.dart';
import '../../../services/profile_service.dart';
import '../providers/profile_providers.dart';
import 'widgets/user_avatar_button.dart';

class EditProfilePage extends ConsumerStatefulWidget {
  final UserProfileModel profile;
  final String email;

  const EditProfilePage({
    super.key,
    required this.profile,
    required this.email,
  });

  @override
  ConsumerState<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends ConsumerState<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  final _imagePicker = ImagePicker();

  CompressedAvatar? _newCompressedAvatar;
  bool _removeExistingAvatar = false;
  bool _isCompressing = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.profile.username);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  bool _hasAnyChange() {
    final nameChanged =
        _usernameController.text.trim() != widget.profile.username.trim();
    final avatarChanged =
        _newCompressedAvatar != null ||
        (_removeExistingAvatar && widget.profile.hasAvatar);
    return nameChanged || avatarChanged;
  }

  Future<void> _showAvatarSourceSheet() async {
    FocusScope.of(context).unfocus();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pilih Foto Profil',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.camera_alt_rounded),
                  ),
                  title: const Text('Ambil dari Kamera'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
                ),
                ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.photo_library_rounded),
                  ),
                  title: const Text('Pilih dari Galeri'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (source == null) return;

    try {
      final XFile? picked = await _imagePicker.pickImage(source: source);
      if (picked == null) return;

      setState(() => _isCompressing = true);
      final compressed = await ref
          .read(profileServiceProvider)
          .compressAvatarFile(File(picked.path));

      if (!mounted) return;
      setState(() {
        _newCompressedAvatar = compressed;
        _removeExistingAvatar = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ProfileFailure
                ? e.message
                : 'Gagal memproses foto profil.',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isCompressing = false);
      }
    }
  }

  Future<void> _handleSave() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (!widget.profile.canEditProfile()) return;

    setState(() => _isSaving = true);
    try {
      await ref.read(userProfileProvider.notifier).updateProfile(
            existing: widget.profile,
            username: _usernameController.text.trim(),
            newAvatarBytes: _newCompressedAvatar?.bytes,
            removeAvatar: _removeExistingAvatar && _newCompressedAvatar == null,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil Anda berhasil diperbarui.'),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canEdit = widget.profile.canEditProfile();
    final remainingDays = widget.profile.remainingCooldownDays();
    final unlockDate = widget.profile.nextEditableAt;

    final hasDisplayedAvatar = _newCompressedAvatar != null ||
        (widget.profile.hasAvatar && !_removeExistingAvatar);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profil'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              _CooldownBanner(
                canEdit: canEdit,
                remainingDays: remainingDays,
                unlockDate: unlockDate,
              ),
              const SizedBox(height: 24),
              Center(
                child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        UserProfileAvatar(
                          profile: widget.profile.copyWith(
                            username: _usernameController.text.trim().isNotEmpty
                                ? _usernameController.text.trim()
                                : widget.profile.username,
                          ),
                          fallbackEmail: widget.email,
                          radius: 48,
                          overrideBytes: _newCompressedAvatar?.bytes,
                          forceInitials:
                              _removeExistingAvatar &&
                              _newCompressedAvatar == null,
                        ),
                        if (_isCompressing)
                          Container(
                            width: 96,
                            height: 96,
                            decoration: const BoxDecoration(
                              color: Colors.black45,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const SizedBox(
                              width: 26,
                              height: 26,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (_newCompressedAvatar != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Ukuran foto terkompresi: ${_newCompressedAvatar!.sizeInKb.toStringAsFixed(0)} KB',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(140, 40),
                          ),
                          onPressed: (!canEdit || _isSaving || _isCompressing)
                              ? null
                              : _showAvatarSourceSheet,
                          icon: const Icon(
                            Icons.camera_alt_outlined,
                            size: 18,
                          ),
                          label: Text(
                            hasDisplayedAvatar ? 'Ganti Foto' : 'Tambah Foto',
                          ),
                        ),
                        if (hasDisplayedAvatar)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: colorScheme.error,
                            ),
                            onPressed: (!canEdit || _isSaving || _isCompressing)
                                ? null
                                : () {
                                    setState(() {
                                      _newCompressedAvatar = null;
                                      _removeExistingAvatar = true;
                                    });
                                  },
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Hapus Foto'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _usernameController,
                enabled: canEdit && !_isSaving,
                maxLength: 40,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Nama / Username',
                  hintText: 'Masukkan nama panggilan atau username (2–40 karakter)',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) {
                    return 'Nama / Username wajib diisi.';
                  }
                  if (text.length < 2) {
                    return 'Nama / Username minimal 2 karakter.';
                  }
                  if (text.length > 40) {
                    return 'Nama / Username maksimal 40 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Alamat Email (Tidak dapat diubah)',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                child: Text(
                  widget.email.isNotEmpty ? widget.email : '-',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: (!canEdit ||
                        _isSaving ||
                        _isCompressing ||
                        !_hasAnyChange())
                    ? null
                    : _handleSave,
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.3),
                      )
                    : Icon(canEdit ? Icons.check_rounded : Icons.lock_outline),
                label: Text(
                  !canEdit
                      ? 'Terkunci ($remainingDays Hari Lagi)'
                      : (_isSaving ? 'Menyimpan...' : 'Simpan Perubahan Profil'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CooldownBanner extends StatelessWidget {
  final bool canEdit;
  final int remainingDays;
  final DateTime? unlockDate;

  const _CooldownBanner({
    required this.canEdit,
    required this.remainingDays,
    required this.unlockDate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (!canEdit && unlockDate != null) {
      final timeStr = DateFormat('HH:mm', 'id_ID').format(unlockDate!);
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.hourglass_top_rounded,
              color: colorScheme.onSecondaryContainer,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Masa Tunggu Edit Profil ($remainingDays Hari Lagi)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Profil hanya dapat diubah 1 minggu sekali. Anda dapat mengubah profil kembali pada ${DateFormatter.formatFull(unlockDate!)} pukul $timeStr.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 20,
            color: colorScheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Perubahan nama dan foto profil dibatasi maksimal 1 kali setiap 7 hari.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
