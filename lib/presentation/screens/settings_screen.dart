import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../providers.dart';
import '../widgets/common.dart';
import '../widgets/ui_kit.dart';
import 'bank_connect_screen.dart';
import 'categories_screen.dart';
import 'setup_screen.dart';

/// Настройки: банк, резервное копирование, безопасность (FEAT-05, FEAT-06-02).
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  // ---------- банк ----------

  Future<void> _disconnectBank(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDialog(
      context,
      title: 'Отключить банк?',
      text: 'Токен доступа будет отозван на сервере. Уже загруженные '
          'операции останутся в приложении.',
      ok: 'Отключить',
    );
    if (!ok) return;
    try {
      await ref.read(syncProvider.notifier).disconnect();
      if (context.mounted) showMessage(context, 'Банк отключён');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  // ---------- резервные копии ----------

  Future<void> _createBackup(BuildContext context, WidgetRef ref) async {
    try {
      final f = await ref.read(backupServiceProvider).createBackup();
      if (context.mounted) {
        showMessage(context, 'Копия создана: ${p.basename(f.path)}');
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _restore(
      BuildContext context, WidgetRef ref, File file) async {
    final ok = await confirmDialog(
      context,
      title: 'Восстановить данные?',
      text: 'Текущие данные будут заменены данными из копии '
          '«${p.basename(file.path)}». Это действие нельзя отменить.',
      ok: 'Восстановить',
    );
    if (!ok) return;
    try {
      await ref.read(backupServiceProvider).restore(file);
      bumpData(ref);
      if (context.mounted) showMessage(context, 'Данные восстановлены');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _restoreLatest(BuildContext context, WidgetRef ref) async {
    final list = await ref.read(backupServiceProvider).listBackups();
    if (!context.mounted) return;
    if (list.isEmpty) {
      showMessage(context, 'Резервных копий пока нет');
      return;
    }
    await _restore(context, ref, list.first);
  }

  Future<void> _restoreFromFile(BuildContext context, WidgetRef ref) async {
    final result = await FilePicker.platform.pickFiles(type: FileType.any);
    final path = result?.files.single.path;
    if (path == null || !context.mounted) return;
    await _restore(context, ref, File(path));
  }

  // ---------- безопасность ----------

  void _changePin(BuildContext context, WidgetRef ref) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SetupPinScreen(
          canCancel: true,
          onCreated: (pin) async {
            await ref.read(secureStoreProvider).setPin(pin);
            if (context.mounted) {
              Navigator.of(context).pop();
              showMessage(context, 'PIN-код изменён');
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(syncProvider);
    final backup = ref.read(backupServiceProvider);

    return AppScaffold(
      title: 'Настройки',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const SectionTitle('Банк'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: sync.connected
                ? ListTile(
                    leading: const Icon(Icons.cloud_done_outlined,
                        color: kIncomeColor),
                    title: const Text('Банк подключён'),
                    subtitle: const Text('Отключить и отозвать токен'),
                    trailing: const Icon(Icons.link_off),
                    onTap: () => _disconnectBank(context, ref),
                  )
                : ListTile(
                    leading: const Icon(Icons.cloud_off, color: kBrown),
                    title: const Text('Банк не подключён'),
                    subtitle: const Text('Подключить через OAuth'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const BankConnectScreen()),
                    ),
                  ),
          ),
          const SectionTitle('Резервное копирование'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup_outlined, color: kBrown),
                  title: const Text('Создать резервную копию'),
                  subtitle: const Text(
                      'Также создаётся автоматически при выходе из приложения, '
                      'если были изменения'),
                  onTap: () => _createBackup(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.ios_share, color: kBrown),
                  title: const Text('Отправить копию'),
                  subtitle: const Text('Мессенджер, почта, облако'),
                  onTap: () =>
                      shareFile(context, () => backup.createBackup()),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore, color: kBrown),
                  title: const Text('Восстановить из последней копии'),
                  onTap: () => _restoreLatest(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.folder_open, color: kBrown),
                  title: const Text('Восстановить из файла…'),
                  onTap: () => _restoreFromFile(context, ref),
                ),
              ],
            ),
          ),
          const SectionTitle('Безопасность'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.lock_outline, color: kBrown),
              title: const Text('Сменить PIN-код'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _changePin(context, ref),
            ),
          ),
          const SectionTitle('Справочники'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.category_outlined, color: kBrown),
              title: const Text('Категории расходов'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CategoriesScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
