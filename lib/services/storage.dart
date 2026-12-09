import '../models/machine.dart';
import '../models/transaction.dart';

/// Простейшее in-memory хранилище с демо-данными.
/// На следующем шаге заменяется на SQLite (sqflite) без изменения остальных экранов.
class Storage {
  Storage._();
  static final Storage instance = Storage._();

  final List<Machine> _machines = [];
  final List<Transaction> _transactions = [];
  int _machineSeq = 0;
  int _txSeq = 0;

  void seedDemoData() {
    if (_machines.isNotEmpty) return;
    final m1 = addMachine('Аппарат №1', 'Университет');
    final m2 = addMachine('Аппарат №2', 'ТЦ «Арена»');
    addMachine('Аппарат №3', 'Офисное здание');

    final today = DateTime.now();
    addTransaction(TxType.income, m1.id, 'Выручка с аппарата', 5000, today, 'Смена 1');
    addTransaction(TxType.income, m2.id, 'Выручка с аппарата', 4200, today, '');
    addTransaction(TxType.expense, m1.id, 'Кофейные зёрна', 1500, today, '');
    addTransaction(TxType.expense, m2.id, 'Стаканчики', 700, today, '');
  }

  Machine addMachine(String name, String location) {
    final machine = Machine(id: ++_machineSeq, name: name, location: location);
    _machines.add(machine);
    return machine;
  }

  void updateMachineStatus(int id, String status) {
    for (var i = 0; i < _machines.length; i++) {
      if (_machines[i].id == id) {
        final m = _machines[i];
        _machines[i] = Machine(id: m.id, name: m.name, location: m.location, status: status);
      }
    }
  }

  List<Machine> get machines => List.unmodifiable(_machines);

  void addTransaction(TxType type, int machineId, String category, double amount,
      DateTime date, String note) {
    _transactions.add(Transaction(
      id: ++_txSeq,
      type: type,
      machineId: machineId,
      category: category,
      amount: amount,
      date: date,
      note: note,
    ));
  }

  List<Transaction> get transactions {
    final list = List<Transaction>.from(_transactions)
      ..sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  double totalIncome() => _transactions
      .where((t) => t.type == TxType.income)
      .fold(0, (s, t) => s + t.amount);

  double totalExpense() => _transactions
      .where((t) => t.type == TxType.expense)
      .fold(0, (s, t) => s + t.amount);

  double totalProfit() => totalIncome() - totalExpense();

  double machineIncome(int machineId) => _transactions
      .where((t) => t.type == TxType.income && t.machineId == machineId)
      .fold(0, (s, t) => s + t.amount);

  double machineExpense(int machineId) => _transactions
      .where((t) => t.type == TxType.expense && t.machineId == machineId)
      .fold(0, (s, t) => s + t.amount);

  /// Расходы, сгруппированные по категориям (для круговой диаграммы).
  Map<String, double> expensesByCategory() {
    final map = <String, double>{};
    for (final t in _transactions) {
      if (t.type != TxType.expense) continue;
      map[t.category] = (map[t.category] ?? 0) + t.amount;
    }
    return map;
  }
}
