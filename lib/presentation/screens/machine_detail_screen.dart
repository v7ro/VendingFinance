import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_font.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/common.dart';
import '../widgets/ui_kit.dart';
import 'machine_form_screen.dart';
import 'machine_report_screen.dart';

/// Карточка аппарата: данные, привязанные терминалы, переход к отчёту.
class MachineDetailScreen extends ConsumerWidget {
  const MachineDetailScreen({super.key, required this.machineId});

  final int machineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final machines = ref.watch(machinesProvider).valueOrNull ?? const [];
    final machine = findMachine(machines, machineId);

    if (machine == null) {
      return const AppScaffold(
        title: 'Аппарат',
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return AppScaffold(
      title: machine.name,
      actions: [
        IconButton(
          icon: const Icon(Icons.edit_outlined),
          tooltip: 'Редактировать',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
                builder: (_) => MachineFormScreen(machine: machine)),
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(machine.name,
                          style: appFont(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: kBrown)),
                    ),
                    Chip(
                      label: Text(machine.isActive ? 'Активен' : 'Неактивен'),
                      backgroundColor: machine.isActive
                          ? kIncomeColor.withValues(alpha: 0.18)
                          : kExpenseColor.withValues(alpha: 0.18),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.place_outlined, size: 18, color: kBrown),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(machine.address,
                          style: appFont(fontSize: 14, color: kBrown)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Привязанные терминалы',
                    style: appFont(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: kBrown)),
                const SizedBox(height: 8),
                if (machine.terminalId == null)
                  Text(
                    'Терминал не привязан. Без TID доходы из банка '
                    'не попадут в этот аппарат.',
                    style: appFont(fontSize: 13, color: kBrown),
                  )
                else
                  Row(
                    children: [
                      const Icon(Icons.credit_card, color: kBrown),
                      const SizedBox(width: 8),
                      Text('TID: ${machine.terminalId}',
                          style: appFont(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: kBrown)),
                    ],
                  ),
                const SizedBox(height: 6),
                Text('Изменить привязку можно в редактировании аппарата.',
                    style: appFont(
                        fontSize: 12, color: kBrown.withValues(alpha: 0.6))),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            icon: const Icon(Icons.bar_chart),
            label: const Text('Отчёт по аппарату'),
            style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => MachineReportScreen(machineId: machine.id)),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: Icon(machine.isActive
                ? Icons.pause_circle_outline
                : Icons.play_circle_outline),
            label: Text(machine.isActive ? 'Деактивировать' : 'Активировать'),
            style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14)),
            onPressed: () => _toggleActive(context, ref, machine),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleActive(
      BuildContext context, WidgetRef ref, Machine machine) async {
    if (machine.isActive) {
      final ok = await confirmDialog(
        context,
        title: 'Деактивировать аппарат?',
        text: 'Он пропадёт из выбора для новых операций, но вся история '
            'и отчёты сохранятся.',
        ok: 'Деактивировать',
      );
      if (!ok) return;
    }
    try {
      await ref
          .read(setMachineActiveProvider)(machine.id, !machine.isActive);
      bumpData(ref);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}
