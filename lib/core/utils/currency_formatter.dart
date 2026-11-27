import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _rupiahFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static final NumberFormat _thousandFormat = NumberFormat.decimalPattern(
    'id_ID',
  );

  /// Mengubah angka nominal menjadi format Rupiah Indonesia, contoh: `Rp 150.000`.
  static String format(num amount) {
    return _rupiahFormat.format(amount);
  }

  /// Mengubah angka nominal menjadi format ribuan tanpa simbol, contoh: `150.000`.
  static String formatPlain(num amount) {
    return _thousandFormat.format(amount);
  }

  /// Mengambil nilai bulat dari teks input berformat ribuan.
  static int parseDigits(String text) {
    final digitsOnly = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return 0;
    return int.tryParse(digitsOnly) ?? 0;
  }
}

/// Formatter otomatis pemisah titik ribuan saat pengguna mengetik nominal.
class RupiahInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }

    final digitsOnly = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final number = int.tryParse(digitsOnly);
    if (number == null) {
      return oldValue;
    }

    final formatted = CurrencyFormatter.formatPlain(number);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
