import 'package:intl/intl.dart';

class CurrencyFormatter {
  static final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'en_PH',
    symbol: '₱',
    decimalDigits: 2,
  );

  static String format(num amount) {
    return _currencyFormat.format(amount);
  }

  static String formatKg(num kg) {
    if (kg % 1 == 0) {
      return '${kg.toInt()} kg';
    }
    return '${kg.toStringAsFixed(1)} kg';
  }

  static String formatSacks(num kg) {
    final sacks = kg / 25.0;
    return '${sacks.toStringAsFixed(1)} sacks equivalent';
  }
}
