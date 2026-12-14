import 'entities.dart';

/// Строка отчёта по аппарату.
class MachineReport {
  final Machine machine;
  final Period period;
  final int income;
  final int expenses;
  const MachineReport({
    required this.machine,
    required this.period,
    required this.income,
    required this.expenses,
  });

  /// Рентабельность аппарата = доход − привязанные расходы.
  int get profit => income - expenses;
}

class MachineIncomeLine {
  final Machine machine;
  final int income;
  const MachineIncomeLine(this.machine, this.income);
}

class CategoryExpenseLine {
  final String category;
  final int amount;
  const CategoryExpenseLine(this.category, this.amount);
}

/// Сводный отчёт о движении денежных средств.
class SummaryReport {
  final Period period;
  final List<MachineIncomeLine> incomeByMachine;
  final List<CategoryExpenseLine> expenseByCategory;
  const SummaryReport({
    required this.period,
    required this.incomeByMachine,
    required this.expenseByCategory,
  });

  int get totalIncome => incomeByMachine.fold(0, (s, e) => s + e.income);
  int get totalExpense => expenseByCategory.fold(0, (s, e) => s + e.amount);
  int get profit => totalIncome - totalExpense;
}

/// Чистые функции построения отчётов (без доступа к БД — легко тестируются).
/// [ops] должны быть уже отфильтрованы по периоду.
class ReportBuilder {
  static MachineReport machine(
      Machine machine, Period period, List<Operation> ops) {
    var income = 0;
    var expenses = 0;
    for (final o in ops) {
      if (o.machineId != machine.id) continue;
      if (o.type == OpType.income) {
        income += o.amount;
      } else {
        expenses += o.amount;
      }
    }
    return MachineReport(
        machine: machine, period: period, income: income, expenses: expenses);
  }

  static SummaryReport summary({
    required Period period,
    required List<Operation> ops,
    required List<Machine> machines,
    required List<Category> categories,
  }) {
    final incomeByMachine = <int, int>{};
    final expenseByCategory = <int?, int>{};
    for (final o in ops) {
      if (o.type == OpType.income) {
        final id = o.machineId;
        if (id == null) continue;
        incomeByMachine[id] = (incomeByMachine[id] ?? 0) + o.amount;
      } else {
        expenseByCategory[o.categoryId] =
            (expenseByCategory[o.categoryId] ?? 0) + o.amount;
      }
    }

    final machineLines = <MachineIncomeLine>[
      for (final m in machines)
        if (incomeByMachine.containsKey(m.id) || m.isActive)
          MachineIncomeLine(m, incomeByMachine[m.id] ?? 0),
    ]..sort((a, b) => b.income.compareTo(a.income));

    final names = {for (final c in categories) c.id: c.name};
    final categoryLines = <CategoryExpenseLine>[
      for (final e in expenseByCategory.entries)
        CategoryExpenseLine(names[e.key] ?? 'Без категории', e.value),
    ]..sort((a, b) => b.amount.compareTo(a.amount));

    return SummaryReport(
      period: period,
      incomeByMachine: machineLines,
      expenseByCategory: categoryLines,
    );
  }
}
