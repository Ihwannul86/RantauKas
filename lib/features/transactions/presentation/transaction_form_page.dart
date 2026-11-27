import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/transaction_categories.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../models/transaction_model.dart';
import '../../../services/receipt_storage_service.dart';
import '../providers/transaction_providers.dart';
import 'widgets/receipt_preview_dialog.dart';

class TransactionFormPage extends ConsumerStatefulWidget {
  final TransactionModel? existing;

  const TransactionFormPage({super.key, this.existing});

  bool get isEditing => existing != null;

  @override
  ConsumerState<TransactionFormPage> createState() =>
      _TransactionFormPageState();
}

class _TransactionFormPageState extends ConsumerState<TransactionFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _imagePicker = ImagePicker();

  late TransactionType _selectedType;
  late String _selectedCategory;
  late DateTime _selectedDate;

  CompressedReceipt? _newCompressedReceipt;
  bool _removeExistingReceipt = false;
  bool _isCompressingReceipt = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final tx = widget.existing;
    if (tx != null) {
      _selectedType = tx.type;
      _selectedCategory = tx.category;
      _selectedDate = tx.transactionDate;
      _amountController.text = CurrencyFormatter.formatPlain(tx.amount);
      _noteController.text = tx.note ?? '';
    } else {
      _selectedType = TransactionType.expense;
      _selectedCategory = TransactionCategories.expenseCategories.first.name;
      _selectedDate = DateTime.now();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _onTypeChanged(TransactionType newType) {
    if (_selectedType == newType) return;
    final availableCategories = TransactionCategories.byType(newType);
    setState(() {
      _selectedType = newType;
      _selectedCategory = availableCategories.first.name;
    });
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2, 12, 31),
      helpText: 'Pilih Tanggal Transaksi',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _showReceiptSourcePicker() async {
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
                  'Lampirkan Foto Struk',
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
                  subtitle: const Text('Foto langsung struk belanja atau bukti transfer'),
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
                  subtitle: const Text('Gunakan gambar struk yang sudah tersimpan di HP'),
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
    await _pickAndCompressReceipt(source);
  }

  Future<void> _pickAndCompressReceipt(ImageSource source) async {
    try {
      final XFile? pickedFile = await _imagePicker.pickImage(source: source);
      if (pickedFile == null) return;

      setState(() => _isCompressingReceipt = true);

      final compressed = await ref
          .read(receiptStorageServiceProvider)
          .compressReceiptFile(File(pickedFile.path));

      if (!mounted) return;
      setState(() {
        _newCompressedReceipt = compressed;
        _removeExistingReceipt = false;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ReceiptException
                ? e.message
                : 'Gagal mengambil atau mengompres foto struk.',
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isCompressingReceipt = false);
      }
    }
  }

  Future<void> _confirmAndDelete() async {
    final existing = widget.existing;
    if (existing == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Transaksi?'),
        content: Text(
          'Transaksi "${existing.category}" sebesar '
          '${CurrencyFormatter.format(existing.amount)} akan dihapus permanen'
          '${existing.hasReceipt ? ' beserta foto struknya' : ''}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
              minimumSize: const Size(88, 42),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      await ref.read(transactionsProvider.notifier).removeTransaction(existing);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transaksi berhasil dihapus.')),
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

  Future<void> _handleSave() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final parsedAmount = CurrencyFormatter.parseDigits(_amountController.text);
    if (parsedAmount <= 0) return;

    setState(() => _isSaving = true);
    try {
      final notifier = ref.read(transactionsProvider.notifier);
      final noteText = _noteController.text.trim();

      if (widget.isEditing) {
        await notifier.editTransaction(
          existing: widget.existing!,
          type: _selectedType,
          category: _selectedCategory,
          amount: parsedAmount,
          transactionDate: _selectedDate,
          note: noteText.isEmpty ? null : noteText,
          newCompressedReceiptBytes: _newCompressedReceipt?.bytes,
          removeExistingReceipt: _removeExistingReceipt,
        );
      } else {
        await notifier.addTransaction(
          type: _selectedType,
          category: _selectedCategory,
          amount: parsedAmount,
          transactionDate: _selectedDate,
          note: noteText.isEmpty ? null : noteText,
          compressedReceiptBytes: _newCompressedReceipt?.bytes,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isEditing
                ? 'Perubahan transaksi berhasil disimpan.'
                : '${_selectedType.label} ${CurrencyFormatter.format(parsedAmount)} berhasil dicatat.',
          ),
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
    final categories = TransactionCategories.byType(_selectedType);
    final hasExistingReceipt =
        (widget.existing?.hasReceipt ?? false) && !_removeExistingReceipt;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isEditing ? 'Edit Transaksi' : 'Tambah Transaksi',
        ),
        actions: [
          if (widget.isEditing)
            IconButton(
              tooltip: 'Hapus Transaksi',
              onPressed: _isSaving ? null : _confirmAndDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                color: colorScheme.error,
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment<TransactionType>(
                    value: TransactionType.expense,
                    icon: Icon(Icons.arrow_upward_rounded),
                    label: Text('Pengeluaran'),
                  ),
                  ButtonSegment<TransactionType>(
                    value: TransactionType.income,
                    icon: Icon(Icons.arrow_downward_rounded),
                    label: Text('Pemasukan'),
                  ),
                ],
                selected: {_selectedType},
                onSelectionChanged: _isSaving
                    ? null
                    : (selection) => _onTypeChanged(selection.first),
              ),
              const SizedBox(height: 22),
              Text(
                'Nominal (${_selectedType.label})',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  RupiahInputFormatter(),
                ],
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: _selectedType == TransactionType.income
                      ? AppTheme.incomeColor
                      : AppTheme.expenseColor,
                ),
                decoration: const InputDecoration(
                  prefixText: 'Rp ',
                  hintText: '0',
                ),
                validator: (value) {
                  final digits = CurrencyFormatter.parseDigits(value ?? '');
                  if (digits <= 0) {
                    return 'Masukkan nominal lebih dari Rp 0.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 22),
              Text(
                'Kategori',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories.map((cat) {
                  final isSelected = _selectedCategory == cat.name;
                  return ChoiceChip(
                    selected: isSelected,
                    showCheckmark: false,
                    avatar: Icon(
                      cat.icon,
                      size: 18,
                      color: isSelected ? colorScheme.onPrimaryContainer : cat.color,
                    ),
                    label: Text(cat.name),
                    selectedColor: colorScheme.primaryContainer,
                    labelStyle: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurface,
                    ),
                    onSelected: _isSaving
                        ? null
                        : (_) => setState(() => _selectedCategory = cat.name),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              Text(
                'Tanggal Transaksi',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _isSaving ? null : _pickDate,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.calendar_today_rounded),
                    suffixIcon: Icon(Icons.arrow_drop_down_rounded),
                  ),
                  child: Text(
                    DateFormatter.formatFull(_selectedDate),
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Catatan (Opsional)',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: _selectedType == TransactionType.income
                      ? 'Contoh: Kiriman bulanan dari Ayah & Ibu'
                      : 'Contoh: Makan siang warteg + air mineral',
                  prefixIcon: const Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Text(
                    'Foto Struk / Bukti (Opsional)',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  if (_newCompressedReceipt != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${_newCompressedReceipt!.sizeInKb.toStringAsFixed(0)} KB',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _buildReceiptAttachmentCard(
                context: context,
                hasExistingReceipt: hasExistingReceipt,
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed:
                    (_isSaving || _isCompressingReceipt) ? null : _handleSave,
                icon: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.3),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(
                  _isSaving
                      ? 'Menyimpan...'
                      : (widget.isEditing
                          ? 'Simpan Perubahan'
                          : 'Simpan Transaksi'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReceiptAttachmentCard({
    required BuildContext context,
    required bool hasExistingReceipt,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_isCompressingReceipt) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.4),
              ),
              const SizedBox(width: 12),
              Text(
                'Mengompres foto struk...',
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      );
    }

    if (_newCompressedReceipt != null) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 190,
              child: Image.memory(
                _newCompressedReceipt!.bytes,
                fit: BoxFit.cover,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_rounded,
                    size: 18,
                    color: AppTheme.incomeColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Struk siap diunggah (${_newCompressedReceipt!.sizeInKb.toStringAsFixed(0)} KB)',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: _isSaving ? null : _showReceiptSourcePicker,
                    child: const Text('Ganti'),
                  ),
                  IconButton(
                    tooltip: 'Hapus lampiran struk',
                    onPressed: _isSaving
                        ? null
                        : () {
                            setState(() {
                              _newCompressedReceipt = null;
                              if (widget.existing?.hasReceipt ?? false) {
                                _removeExistingReceipt = true;
                              }
                            });
                          },
                    icon: Icon(
                      Icons.close_rounded,
                      color: colorScheme.error,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (hasExistingReceipt) {
      final existingUrl = widget.existing!.receiptUrl!;
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Foto struk tersimpan',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Ketuk Lihat untuk membuka atau Ganti untuk memperbarui.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () {
                  ReceiptPreviewDialog.show(
                    context,
                    receiptUrl: existingUrl,
                    title: 'Struk ${widget.existing!.category}',
                  );
                },
                child: const Text('Lihat'),
              ),
              TextButton(
                onPressed: _isSaving ? null : _showReceiptSourcePicker,
                child: const Text('Ganti'),
              ),
              IconButton(
                tooltip: 'Hapus struk',
                onPressed: _isSaving
                    ? null
                    : () => setState(() => _removeExistingReceipt = true),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: colorScheme.error,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return OutlinedButton.icon(
      onPressed: _isSaving ? null : _showReceiptSourcePicker,
      icon: const Icon(Icons.add_a_photo_outlined),
      label: const Text('Tambah Foto Struk (Kamera / Galeri)'),
    );
  }
}
