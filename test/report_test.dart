import 'package:coffee_finance/domain/entities.dart';
import 'package:coffee_finance/domain/report.dart';
import 'package:flutter_test/flutter_test.dart';

final _day = DateTime(2026, 12, 10, 12);

Operation income(int machineId, int amount) => Operation(
      type: OpType.income,
      amount: amount,
      date: _day,
      machineId: machineId,
      source: OpSource.bank,
      externalId: 'ext-$machineId-$amount-${amount.hashCode}',
    );

Operation expense(int categoryId, int amount, {int? machineId}) => Operation(
      type: OpType.expense,
      amount: amount,
      date: _day,
      machineId: machineId,
      categoryId: categoryId,
      source: OpSource.manual,
    );

void main() {
  const m1 = Machine(id: 1, name: 'Аппарат 1', address: 'Адрес 1');
  const m2 = Machine(id: 2, name: 'Аппарат 2', address: 'Адрес 2', isActive: false);
  const m3 = Machine(id: 3, name: 'Аппарат 3', address: 'Адрес 3', isActive: false);
  const cats = [
    Category(id: 1, name: 'Аренда'),
    Category(id: 2, name: 'Налоги'),
  ];
  final period = Period.currentMonth(_day);

  group('Period', () {
    test('текущий и прошлый месяц', () {
      final cur = Period.currentMonth(DateTime(2026, 12, 14));
      expect(cur.start, DateTime(2026, 12, 1));
      expect(cur.endExclusive, DateTime(2027, 1, 1));

      final prev = Period.previousMonth(DateTime(2026, 1, 15));
      expect(prev.start, DateTime(2025, 12, 1));
      expect(prev.endExclusive, DateTime(2026, 1, 1));
    });

    test('произвольный диапазон включает последний день целиком', () {
      final p = Period.custom(DateTime(2026, 12, 1), DateTime(2026, 12, 31));
      expect(p.contains(DateTime(2026, 12, 31, 23, 59)), isTrue);
      expect(p.contains(DateTime(2027, 1, 1)), isFalse);
      expect(p.contains(DateTime(2026, 11, 30, 23, 59)), isFalse);
    });
  });

  group('ReportBuilder.machine', () {
    test('доход, привязанные расходы и рентабельность', () {
      final ops = [
        income(1, 100000),
        income(1, 50000),
        income(1, -10000), // возврат
        expense(1, 30000, machineId: 1),
        expense(2, 20000), // общий расход — не входит
        income(2, 999999), // другой аппарат
      ];
      final r = ReportBuilder.machine(m1, period, ops);
      expect(r.income, 140000);
      expect(r.expenses, 30000);
      expect(r.profit, 110000);
    });

    test('без операций — нули', () {
      final r = ReportBuilder.machine(m1, period, const []);
      expect(r.income, 0);
      expect(r.expenses, 0);
      expect(r.profit, 0);
    });
  });

  group('ReportBuilder.summary', () {
    final ops = [
      income(1, 100000),
      income(2, 40000),
      expense(1, 30000, machineId: 1),
      expense(2, 20000),
      expense(99, 5000), // категории нет в справочнике
    ];
    final r = ReportBuilder.summary(
      period: period,
      ops: ops,
      machines: const [m1, m2, m3],
      categories: cats,
    );

    test('итоги совпадают с суммой строк', () {
      expect(r.totalIncome, 140000);
      expect(r.totalExpense, 55000);
      expect(r.profit, 85000);
      expect(r.totalIncome,
          r.incomeByMachine.fold<int>(0, (s, l) => s + l.income));
      expect(r.totalExpense,
          r.expenseByCategory.fold<int>(0, (s, l) => s + l.amount));
    });

    test('неактивный аппарат без доходов не попадает в отчёт', () {
      final ids = r.incomeByMachine.map((l) => l.machine.id).toList();
      expect(ids, containsAll([1, 2]));
      expect(ids, isNot(contains(3)));
    });

    test('неактивный аппарат с доходами остаётся (история)', () {
      expect(r.incomeByMachine.any((l) => l.machine.id == 2 && l.income == 40000),
          isTrue);
    });

    test('расходы по категориям отсортированы по убыванию', () {
      expect(r.expenseByCategory.map((l) => l.category).toList(),
          ['Аренда', 'Налоги', 'Без категории']);
    });
  });
}
