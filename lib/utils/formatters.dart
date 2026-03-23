import 'package:intl/intl.dart';

class AppFormatters {
  static final NumberFormat _eggFormatter = NumberFormat('#,###', 'id_ID');

  static String formatEggs(int count) {
    // Replacing comma with dot just in case, though id_ID should use dot for thousands
    return _eggFormatter.format(count).replaceAll(',', '.');
  }

  static String formatNumber(num value) {
    return _eggFormatter.format(value).replaceAll(',', '.');
  }
}
