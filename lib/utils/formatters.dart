import 'package:intl/intl.dart';

/// Central place for currency and date formatting.
class Formatters {
  Formatters._();

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final DateFormat _date = DateFormat('d MMM yyyy');

  static String currency(double value) => _currency.format(value);

  static String date(DateTime value) => _date.format(value);
}
