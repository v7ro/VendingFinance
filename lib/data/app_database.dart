import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'secure_store.dart';

const kDefaultCategories = [
  'Аренда',
  'Электроэнергия',
  'Обслуживание',
  'Закупка товара',
  'Налоги',
  'Фискальная техника',
];

/// Локальная БД (SQLite + SQLCipher, AES-256). Ключ — в SecureStore.
class AppDatabase {
  AppDatabase(this.store);
  final SecureStore store;

  Future<Database>? _opening;

  /// Были ли изменения с момента последней резервной копии.
  bool dirty = false;

  Future<String> get path async =>
      p.join(await getDatabasesPath(), 'coffee_finance.db');

  Future<Database> get db => _opening ??= _open();

  void markDirty() => dirty = true;

  Future<Database> _open() async {
    final key = await store.dbKey();
    return openDatabase(
      await path,
      password: key,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _create,
    );
  }

  Future<void> close() async {
    final opening = _opening;
    _opening = null;
    if (opening != null) {
      final d = await opening;
      await d.close();
    }
  }

  static Future<void> _create(Database db, int version) async {
    await db.execute('''
      CREATE TABLE machines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        address TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1
      )''');
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )''');
    await db.execute('''
      CREATE TABLE terminals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        machine_id INTEGER NOT NULL REFERENCES machines(id),
        terminal_id TEXT NOT NULL UNIQUE,
        bank_name TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE operations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL CHECK (type IN ('income','expense')),
        amount INTEGER NOT NULL,
        operation_date TEXT NOT NULL,
        machine_id INTEGER REFERENCES machines(id),
        category_id INTEGER REFERENCES categories(id),
        note TEXT,
        source TEXT NOT NULL CHECK (source IN ('bank','manual')),
        external_id TEXT UNIQUE,
        CHECK (type <> 'income' OR machine_id IS NOT NULL),
        CHECK (type <> 'expense' OR category_id IS NOT NULL)
      )''');
    await db.execute(
        'CREATE INDEX idx_operations_date ON operations(operation_date)');
    await db.execute(
        'CREATE INDEX idx_operations_machine ON operations(machine_id)');
    await db.execute('CREATE INDEX idx_operations_type ON operations(type)');
    for (final c in kDefaultCategories) {
      await db.insert('categories', {'name': c});
    }
  }
}
