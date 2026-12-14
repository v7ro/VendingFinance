import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_font.dart';
import '../../core/money.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/common.dart';
import '../widgets/ui_kit.dart';
import 'bank_connect_screen.dart';
import 'machine_detail_screen.dart';
import 'machine_form_screen.dart';

/// Главный раздел: список аппаратов, сводка за месяц, статус синхронизации.
class MachinesScreen extends ConsumerWidget {
  const MachinesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machines = ref.watch(machinesProvider);
    final monthOps =
        ref.watch(monthOperationsProvider).valueOrNull ?? const <Operation>[];
    final sync = ref.watch(syncProvider);

    var income = 0;
    var expense = 0;
    final incomeByMachine = <int, int>{};
    for (final o in monthOps) {
      if (o.type == OpType.income) {
        income += o.amount;
        final id = o.machineId;
        if (id != null) incomeByMachine[id] = (incomeByMachine[id] ?? 0) + o.amount;
      } else {
        expense += o.amount;
      }
    }

    return AppScaffold(
      title: 'Аппараты',
      actions: [
        if (sync.running)
          const Padding(
            padding: EdgeInsets.all(14),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: 'Обновить',
            onPressed: () => ref.read(syncProvider.notifier).sync(),
          ),
      ],
      fab: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const MachineFormScreen()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Аппарат'),
      ),
      body: machines.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Ошибка: $e')),
        data: (list) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            _SyncCard(
              state: sync,
              onSync: () => ref.read(syncProvider.notifier).sync(),
              onConnect: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const BankConnectScreen()),
              ),
            ),
            const SizedBox(height: 12),
            _MonthCard(income: income, expense: expense),
            const SizedBox(height: 12),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Аппаратов пока нет. Добавьте первый кнопкой «Аппарат».',
                  textAlign: TextAlign.center,
                  style: appFont(fontSize: 14, color: kBrown),
                ),
              )
            else
              for (final m in list)
                _MachineTile(
                  machine: m,
                  monthIncome: incomeByMachine[m.id] ?? 0,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MachineDetailScreen(machineId: m.id),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _SyncCard extends StatelessWidget {
  const _SyncCard({
    required this.state,
    required this.onSync,
    required this.onConnect,
  });

  final SyncState state;
  final VoidCallback onSync;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final small = appFont(fontSize: 13, color: kBrown);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                state.connected ? Icons.cloud_done_outlined : Icons.cloud_off,
                color: kBrown,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  state.connected ? 'Банк подключён' : 'Банк не подключён',
                  style: appFont(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: kBrown),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!state.connected) ...[
            Text('Доходы поступают только из банка. Подключите счёт, '
                'чтобы они появились.', style: small),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: onConnect,
              child: const Text('Подключить банк'),
            ),
          ] else ...[
            Text(
              state.lastSync == null
                  ? 'Синхронизация ещё не выполнялась'
                  : 'Последняя синхронизация: ${formatDateTime(state.lastSync!)}',
              style: small,
            ),
            if (state.running) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
              const SizedBox(height: 4),
              Text('Синхронизация…', style: small),
            ],
            if (state.info != null) ...[
              const SizedBox(height: 4),
              Text(state.info!, style: small.copyWith(color: kIncomeColor)),
            ],
            if (state.error != null) ...[
              const SizedBox(height: 4),
              Text(state.error!, style: small.copyWith(color: kExpenseColor)),
              if (state.offline)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                      onPressed: onSync, child: const Text('Повторить')),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.income, required this.expense});
  final int income;
  final int expense;

  @override
  Widget build(BuildContext context) {
    final profit = income - expense;
    Widget cell(String label, int value, Color color) => Expanded(
          child: Column(
            children: [
              Text(label,
                  style: appFont(
                      fontSize: 12, color: kBrown.withValues(alpha: 0.7))),
              const SizedBox(height: 4),
              Text(formatKopecks(value),
                  style: appFont(
                      fontSize: 15, fontWeight: FontWeight.w800, color: color)),
            ],
          ),
        );
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Текущий месяц',
              style: appFont(
                  fontSize: 14, fontWeight: FontWeight.w800, color: kBrown)),
          const SizedBox(height: 10),
          Row(
            children: [
              cell('Доходы', income, kIncomeColor),
              cell('Расходы', expense, kExpenseColor),
              cell('Результат', profit, profit >= 0 ? kIncomeColor : kExpenseColor),
            ],
          ),
        ],
      ),
    );
  }
}

class _MachineTile extends StatelessWidget {
  const _MachineTile({
    required this.machine,
    required this.monthIncome,
    required this.onTap,
  });

  final Machine machine;
  final int monthIncome;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dim = machine.isActive ? 1.0 : 0.55;
    return Card(
      color: Colors.white.withValues(alpha: 0.75),
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Opacity(
        opacity: dim,
        child: ListTile(
          onTap: onTap,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: const CircleAvatar(
            backgroundColor: Color(0xFFEBD9C6),
            child: Icon(Icons.local_cafe, color: kBrown),
          ),
          title: Text(machine.name,
              style: appFont(
                  fontSize: 15, fontWeight: FontWeight.w800, color: kBrown)),
          subtitle: Text(
            [
              machine.address,
              machine.terminalId == null
                  ? 'Терминал не привязан'
                  : 'TID: ${machine.terminalId}',
            ].join('\n'),
            style: appFont(fontSize: 12, color: kBrown.withValues(alpha: 0.75)),
          ),
          isThreeLine: true,
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!machine.isActive)
                Text('Неактивен',
                    style: appFont(fontSize: 11, color: kExpenseColor))
              else ...[
                Text(formatKopecks(monthIncome),
                    style: appFont(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: kIncomeColor)),
                Text('за месяц',
                    style: appFont(
                        fontSize: 11, color: kBrown.withValues(alpha: 0.6))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
