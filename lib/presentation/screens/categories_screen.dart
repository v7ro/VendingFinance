import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_font.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/common.dart';
import '../widgets/ui_kit.dart';

/// Справочник категорий расходов (FEAT-03-01 … 03-03).
class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  Future<String?> _askName(BuildContext context, {String initial = ''}) {
    final controller = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(initial.isEmpty ? 'Новая категория' : 'Переименовать'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Название'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Отмена')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Сохранить')),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = await _askName(context);
    if (name == null) return;
    try {
      await ref.read(manageCategoriesProvider).add(name);
      bumpData(ref);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _rename(
      BuildContext context, WidgetRef ref, Category c) async {
    final name = await _askName(context, initial: c.name);
    if (name == null) return;
    try {
      await ref.read(manageCategoriesProvider).rename(c.id, name);
      bumpData(ref);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, Category c) async {
    final ok = await confirmDialog(
      context,
      title: 'Удалить категорию?',
      text: '«${c.name}» можно удалить, только если по ней нет операций.',
      ok: 'Удалить',
    );
    if (!ok) return;
    try {
      await ref.read(manageCategoriesProvider).delete(c.id);
      bumpData(ref);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesProvider);
    return AppScaffold(
      title: 'Категории расходов',
      fab: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Категория'),
      ),
      body: cats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Ошибка: $e')),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            for (final c in list)
              Card(
                color: Colors.white.withValues(alpha: 0.75),
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFEBD9C6),
                    child: Icon(CategoryIcon.of(c.name), color: kBrown),
                  ),
                  title: Text(c.name,
                      style: appFont(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: kBrown)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: 'Переименовать',
                        onPressed: () => _rename(context, ref, c),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Удалить',
                        onPressed: () => _delete(context, ref, c),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
