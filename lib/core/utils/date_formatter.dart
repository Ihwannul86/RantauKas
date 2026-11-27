import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  /// Contoh: `27 Nov 2026`
  static String formatShort(DateTime date) {
    return DateFormat('d MMM yyyy', 'id_ID').format(date);
  }

  /// Contoh: `Jumat, 27 November 2026`
  static String formatFull(DateTime date) {
    return DateFormat('EEEE, d MMMM yyyy', 'id_ID').format(date);
  }

  /// Format ISO kolom `date` PostgreSQL: `2026-11-27`
  static String toDbDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static DateTime fromDbDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) {
      return DateTime.now();
    }
    return DateTime(parsed.year, parsed.month, parsed.day);
  }
}
