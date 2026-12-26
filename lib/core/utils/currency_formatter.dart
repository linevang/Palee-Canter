import 'package:intl/intl.dart';

abstract final class CurrencyFormatter {
  static final NumberFormat _lakFormat = NumberFormat('#,##0', 'en_US');

  static String formatLak(int amount) {
    return '${_lakFormat.format(amount)} ₭';
  }
}
