import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

import '../domain/errors.dart';
import 'app_database.dart';

/// Резервное копирование зашифрованной БД.
/// Копия остаётся зашифрованной тем же ключом: восстановить её можно
/// на этом же устройстве (ключ лежит в Keychain/Keystore).
class BackupService {
  BackupService(this._app);
  final AppDatabase _app;

  static const _keep = 10;

  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory(p.join(base.path, 'backups'));
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  Future<File> createBackup() async {
    await _app.db; // файл гарантированно существует
    final dir = await _dir();
    final ts = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final dst = File(p.join(dir.path, 'backup_$ts.db'));
    await File(await _app.path).copy(dst.path);
    _app.dirty = false;
    await _prune(dir);
    return dst;
  }

  Future<void> _prune(Directory dir) async {
    final files = await listBackups();
    for (final f in files.skip(_keep)) {
      await f.delete();
    }
  }

  /// Копии, от новых к старым.
  Future<List<File>> listBackups() async {
    final dir = await _dir();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.db'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  /// Автокопия при завершении сессии ввода (если были изменения).
  Future<void> autoBackupIfDirty() async {
    if (_app.dirty) await createBackup();
  }

  Future<void> restore(File file) async {
    final key = await _app.store.dbKey();
    final tmpDir = await getTemporaryDirectory();
    final tmp = await file.copy(p.join(tmpDir.path, 'restore_check.db'));
    try {
      final test = await openDatabase(tmp.path, password: key, readOnly: true);
      try {
        await test.rawQuery('SELECT COUNT(*) FROM operations');
        await test.rawQuery('SELECT COUNT(*) FROM machines');
      } finally {
        await test.close();
      }
    } catch (_) {
      if (await tmp.exists()) await tmp.delete();
      throw ValidationException(
          'Файл не является корректной резервной копией этого приложения');
    }
    await _app.close();
    final target = await _app.path;
    for (final suffix in ['-journal', '-wal', '-shm']) {
      final j = File('$target$suffix');
      if (await j.exists()) await j.delete();
    }
    await tmp.copy(target);
    await tmp.delete();
    await _app.db; // открываем заново
    _app.dirty = false;
  }
}
