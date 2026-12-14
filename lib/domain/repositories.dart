import 'entities.dart';

abstract class MachineRepository {
  Future<List<Machine>> all();
  Future<Machine?> byId(int id);

  /// Вставка (id == 0) или обновление. Физическое удаление запрещено.
  Future<int> save(Machine machine);
  Future<void> setActive(int id, bool active);

  /// Привязать TID (null — отвязать). Бросает [DuplicateTerminalException].
  Future<void> setTerminal(int machineId, String? terminalId);

  /// Аппарат, к которому уже привязан этот TID (или null).
  Future<Machine?> ownerOfTerminal(String terminalId);

  /// TID → machine_id.
  Future<Map<String, int>> terminalMap();
}

abstract class CategoryRepository {
  Future<List<Category>> all();
  Future<void> add(String name);
  Future<void> rename(int id, String name);

  /// Бросает [CategoryInUseException], если есть операции.
  Future<void> delete(int id);
}

abstract class OperationRepository {
  Future<List<Operation>> list(OperationFilter filter);
  Future<Operation?> byId(int id);
  Future<int> add(Operation op);
  Future<void> update(Operation op);
  Future<void> delete(int id);

  /// Идемпотентная вставка доходов из банка (по external_id).
  /// Возвращает число реально добавленных записей.
  Future<int> insertBankOperations(List<Operation> ops);
}

/// Шлюз к backend (реализация — в data-слое).
abstract class BankGateway {
  Future<List<RemoteTransaction>> sync(Map<String, int> terminalToMachine);
}
