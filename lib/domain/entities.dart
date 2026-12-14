import '../core/money.dart';

enum OpType { income, expense }

enum OpSource { bank, manual }

class Machine {
  final int id;
  final String name;
  final String address;
  final bool isActive;

  /// Привязанный Terminal ID (может отсутствовать).
  final String? terminalId;

  const Machine({
    this.id = 0,
    required this.name,
    required this.address,
    this.isActive = true,
    this.terminalId,
  });

  Machine copyWith({
    String? name,
    String? address,
    bool? isActive,
    String? terminalId,
    bool clearTerminal = false,
  }) =>
      Machine(
        id: id,
        name: name ?? this.name,
        address: address ?? this.address,
        isActive: isActive ?? this.isActive,
        terminalId: clearTerminal ? null : (terminalId ?? this.terminalId),
      );
}

class Category {
  final int id;
  final String name;
  const Category({required this.id, required this.name});
}

class Operation {
  final int? id;
  final OpType type;

  /// Сумма в копейках (для возвратов из банка может быть < 0).
  final int amount;
  final DateTime date;
  final int? machineId;
  final int? categoryId;
  final String note;
  final OpSource source;
  final String? externalId;

  const Operation({
    this.id,
    required this.type,
    required this.amount,
    required this.date,
    this.machineId,
    this.categoryId,
    this.note = '',
    required this.source,
    this.externalId,
  });

  bool get isFromBank => source == OpSource.bank;
  bool get isEditable => source == OpSource.manual;

  Operation copyWith({
    int? amount,
    DateTime? date,
    int? machineId,
    bool clearMachine = false,
    int? categoryId,
    String? note,
  }) =>
      Operation(
        id: id,
        type: type,
        amount: amount ?? this.amount,
        date: date ?? this.date,
        machineId: clearMachine ? null : (machineId ?? this.machineId),
        categoryId: categoryId ?? this.categoryId,
        note: note ?? this.note,
        source: source,
        externalId: externalId,
      );
}

/// Период отчёта: [start, endExclusive).
class Period {
  final DateTime start;
  final DateTime endExclusive;
  const Period(this.start, this.endExclusive);

  factory Period.currentMonth(DateTime now) =>
      Period(DateTime(now.year, now.month, 1), DateTime(now.year, now.month + 1, 1));

  factory Period.previousMonth(DateTime now) =>
      Period(DateTime(now.year, now.month - 1, 1), DateTime(now.year, now.month, 1));

  /// Произвольный диапазон; [to] включается целиком.
  factory Period.custom(DateTime from, DateTime to) => Period(
        DateTime(from.year, from.month, from.day),
        DateTime(to.year, to.month, to.day + 1),
      );

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(endExclusive);

  String get label {
    final last = endExclusive.subtract(const Duration(days: 1));
    return '${formatDate(start)} — ${formatDate(last)}';
  }
}

class OperationFilter {
  final Period? period;
  final OpType? type;
  final int? machineId;
  const OperationFilter({this.period, this.type, this.machineId});

  OperationFilter copyWith({
    Period? period,
    bool clearPeriod = false,
    OpType? type,
    bool clearType = false,
    int? machineId,
    bool clearMachine = false,
  }) =>
      OperationFilter(
        period: clearPeriod ? null : (period ?? this.period),
        type: clearType ? null : (type ?? this.type),
        machineId: clearMachine ? null : (machineId ?? this.machineId),
      );
}

/// Транзакция, полученная от backend (из банка).
class RemoteTransaction {
  final String externalId;
  final String terminalId;
  final int amount; // копейки
  final DateTime date;
  final String description;
  const RemoteTransaction({
    required this.externalId,
    required this.terminalId,
    required this.amount,
    required this.date,
    this.description = '',
  });
}

class SyncResult {
  final int fetched;
  final int inserted;
  final int unmapped;
  const SyncResult(
      {required this.fetched, required this.inserted, required this.unmapped});
}
