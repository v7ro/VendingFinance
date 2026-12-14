import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_font.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import 'common.dart';

bool samePeriod(Period? a, Period? b) =>
    a != null &&
    b != null &&
    a.start == b.start &&
    a.endExclusive == b.endExclusive;

String periodTitle(Period? p) {
  if (p == null) return 'Всё время';
  final now = DateTime.now();
  if (samePeriod(p, Period.currentMonth(now))) return 'Текущий месяц';
  if (samePeriod(p, Period.previousMonth(now))) return 'Прошлый месяц';
  return p.label;
}

Future<Period?> pickCustomPeriod(BuildContext context) async {
  final now = DateTime.now();
  final r = await showDateRangePicker(
    context: context,
    firstDate: DateTime(now.year - 5),
    lastDate: DateTime(now.year + 1),
    locale: const Locale('ru'),
    helpText: 'Выберите период',
  );
  if (r == null) return null;
  return Period.custom(r.start, r.end);
}

/// Выбор периода отчёта: текущий месяц, прошлый месяц, произвольный (FEAT-04-05).
class PeriodSelector extends ConsumerWidget {
  const PeriodSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(reportPeriodProvider);
    final now = DateTime.now();
    final isCurrent = samePeriod(period, Period.currentMonth(now));
    final isPrevious = samePeriod(period, Period.previousMonth(now));
    final isCustom = !isCurrent && !isPrevious;

    void set(Period p) => ref.read(reportPeriodProvider.notifier).state = p;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Текущий месяц'),
              selected: isCurrent,
              onSelected: (_) => set(Period.currentMonth(now)),
            ),
            ChoiceChip(
              label: const Text('Прошлый месяц'),
              selected: isPrevious,
              onSelected: (_) => set(Period.previousMonth(now)),
            ),
            ChoiceChip(
              label: const Text('Диапазон…'),
              selected: isCustom,
              onSelected: (_) async {
                final p = await pickCustomPeriod(context);
                if (p != null) set(p);
              },
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(period.label,
            style: appFont(
                fontSize: 13, color: kBrown.withValues(alpha: 0.7))),
      ],
    );
  }
}
