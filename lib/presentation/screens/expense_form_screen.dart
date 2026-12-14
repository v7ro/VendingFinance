import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../domain/entities.dart';
import '../providers.dart';
import '../widgets/common.dart';

/// Форма ввода расхода (раздел 6.3 ТЗ). Доход вводить нельзя (FEAT-02-02).
/// Новый расход: введённые данные сохраняются в черновике (NFR-06).
class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({super.key, this.editing});

  /// Редактируемый расход; null — создание нового.
  final Operation? editing;

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _note;
  int? _categoryId;
  int _machineId = 0; // 0 — без привязки к аппарату
  late DateTime _date;
  bool _dateTouched = false;
  bool _saving = false;

  bool get _isEdit => widget.editing != null;

  static String _fmtAmount(int kopecks) => kopecks % 100 == 0
      ? '${kopecks ~/ 100}'
      : (kopecks / 100).toStringAsFixed(2).replaceAll('.', ',');

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    if (e != null) {
      _amount = TextEditingController(text: _fmtAmount(e.amount));
      _note = TextEditingController(text: e.note);
      _categoryId = e.categoryId;
      _machineId = e.machineId ?? 0;
      _date = e.date;
    } else {
      final d = ref.read(expenseDraftProvider);
      _amount = TextEditingController(text: d.amount);
      _note = TextEditingController(text: d.note);
      _categoryId = d.categoryId;
      _machineId = d.machineId;
      _date = d.date ?? DateTime.now();
      _dateTouched = d.date != null;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _saveDraft() {
    if (_isEdit) return;
    ref.read(expenseDraftProvider.notifier).state = ExpenseDraft(
      categoryId: _categoryId,
      machineId: _machineId,
      amount: _amount.text,
      date: _dateTouched ? _date : null,
      note: _note.text,
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      locale: const Locale('ru'),
    );
    if (d == null) return;
    setState(() {
      _date = DateTime(d.year, d.month, d.day, _date.hour, _date.minute);
      _dateTouched = true;
    });
    _saveDraft();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(saveExpenseProvider)(Operation(
        id: widget.editing?.id,
        type: OpType.expense,
        amount: parseKopecks(_amount.text) ?? 0,
        date: _date,
        machineId: _machineId == 0 ? null : _machineId,
        categoryId: _categoryId,
        note: _note.text.trim(),
        source: OpSource.manual,
      ));
      if (!_isEdit) {
        ref.read(expenseDraftProvider.notifier).state = const ExpenseDraft();
      }
      bumpData(ref);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(
      context,
      title: 'Удалить расход?',
      text: 'Операция будет удалена, показатели пересчитаются.',
      ok: 'Удалить',
    );
    if (!ok) return;
    try {
      await ref.read(deleteOperationProvider)(widget.editing!.id!);
      bumpData(ref);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = ref.watch(categoriesProvider).valueOrNull;
    final allMachines = ref.watch(machinesProvider).valueOrNull;
    if (cats == null || allMachines == null) {
      return const AppScaffold(
        title: 'Расход',
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Для новых операций — только активные аппараты; при редактировании
    // сохраняем и текущий, даже если он деактивирован.
    final currentMachineId = widget.editing?.machineId;
    final machines = [
      for (final m in allMachines)
        if (m.isActive || m.id == currentMachineId) m,
    ];

    final categoryValue =
        cats.any((c) => c.id == _categoryId) ? _categoryId : null;
    final machineValue =
        (_machineId == 0 || machines.any((m) => m.id == _machineId))
            ? _machineId
            : 0;

    return AppScaffold(
      title: _isEdit ? 'Редактирование расхода' : 'Новый расход',
      actions: [
        if (_isEdit)
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Удалить',
            onPressed: _delete,
          ),
      ],
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DropdownButtonFormField<int>(
              initialValue: categoryValue,
              decoration: const InputDecoration(
                labelText: 'Категория *',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final c in cats)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              validator: (v) => v == null ? 'Выберите категорию' : null,
              onChanged: (v) {
                setState(() => _categoryId = v);
                _saveDraft();
              },
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              initialValue: machineValue,
              decoration: const InputDecoration(
                labelText: 'Аппарат',
                helperText: 'Необязательно. Без привязки — общий расход.',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(
                    value: 0, child: Text('Без привязки (общий расход)')),
                for (final m in machines)
                  DropdownMenuItem(
                    value: m.id,
                    child: Text(m.isActive ? m.name : '${m.name} (неактивен)'),
                  ),
              ],
              onChanged: (v) {
                setState(() => _machineId = v ?? 0);
                _saveDraft();
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _amount,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Сумма *',
                suffixText: '₽',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                final k = parseKopecks(v ?? '');
                return (k == null || k <= 0)
                    ? 'Введите корректную сумму (> 0)'
                    : null;
              },
              onChanged: (_) => _saveDraft(),
            ),
            const SizedBox(height: 14),
            InkWell(
              onTap: _pickDate,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Дата',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
                child: Text(formatDate(_date)),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _note,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Примечание',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => _saveDraft(),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16)),
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
  }
}
