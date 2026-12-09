import 'package:intl/intl.dart';

String formattedAmount(double value) {
  final format = NumberFormat.currency(locale: 'ru_RU', symbol: '₽', decimalDigits: 0);
  return format.format(value).replaceAll('\u00a0', ' ');
}

String formatRub(double value) => formattedAmount(value);

String formatDate(DateTime date) {
  final format = DateFormat('dd.MM.yyyy');
  return format.format(date);
}
