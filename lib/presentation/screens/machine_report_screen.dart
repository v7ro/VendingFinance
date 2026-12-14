import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_font.dart';
import '../../core/money.dart';
import '../../domain/report.dart';
import '../providers.dart';
import '../widgets/common.dart';
import '../widgets/period_selector.dart';
import '../widgets/ui_kit.dart';

/// Отчёт по аппарату за период: доход, привязанные расходы, рентабельность
/// (FEAT-04-01).
class MachineReportScreen extends ConsumerWidget {
  const MachineReportScreen({super.key, required this.machineId});

  final int machineId;

  void _export(
      BuildContext context, WidgetRef ref, String kind, MachineReport r) {
    final svc = ref.read(exportServiceProvider);
    shareFile(
      context,
      () => kind == 'pdf' ? svc.machinePdf(r) : svc.machineXlsx(r),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(machineReportProvider(machineId));
    final data = report.valueOrNull;

    return AppScaffold(
      title: 'Отчёт по аппарату',
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.ios_share),
          tooltip: 'Экспорт',
          enabled: data != null,
          onSelected: (v) => _export(context, ref, v, data!),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'pdf', child: Text('Экспорт в PDF')),
            PopupMenuItem(value: 'xlsx', child: Text('Экспорт в Excel')),
          ],
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const PeriodSelector(),
          const SizedBox(height: 12),
          report.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Text('Ошибка: $e'),
            data: (r) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.machine.name,
                          style: appFont(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: kBrown)),
                      const SizedBox(height: 4),
                      Text(r.machine.address,
                          style: appFont(fontSize: 13, color: kBrown)),
                      if (r.machine.terminalId != null)
                        Text('TID: ${r.machine.terminalId}',
                            style: appFont(
                                fontSize: 12,
                                color: kBrown.withValues(alpha: 0.7))),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GlassCard(
                  child: Column(
                    children: [
                      KeyValueRow(
                          'Доход (безналичный)', formatKopecks(r.income),
                          color: kIncomeColor),
                      KeyValueRow(
                          'Привязанные расходы', formatKopecks(r.expenses),
                          color: kExpenseColor),
                      const Divider(),
                      KeyValueRow(
                        'Рентабельность',
                        formatKopecks(r.profit),
                        bold: true,
                        color: r.profit >= 0 ? kIncomeColor : kExpenseColor,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Рентабельность = доход минус расходы, привязанные к этому '
                  'аппарату. Общие расходы (без привязки) сюда не входят.',
                  style: appFont(
                      fontSize: 12, color: kBrown.withValues(alpha: 0.7)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
