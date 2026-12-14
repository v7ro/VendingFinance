import 'package:coffee_finance/core/money.dart';
import 'package:flutter_test/flutter_test.dart';

String norm(String s) => s.replaceAll(RegExp(r'\s'), '');

void main() {
  group('parseKopecks', () {
    test('целые рубли', () {
      expect(parseKopecks('123'), 12300);
      expect(parseKopecks('5'), 500);
      expect(parseKopecks('0'), 0);
    });

    test('копейки через запятую и точку', () {
      expect(parseKopecks('123,45'), 12345);
      expect(parseKopecks('123.45'), 12345);
      expect(parseKopecks('123.4'), 12340);
      expect(parseKopecks('0,05'), 5);
    });

    test('пробелы внутри числа игнорируются', () {
      expect(parseKopecks('1 500'), 150000);
      expect(parseKopecks('  42 '), 4200);
    });

    test('отрицательные суммы (возвраты)', () {
      expect(parseKopecks('-5,50'), -550);
      expect(parseKopecks('-0,5'), -50);
    });

    test('некорректный ввод даёт null', () {
      expect(parseKopecks(''), isNull);
      expect(parseKopecks('abc'), isNull);
      expect(parseKopecks('12,345'), isNull);
      expect(parseKopecks('1,2,3'), isNull);
      expect(parseKopecks(','), isNull);
    });
  });

  group('formatKopecks', () {
    test('целые рубли без копеек', () {
      expect(norm(formatKopecks(150000)), '1500₽');
      expect(norm(formatKopecks(0)), '0₽');
    });

    test('с копейками', () {
      expect(norm(formatKopecks(150050)), '1500,50₽');
      expect(norm(formatKopecks(5)), '0,05₽');
    });
  });

  test('kopecksToRub', () {
    expect(kopecksToRub(12345), 123.45);
    expect(kopecksToRub(0), 0.0);
  });
}
