import 'package:intl/intl.dart';

/// Разбор суммы из текста («123», «123,45», «123.4») в копейки.
/// Возвращает null, если строка не является корректной суммой.
int? parseKopecks(String input) {
  final s = input.trim().replaceAll(' ', '').replaceAll(',', '.');
  if (s.isEmpty) return null;
  final m = RegExp(r'^(-?\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) return null;
  final rub = int.parse(m.group(1)!);
  final frac = (m.group(2) ?? '').padRight(2, '0');
  final kop = frac.isEmpty ? 0 : int.parse(frac);
  final neg = s.startsWith('-');
  return neg ? rub * 100 - kop : rub * 100 + kop;
}

/// Копейки → «1 234,50 ₽» (копейки скрываются, если их нет).
String formatKopecks(int kopecks) {
  final hasFraction = kopecks % 100 != 0;
  final f = NumberFormat.currency(
    locale: 'ru_RU',
    symbol: '₽',
    decimalDigits: hasFraction ? 2 : 0,
  );
  return f.format(kopecks / 100).replaceAll('\u00a0', ' ');
}

/// Копейки → число для экспорта (рубли с дробной частью).
double kopecksToRub(int kopecks) => kopecks / 100.0;

String formatDate(DateTime d) => DateFormat('dd.MM.yyyy').format(d);
String formatDateTime(DateTime d) => DateFormat('dd.MM.yyyy HH:mm').format(d);
