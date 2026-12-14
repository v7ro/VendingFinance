import 'entities.dart';
import 'errors.dart';
import 'report.dart';
import 'repositories.dart';

/// Правила валидации ввода расхода (FEAT-02-07).
class ExpenseValidator {
  static String? validate({required int? amount, required int? categoryId}) {
    if (amount == null || amount <= 0) return 'Введите корректную сумму (> 0)';
    if (categoryId == null) return 'Выберите категорию';
    return null;
  }
}

/// Создание/редактирование расхода (доходы вручную вводить нельзя).
class SaveExpense {
  final OperationRepository ops;
  SaveExpense(this.ops);

  Future<void> call(Operation op) async {
    if (op.type != OpType.expense || op.source != OpSource.manual) {
      throw ValidationException('Вручную можно вводить только расходы');
    }
    final error =
        ExpenseValidator.validate(amount: op.amount, categoryId: op.categoryId);
    if (error != null) throw ValidationException(error);
    if (op.id == null) {
      await ops.add(op);
    } else {
      final existing = await ops.byId(op.id!);
      if (existing != null && existing.isFromBank) {
        throw ReadOnlyOperationException();
      }
      await ops.update(op);
    }
  }
}

class DeleteOperation {
  final OperationRepository ops;
  DeleteOperation(this.ops);

  Future<void> call(int id) async {
    final op = await ops.byId(id);
    if (op == null) return;
    if (op.isFromBank) throw ReadOnlyOperationException();
    await ops.delete(id);
  }
}

class SaveMachine {
  final MachineRepository machines;
  SaveMachine(this.machines);

  Future<int> call(Machine m, {String? terminalId}) async {
    if (m.name.trim().isEmpty) throw ValidationException('Введите наименование');
    if (m.address.trim().isEmpty) throw ValidationException('Введите адрес');
    final tid = terminalId?.trim();
    if (tid != null && tid.isNotEmpty) {
      final owner = await machines.ownerOfTerminal(tid);
      if (owner != null && owner.id != m.id) {
        throw DuplicateTerminalException(tid, owner.name);
      }
    }
    final id = await machines.save(Machine(
      id: m.id,
      name: m.name.trim(),
      address: m.address.trim(),
      isActive: m.isActive,
    ));
    await machines.setTerminal(id, (tid == null || tid.isEmpty) ? null : tid);
    return id;
  }
}

/// Деактивация вместо удаления (Soft Delete).
class SetMachineActive {
  final MachineRepository machines;
  SetMachineActive(this.machines);
  Future<void> call(int id, bool active) => machines.setActive(id, active);
}

class ManageCategories {
  final CategoryRepository categories;
  ManageCategories(this.categories);

  Future<void> add(String name) {
    final n = name.trim();
    if (n.isEmpty) throw ValidationException('Введите название категории');
    return categories.add(n);
  }

  Future<void> rename(int id, String name) {
    final n = name.trim();
    if (n.isEmpty) throw ValidationException('Введите название категории');
    return categories.rename(id, n);
  }

  Future<void> delete(int id) => categories.delete(id);
}

class BuildMachineReport {
  final OperationRepository ops;
  BuildMachineReport(this.ops);

  Future<MachineReport> call(Machine machine, Period period) async {
    final list = await ops
        .list(OperationFilter(period: period, machineId: machine.id));
    return ReportBuilder.machine(machine, period, list);
  }
}

class BuildSummaryReport {
  final OperationRepository ops;
  final MachineRepository machines;
  final CategoryRepository categories;
  BuildSummaryReport(this.ops, this.machines, this.categories);

  Future<SummaryReport> call(Period period) async {
    final list = await ops.list(OperationFilter(period: period));
    return ReportBuilder.summary(
      period: period,
      ops: list,
      machines: await machines.all(),
      categories: await categories.all(),
    );
  }
}

/// Синхронизация с банком. Идемпотентна: дубликаты отсекаются по external_id.
class SyncBankOperations {
  final MachineRepository machines;
  final OperationRepository ops;
  final BankGateway gateway;
  SyncBankOperations(this.machines, this.ops, this.gateway);

  Future<SyncResult> call() async {
    final map = await machines.terminalMap();
    final remote = await gateway.sync(map);
    final mapped = <Operation>[];
    var unmapped = 0;
    for (final r in remote) {
      final machineId = map[r.terminalId];
      if (machineId == null) {
        unmapped++;
        continue;
      }
      mapped.add(Operation(
        type: OpType.income,
        amount: r.amount,
        date: r.date,
        machineId: machineId,
        note: r.description,
        source: OpSource.bank,
        externalId: r.externalId,
      ));
    }
    final inserted = await ops.insertBankOperations(mapped);
    return SyncResult(
        fetched: remote.length, inserted: inserted, unmapped: unmapped);
  }
}
