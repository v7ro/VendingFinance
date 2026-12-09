enum TxType { income, expense }

class Transaction {
  final int id;
  final TxType type;
  final int machineId; // 0 = общий расход (не привязан к аппарату)
  final String category;
  final double amount;
  final DateTime date;
  final String note;

  Transaction({
    required this.id,
    required this.type,
    required this.machineId,
    required this.category,
    required this.amount,
    required this.date,
    this.note = '',
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'type': type.name,
        'machine_id': machineId,
        'category': category,
        'amount': amount,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory Transaction.fromMap(Map<String, Object?> map) => Transaction(
        id: map['id'] as int,
        type: map['type'] == 'income' ? TxType.income : TxType.expense,
        machineId: map['machine_id'] as int? ?? 0,
        category: map['category'] as String? ?? 'Прочее',
        amount: (map['amount'] as num?)?.toDouble() ?? 0,
        date: DateTime.tryParse(map['date'] as String? ?? '') ?? DateTime.now(),
        note: map['note'] as String? ?? '',
      );

  static const machineExpenseCategories = [
    'Кофейные зёрна',
    'Молоко',
    'Стаканчики',
    'Ремонт',
    'Обслуживание',
    'Аренда места',
    'Транспорт',
    'Электричество',
    'Прочее',
  ];

  static const incomeCategories = ['Выручка с аппарата'];
}
