import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_font.dart';
import '../../core/money.dart';
import '../../domain/report.dart';
import '../providers.dart';
import '../widgets/common.dart';
import '../widgets/period_selector.dart';
import '../widgets/ui_kit.dart';
import 'machine_report_screen.dart';

/// Сводный отчёт о движении денежных средств (FEAT-04-02, 04-03, 04-04).
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  void _export(
      BuildContext context, WidgetRef ref, String kind, SummaryReport r) {
    final svc = ref.read(exportServiceProvider);
    shareFile(
      context,
      () => kind == 'pdf' ? svc.summaryPdf(r) : svc.summaryXlsx(r),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(summaryReportProvider);
    final data = report.valueOrNull;

    return AppScaffold(
      title: 'Отчёты',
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
            data: (r) => _SummaryBody(report: r),
          ),
        ],
      ),
    );
  }
}

class _SummaryBody extends StatelessWidget {
  const _SummaryBody({required this.report});
  final SummaryReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final donut = {
      for (final l in r.expenseByCategory) l.category: kopecksToRub(l.amount),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          child: Column(
            children: [
              KeyValueRow('Доходы', formatKopecks(r.totalIncome),
                  color: kIncomeColor),
              KeyValueRow('Расходы', formatKopecks(r.totalExpense),
                  color: kExpenseColor),
              const Divider(),
              KeyValueRow(
                'Результат за период',
                formatKopecks(r.profit),
                bold: true,
                color: r.profit >= 0 ? kIncomeColor : kExpenseColor,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Доходы по аппаратам'),
              if (r.incomeByMachine.isEmpty)
                Text('Аппаратов нет',
                    style: appFont(fontSize: 13, color: kBrown)),
              for (final l in r.incomeByMachine)
                InkWell(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => MachineReportScreen(machineId: l.machine.id),
                    ),
                  ),
                  child: KeyValueRow(
                    l.machine.isActive
                        ? l.machine.name
                        : '${l.machine.name} (неактивен)',
                    formatKopecks(l.income),
                  ),
                ),
              const Divider(),
              KeyValueRow('Итого', formatKopecks(r.totalIncome), bold: true),
              const SizedBox(height: 4),
              Text('Нажмите на аппарат, чтобы открыть его отчёт.',
                  style: appFont(
                      fontSize: 11, color: kBrown.withValues(alpha: 0.6))),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (r.expenseByCategory.isEmpty) ...[
                const SectionTitle('Расходы по категориям'),
                Text('Расходов за период нет',
                    style: appFont(fontSize: 13, color: kBrown)),
              ] else ...[
                ExpenseDonut(expensesByCategory: donut),
                const SizedBox(height: 12),
                for (final l in r.expenseByCategory)
                  KeyValueRow(l.category, formatKopecks(l.amount)),
                const Divider(),
                KeyValueRow('Итого', formatKopecks(r.totalExpense), bold: true),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
