import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_font.dart';
import '../../core/money.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/common.dart';
import '../widgets/period_selector.dart';
import '../widgets/ui_kit.dart';
import 'expense_form_screen.dart';

/// Лента операций с фильтрами по периоду, типу и аппарату (FEAT-02-04).
/// Доходы приходят только из банка и доступны лишь для просмотра.
class OperationsScreen extends ConsumerWidget {
  const OperationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(operationFilterProvider);
    final ops = ref.watch(operationsProvider);
    final machines =
        ref.watch(machinesProvider).valueOrNull ?? const <Machine>[];
    final categories =
        ref.watch(categoriesProvider).valueOrNull ?? const <Category>[];

    return AppScaffold(
      title: 'Операции',
      fab: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ExpenseFormScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Расход'),
      ),
      body: Column(
        children: [
          _FilterBar(filter: filter, machines: machines),
          Expanded(
            child: ops.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Ошибка: $e')),
              data: (list) {
                if (list.isEmpty) {
                  return Center(
                    child: Text('Операций нет',
                        style: appFont(fontSize: 14, color: kBrown)),
                  );
                }
                var income = 0;
                var expense = 0;
                for (final o in list) {
                  if (o.type == OpType.income) {
                    income += o.amount;
                  } else {
                    expense += o.amount;
                  }
                }
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text('Операций: ${list.length}',
                                style: appFont(
                                    fontSize: 12,
                                    color: kBrown.withValues(alpha: 0.7))),
                          ),
                          Text('+${formatKopecks(income)}',
                              style: appFont(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: kIncomeColor)),
                          const SizedBox(width: 10),
                          Text('−${formatKopecks(expense)}',
                              style: appFont(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: kExpenseColor)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                        itemCount: list.length,
                        itemBuilder: (ctx, i) => _OperationTile(
                          op: list[i],
                          machines: machines,
                          categories: categories,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends ConsumerWidget {
  const _FilterBar({required this.filter, required this.machines});

  final OperationFilter filter;
  final List<Machine> machines;

  void _set(WidgetRef ref, OperationFilter f) =>
      ref.read(operationFilterProvider.notifier).state = f;

  Future<void> _pickPeriod(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('Всё время'),
              onTap: () {
                _set(ref, filter.copyWith(clearPeriod: true));
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: const Text('Текущий месяц'),
              onTap: () {
                _set(ref, filter.copyWith(period: Period.currentMonth(now)));
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: const Text('Прошлый месяц'),
              onTap: () {
                _set(ref, filter.copyWith(period: Period.previousMonth(now)));
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              title: const Text('Выбрать диапазон…'),
              onTap: () async {
                Navigator.pop(ctx);
                final p = await pickCustomPeriod(context);
                if (p != null) _set(ref, filter.copyWith(period: p));
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickMachine(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('Все аппараты'),
              onTap: () {
                _set(ref, filter.copyWith(clearMachine: true));
                Navigator.pop(ctx);
              },
            ),
            for (final m in machines)
              ListTile(
                title: Text(m.isActive ? m.name : '${m.name} (неактивен)'),
                subtitle: Text(m.address),
                onTap: () {
                  _set(ref, filter.copyWith(machineId: m.id));
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machine = findMachine(machines, filter.machineId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          ChoiceChip(
            label: const Text('Все'),
            selected: filter.type == null,
            onSelected: (_) => _set(ref, filter.copyWith(clearType: true)),
          ),
          ChoiceChip(
            label: const Text('Доходы'),
            selected: filter.type == OpType.income,
            onSelected: (_) =>
                _set(ref, filter.copyWith(type: OpType.income)),
          ),
          ChoiceChip(
            label: const Text('Расходы'),
            selected: filter.type == OpType.expense,
            onSelected: (_) =>
                _set(ref, filter.copyWith(type: OpType.expense)),
          ),
          ActionChip(
            avatar: const Icon(Icons.date_range, size: 18),
            label: Text(periodTitle(filter.period)),
            onPressed: () => _pickPeriod(context, ref),
          ),
          ActionChip(
            avatar: const Icon(Icons.local_cafe_outlined, size: 18),
            label: Text(machine?.name ?? 'Все аппараты'),
            onPressed: () => _pickMachine(context, ref),
          ),
        ],
      ),
    );
  }
}

class _OperationTile extends ConsumerWidget {
  const _OperationTile({
    required this.op,
    required this.machines,
    required this.categories,
  });

  final Operation op;
  final List<Machine> machines;
  final List<Category> categories;

  String? get _categoryName {
    for (final c in categories) {
      if (c.id == op.categoryId) return c.name;
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    if (op.isFromBank) {
      final machine = findMachine(machines, op.machineId);
      await showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Доход из банка',
                    style: appFont(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: kBrown)),
                const SizedBox(height: 12),
                KeyValueRow('Сумма', formatKopecks(op.amount)),
                KeyValueRow('Аппарат', machine?.name ?? '—'),
                KeyValueRow('Дата', formatDateTime(op.date)),
                if (op.externalId != null)
                  KeyValueRow('ID транзакции', op.externalId!),
                if (op.note.isNotEmpty) KeyValueRow('Описание', op.note),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Icons.lock_outline, size: 18, color: kBrown),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Доходы из банка нельзя изменять или удалять.',
                        style: appFont(fontSize: 13, color: kBrown),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ExpenseFormScreen(editing: op)),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!op.isEditable) return;
    final ok = await confirmDialog(
      context,
      title: 'Удалить расход?',
      text: '${formatKopecks(op.amount)} от ${formatDate(op.date)}',
      ok: 'Удалить',
    );
    if (!ok) return;
    try {
      await ref.read(deleteOperationProvider)(op.id!);
      bumpData(ref);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isIncome = op.type == OpType.income;
    final machine = findMachine(machines, op.machineId);
    final title = isIncome
        ? 'Доход (эквайринг)'
        : (_categoryName ?? 'Без категории');
    final subtitle = [
      machine?.name ?? (isIncome ? 'Аппарат не найден' : 'Общий расход'),
      isIncome ? formatDateTime(op.date) : formatDate(op.date),
      if (op.note.isNotEmpty) op.note,
    ].join(' • ');
    final amountText = isIncome
        ? '${op.amount >= 0 ? '+' : ''}${formatKopecks(op.amount)}'
        : '−${formatKopecks(op.amount)}';

    return Card(
      color: Colors.white.withValues(alpha: 0.75),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        onTap: () => _open(context),
        onLongPress: op.isEditable ? () => _delete(context, ref) : null,
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFEBD9C6),
          child: Icon(
            isIncome ? Icons.savings_rounded : CategoryIcon.of(title),
            color: kBrown,
          ),
        ),
        title: Text(title,
            style: appFont(
                fontSize: 14, fontWeight: FontWeight.w800, color: kBrown)),
        subtitle: Text(subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: appFont(fontSize: 12, color: kBrown.withValues(alpha: 0.75))),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(amountText,
                style: appFont(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isIncome ? kIncomeColor : kExpenseColor)),
            if (op.isFromBank)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock_outline, size: 11, color: kBrown),
                  const SizedBox(width: 2),
                  Text('Банк',
                      style: appFont(
                          fontSize: 10, color: kBrown.withValues(alpha: 0.7))),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
