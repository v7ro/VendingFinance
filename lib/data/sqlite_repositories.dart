import 'package:sqflite_sqlcipher/sqflite.dart';

import '../domain/entities.dart';
import '../domain/errors.dart';
import '../domain/repositories.dart';
import 'app_database.dart';

class SqliteMachineRepository implements MachineRepository {
  SqliteMachineRepository(this._app);
  final AppDatabase _app;

  static const _select = '''
    SELECT m.id, m.name, m.address, m.is_active, t.terminal_id
    FROM machines m LEFT JOIN terminals t ON t.machine_id = m.id''';

  Machine _map(Map<String, Object?> r) => Machine(
        id: r['id'] as int,
        name: r['name'] as String,
        address: r['address'] as String,
        isActive: (r['is_active'] as int) == 1,
        terminalId: r['terminal_id'] as String?,
      );

  @override
  Future<List<Machine>> all() async {
    final db = await _app.db;
    final rows =
        await db.rawQuery('$_select ORDER BY m.is_active DESC, m.name');
    return rows.map(_map).toList();
  }

  @override
  Future<Machine?> byId(int id) async {
    final db = await _app.db;
    final rows = await db.rawQuery('$_select WHERE m.id = ?', [id]);
    return rows.isEmpty ? null : _map(rows.first);
  }

  @override
  Future<int> save(Machine m) async {
    final db = await _app.db;
    _app.markDirty();
    if (m.id == 0) {
      return db.insert('machines', {
        'name': m.name,
        'address': m.address,
        'is_active': m.isActive ? 1 : 0,
      });
    }
    await db.update(
      'machines',
      {
        'name': m.name,
        'address': m.address,
        'is_active': m.isActive ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [m.id],
    );
    return m.id;
  }

  @override
  Future<void> setActive(int id, bool active) async {
    final db = await _app.db;
    _app.markDirty();
    await db.update('machines', {'is_active': active ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<Machine?> ownerOfTerminal(String terminalId) async {
    final db = await _app.db;
    final rows = await db.rawQuery(
        '$_select WHERE t.terminal_id = ?', [terminalId]);
    return rows.isEmpty ? null : _map(rows.first);
  }

  @override
  Future<void> setTerminal(int machineId, String? terminalId) async {
    final db = await _app.db;
    _app.markDirty();
    await db.transaction((txn) async {
      if (terminalId == null) {
        await txn.delete('terminals',
            where: 'machine_id = ?', whereArgs: [machineId]);
        return;
      }
      final existing = await txn.rawQuery(
          '''SELECT t.machine_id, m.name FROM terminals t
             JOIN machines m ON m.id = t.machine_id
             WHERE t.terminal_id = ?''',
          [terminalId]);
      if (existing.isNotEmpty) {
        if (existing.first['machine_id'] == machineId) return;
        throw DuplicateTerminalException(
            terminalId, existing.first['name'] as String?);
      }
      await txn.delete('terminals',
          where: 'machine_id = ?', whereArgs: [machineId]);
      await txn.insert('terminals', {
        'machine_id': machineId,
        'terminal_id': terminalId,
        'bank_name': 'Банк',
      });
    });
  }

  @override
  Future<Map<String, int>> terminalMap() async {
    final db = await _app.db;
    final rows = await db.query('terminals');
    return {
      for (final r in rows) r['terminal_id'] as String: r['machine_id'] as int,
    };
  }
}

class SqliteCategoryRepository implements CategoryRepository {
  SqliteCategoryRepository(this._app);
  final AppDatabase _app;

  @override
  Future<List<Category>> all() async {
    final db = await _app.db;
    final rows = await db.query('categories', orderBy: 'name');
    return rows
        .map((r) => Category(id: r['id'] as int, name: r['name'] as String))
        .toList();
  }

  @override
  Future<void> add(String name) async {
    final db = await _app.db;
    _app.markDirty();
    try {
      await db.insert('categories', {'name': name});
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw ValidationException('Такая категория уже существует');
      }
      rethrow;
    }
  }

  @override
  Future<void> rename(int id, String name) async {
    final db = await _app.db;
    _app.markDirty();
    try {
      await db.update('categories', {'name': name},
          where: 'id = ?', whereArgs: [id]);
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw ValidationException('Такая категория уже существует');
      }
      rethrow;
    }
  }

  @override
  Future<void> delete(int id) async {
    final db = await _app.db;
    final used = Sqflite.firstIntValue(await db.rawQuery(
        'SELECT COUNT(*) FROM operations WHERE category_id = ?', [id]));
    if ((used ?? 0) > 0) throw CategoryInUseException();
    _app.markDirty();
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }
}

class SqliteOperationRepository implements OperationRepository {
  SqliteOperationRepository(this._app);
  final AppDatabase _app;

  Operation _map(Map<String, Object?> r) => Operation(
        id: r['id'] as int,
        type: r['type'] == 'income' ? OpType.income : OpType.expense,
        amount: r['amount'] as int,
        date: DateTime.parse(r['operation_date'] as String),
        machineId: r['machine_id'] as int?,
        categoryId: r['category_id'] as int?,
        note: (r['note'] as String?) ?? '',
        source: r['source'] == 'bank' ? OpSource.bank : OpSource.manual,
        externalId: r['external_id'] as String?,
      );

  Map<String, Object?> _toRow(Operation o) => {
        'type': o.type.name,
        'amount': o.amount,
        'operation_date': o.date.toIso8601String(),
        'machine_id': o.machineId,
        'category_id': o.categoryId,
        'note': o.note.isEmpty ? null : o.note,
        'source': o.source.name,
        'external_id': o.externalId,
      };

  @override
  Future<List<Operation>> list(OperationFilter f) async {
    final db = await _app.db;
    final where = <String>[];
    final args = <Object?>[];
    if (f.period != null) {
      where.add('operation_date >= ? AND operation_date < ?');
      args.add(f.period!.start.toIso8601String());
      args.add(f.period!.endExclusive.toIso8601String());
    }
    if (f.type != null) {
      where.add('type = ?');
      args.add(f.type!.name);
    }
    if (f.machineId != null) {
      where.add('machine_id = ?');
      args.add(f.machineId);
    }
    final rows = await db.query(
      'operations',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'operation_date DESC, id DESC',
    );
    return rows.map(_map).toList();
  }

  @override
  Future<Operation?> byId(int id) async {
    final db = await _app.db;
    final rows = await db.query('operations', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : _map(rows.first);
  }

  @override
  Future<int> add(Operation op) async {
    final db = await _app.db;
    _app.markDirty();
    return db.insert('operations', _toRow(op));
  }

  @override
  Future<void> update(Operation op) async {
    final db = await _app.db;
    _app.markDirty();
    await db.update('operations', _toRow(op),
        where: 'id = ?', whereArgs: [op.id]);
  }

  @override
  Future<void> delete(int id) async {
    final db = await _app.db;
    _app.markDirty();
    await db.delete('operations', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<int> insertBankOperations(List<Operation> ops) async {
    if (ops.isEmpty) return 0;
    final db = await _app.db;
    return db.transaction((txn) async {
      Future<int> count() async => Sqflite.firstIntValue(await txn.rawQuery(
              "SELECT COUNT(*) FROM operations WHERE source = 'bank'")) ??
          0;
      final before = await count();
      final batch = txn.batch();
      for (final o in ops) {
        batch.insert('operations', _toRow(o),
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      await batch.commit(noResult: true);
      final added = (await count()) - before;
      if (added > 0) _app.markDirty();
      return added;
    });
  }
}
