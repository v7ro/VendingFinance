import 'package:coffee_finance/domain/entities.dart';
import 'package:coffee_finance/domain/errors.dart';
import 'package:coffee_finance/domain/repositories.dart';
import 'package:coffee_finance/domain/usecases.dart';
import 'package:flutter_test/flutter_test.dart';

// ---------- заглушки репозиториев ----------

class FakeOps implements OperationRepository {
  final List<Operation> items = [];
  int _seq = 0;

  Operation _withId(Operation o, int id) => Operation(
        id: id,
        type: o.type,
        amount: o.amount,
        date: o.date,
        machineId: o.machineId,
        categoryId: o.categoryId,
        note: o.note,
        source: o.source,
        externalId: o.externalId,
      );

  @override
  Future<List<Operation>> list(OperationFilter f) async => items
      .where((o) =>
          (f.period == null || f.period!.contains(o.date)) &&
          (f.type == null || o.type == f.type) &&
          (f.machineId == null || o.machineId == f.machineId))
      .toList();

  @override
  Future<Operation?> byId(int id) async {
    for (final o in items) {
      if (o.id == id) return o;
    }
    return null;
  }

  @override
  Future<int> add(Operation op) async {
    final id = ++_seq;
    items.add(_withId(op, id));
    return id;
  }

  @override
  Future<void> update(Operation op) async {
    final i = items.indexWhere((o) => o.id == op.id);
    if (i >= 0) items[i] = op;
  }

  @override
  Future<void> delete(int id) async => items.removeWhere((o) => o.id == id);

  @override
  Future<int> insertBankOperations(List<Operation> ops) async {
    var added = 0;
    for (final o in ops) {
      if (items.any((e) => e.externalId == o.externalId)) continue;
      items.add(_withId(o, ++_seq));
      added++;
    }
    return added;
  }
}

class FakeMachines implements MachineRepository {
  final Map<int, Machine> machines = {};
  final Map<String, int> tids = {};
  int _seq = 0;

  Machine _view(Machine m) {
    String? tid;
    tids.forEach((t, id) {
      if (id == m.id) tid = t;
    });
    return Machine(
      id: m.id,
      name: m.name,
      address: m.address,
      isActive: m.isActive,
      terminalId: tid,
    );
  }

  @override
  Future<List<Machine>> all() async => machines.values.map(_view).toList();

  @override
  Future<Machine?> byId(int id) async =>
      machines.containsKey(id) ? _view(machines[id]!) : null;

  @override
  Future<int> save(Machine m) async {
    final id = m.id == 0 ? ++_seq : m.id;
    machines[id] = Machine(
        id: id, name: m.name, address: m.address, isActive: m.isActive);
    return id;
  }

  @override
  Future<void> setActive(int id, bool active) async {
    final m = machines[id]!;
    machines[id] = Machine(
        id: id, name: m.name, address: m.address, isActive: active);
  }

  @override
  Future<void> setTerminal(int machineId, String? terminalId) async {
    tids.removeWhere((_, id) => id == machineId);
    if (terminalId == null) return;
    final owner = tids[terminalId];
    if (owner != null && owner != machineId) {
      throw DuplicateTerminalException(terminalId, machines[owner]?.name);
    }
    tids[terminalId] = machineId;
  }

  @override
  Future<Machine?> ownerOfTerminal(String terminalId) async {
    final id = tids[terminalId];
    return id == null ? null : _view(machines[id]!);
  }

  @override
  Future<Map<String, int>> terminalMap() async => Map.of(tids);
}

class FakeCategories implements CategoryRepository {
  final List<Category> items = [];
  final Set<int> usedIds = {};
  int _seq = 0;

  @override
  Future<List<Category>> all() async => List.of(items);

  @override
  Future<void> add(String name) async {
    items.add(Category(id: ++_seq, name: name));
  }

  @override
  Future<void> rename(int id, String name) async {
    final i = items.indexWhere((c) => c.id == id);
    items[i] = Category(id: id, name: name);
  }

  @override
  Future<void> delete(int id) async {
    if (usedIds.contains(id)) throw CategoryInUseException();
    items.removeWhere((c) => c.id == id);
  }
}

class FakeGateway implements BankGateway {
  List<RemoteTransaction> txs = [];
  Map<String, int>? lastMapping;

  @override
  Future<List<RemoteTransaction>> sync(Map<String, int> map) async {
    lastMapping = map;
    return txs;
  }
}

// ---------- вспомогательные ----------

final _date = DateTime(2026, 12, 10, 12);

Operation expenseOp({int amount = 1000, int? category = 1, int? id, int? machine}) =>
    Operation(
      id: id,
      type: OpType.expense,
      amount: amount,
      date: _date,
      categoryId: category,
      machineId: machine,
      source: OpSource.manual,
    );

Operation bankIncome({int machine = 1, String ext = 'e-1'}) => Operation(
      type: OpType.income,
      amount: 25000,
      date: _date,
      machineId: machine,
      source: OpSource.bank,
      externalId: ext,
    );

RemoteTransaction tx(String ext, String tid, int amount) => RemoteTransaction(
      externalId: ext,
      terminalId: tid,
      amount: amount,
      date: _date,
      description: 'Оплата картой',
    );

void main() {
  group('SaveExpense', () {
    late FakeOps ops;
    late SaveExpense save;
    setUp(() {
      ops = FakeOps();
      save = SaveExpense(ops);
    });

    test('сумма должна быть больше нуля', () async {
      await expectLater(save(expenseOp(amount: 0)), throwsA(isA<ValidationException>()));
      await expectLater(save(expenseOp(amount: -5)), throwsA(isA<ValidationException>()));
      expect(ops.items, isEmpty);
    });

    test('категория обязательна', () async {
      await expectLater(
          save(expenseOp(category: null)), throwsA(isA<ValidationException>()));
      expect(ops.items, isEmpty);
    });

    test('ручной ввод дохода запрещён', () async {
      final income = Operation(
        type: OpType.income,
        amount: 1000,
        date: _date,
        machineId: 1,
        source: OpSource.manual,
      );
      await expectLater(save(income), throwsA(isA<ValidationException>()));
      expect(ops.items, isEmpty);
    });

    test('корректный расход сохраняется, аппарат необязателен', () async {
      await save(expenseOp(amount: 12345));
      expect(ops.items, hasLength(1));
      expect(ops.items.single.amount, 12345);
      expect(ops.items.single.machineId, isNull);
      expect(ops.items.single.source, OpSource.manual);
    });

    test('расход можно отредактировать', () async {
      await save(expenseOp(amount: 1000));
      final id = ops.items.single.id!;
      await save(expenseOp(id: id, amount: 2000));
      expect(ops.items.single.amount, 2000);
    });

    test('доход из банка редактировать нельзя', () async {
      await ops.insertBankOperations([bankIncome()]);
      final id = ops.items.single.id!;
      await expectLater(
          save(expenseOp(id: id)), throwsA(isA<ReadOnlyOperationException>()));
      expect(ops.items.single.amount, 25000);
    });
  });

  group('DeleteOperation', () {
    test('расход удаляется', () async {
      final ops = FakeOps();
      final id = await ops.add(expenseOp());
      await DeleteOperation(ops)(id);
      expect(ops.items, isEmpty);
    });

    test('доход из банка удалить нельзя', () async {
      final ops = FakeOps();
      await ops.insertBankOperations([bankIncome()]);
      await expectLater(DeleteOperation(ops)(ops.items.single.id!),
          throwsA(isA<ReadOnlyOperationException>()));
      expect(ops.items, hasLength(1));
    });
  });

  group('SaveMachine', () {
    late FakeMachines machines;
    late SaveMachine save;
    setUp(() {
      machines = FakeMachines();
      save = SaveMachine(machines);
    });

    test('название и адрес обязательны', () async {
      await expectLater(save(const Machine(name: ' ', address: 'А')),
          throwsA(isA<ValidationException>()));
      await expectLater(save(const Machine(name: 'Н', address: '')),
          throwsA(isA<ValidationException>()));
      expect(machines.machines, isEmpty);
    });

    test('аппарат сохраняется с привязкой TID', () async {
      final id = await save(const Machine(name: 'Н', address: 'А'),
          terminalId: ' T-1 ');
      expect((await machines.byId(id))!.terminalId, 'T-1');
    });

    test('занятый TID — предупреждение, аппарат не создаётся', () async {
      await save(const Machine(name: 'Первый', address: 'А'), terminalId: 'T-1');
      await expectLater(
        save(const Machine(name: 'Второй', address: 'Б'), terminalId: 'T-1'),
        throwsA(isA<DuplicateTerminalException>()),
      );
      expect(machines.machines, hasLength(1));
    });

    test('свой же TID при редактировании не считается занятым', () async {
      final id = await save(const Machine(name: 'Н', address: 'А'),
          terminalId: 'T-1');
      await save(Machine(id: id, name: 'Новое имя', address: 'А'),
          terminalId: 'T-1');
      expect((await machines.byId(id))!.name, 'Новое имя');
    });

    test('пустой TID отвязывает терминал', () async {
      final id = await save(const Machine(name: 'Н', address: 'А'),
          terminalId: 'T-1');
      await save(Machine(id: id, name: 'Н', address: 'А'), terminalId: '');
      expect((await machines.byId(id))!.terminalId, isNull);
    });

    test('деактивация не удаляет аппарат', () async {
      final id = await save(const Machine(name: 'Н', address: 'А'));
      await SetMachineActive(machines)(id, false);
      final m = await machines.byId(id);
      expect(m, isNotNull);
      expect(m!.isActive, isFalse);
    });
  });

  group('ManageCategories', () {
    test('пустое название отклоняется', () async {
      final uc = ManageCategories(FakeCategories());
      await expectLater(() => uc.add('  '), throwsA(isA<ValidationException>()));
    });

    test('категорию с операциями удалить нельзя', () async {
      final cats = FakeCategories();
      final uc = ManageCategories(cats);
      await uc.add('Аренда');
      cats.usedIds.add(cats.items.single.id);
      await expectLater(
          uc.delete(cats.items.single.id), throwsA(isA<CategoryInUseException>()));
      expect(cats.items, hasLength(1));
    });

    test('неиспользуемую категорию можно удалить', () async {
      final cats = FakeCategories();
      final uc = ManageCategories(cats);
      await uc.add('Аренда');
      await uc.delete(cats.items.single.id);
      expect(cats.items, isEmpty);
    });
  });

  group('SyncBankOperations', () {
    late FakeMachines machines;
    late FakeOps ops;
    late FakeGateway gateway;
    late SyncBankOperations sync;

    setUp(() async {
      machines = FakeMachines();
      ops = FakeOps();
      gateway = FakeGateway();
      sync = SyncBankOperations(machines, ops, gateway);
      await SaveMachine(machines)(
          const Machine(name: 'Аппарат', address: 'А'),
          terminalId: 'T-1');
    });

    test('транзакции распределяются по аппаратам по TID', () async {
      gateway.txs = [
        tx('a', 'T-1', 25000),
        tx('b', 'T-1', 30000),
        tx('c', 'T-2', 15000), // терминал не привязан
      ];
      final r = await sync();
      expect(r.fetched, 3);
      expect(r.inserted, 2);
      expect(r.unmapped, 1);
      expect(ops.items, hasLength(2));
      for (final o in ops.items) {
        expect(o.type, OpType.income);
        expect(o.source, OpSource.bank);
        expect(o.machineId, 1);
      }
    });

    test('повторная синхронизация не создаёт дубликатов', () async {
      gateway.txs = [tx('a', 'T-1', 25000), tx('b', 'T-1', 30000)];
      await sync();
      final again = await sync();
      expect(again.inserted, 0);
      expect(ops.items, hasLength(2));
    });

    test('новые транзакции добавляются, старые нет', () async {
      gateway.txs = [tx('a', 'T-1', 25000)];
      await sync();
      gateway.txs = [tx('a', 'T-1', 25000), tx('b', 'T-1', 1000)];
      final r = await sync();
      expect(r.inserted, 1);
      expect(ops.items, hasLength(2));
    });

    test('на backend уходит соответствие TID → аппарат', () async {
      gateway.txs = [];
      await sync();
      expect(gateway.lastMapping, {'T-1': 1});
    });

    test('после привязки TID старые транзакции терминала подтягиваются', () async {
      gateway.txs = [tx('x', 'T-9', 10000)];
      expect((await sync()).inserted, 0);
      await SaveMachine(machines)(
          const Machine(name: 'Второй', address: 'Б'),
          terminalId: 'T-9');
      expect((await sync()).inserted, 1);
    });

    test('возврат из банка сохраняется с отрицательной суммой', () async {
      gateway.txs = [tx('r', 'T-1', -15000)];
      await sync();
      expect(ops.items.single.amount, -15000);
    });
  });
}
