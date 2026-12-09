import 'package:flutter/material.dart';

import '../models/transaction.dart';
import '../services/storage.dart';
import '../utils/app_font.dart';
import '../widgets/ui_kit.dart';

class AddTransactionScreen extends StatefulWidget {
  final TxType initialType;
  const AddTransactionScreen({super.key, required this.initialType});

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  late TxType _type = widget.initialType;
  late int _machineId = Storage.instance.machines.isNotEmpty
      ? Storage.instance.machines.first.id
      : 0;
  late String _category = _type == TxType.income
      ? Transaction.incomeCategories.first
      : Transaction.machineExpenseCategories.first;

  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final machines = Storage.instance.machines;
    final categories = _type == TxType.income
        ? Transaction.incomeCategories
        : Transaction.machineExpenseCategories;

    return Scaffold(
      appBar: AppBar(
          title:
              Text(_type == TxType.income ? 'Добавить доход' : 'Добавить расход')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _TypeButton(
                  label: 'Доход',
                  icon: Icons.south_west_rounded,
                  selected: _type == TxType.income,
                  selectedColors: const [Color(0xFF5F8763), Color(0xFF8FAE8B)],
                  onTap: () => _setType(TxType.income),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _TypeButton(
                  label: 'Расход',
                  icon: Icons.north_east_rounded,
                  selected: _type == TxType.expense,
                  selectedColors: const [Color(0xFF9C5A46), Color(0xFFC9846E)],
                  onTap: () => _setType(TxType.expense),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: _machineId,
            decoration: const InputDecoration(labelText: 'Аппарат'),
            items: [
              if (_type == TxType.expense)
                const DropdownMenuItem(value: 0, child: Text('Общий расход')),
              ...machines.map(
                (m) => DropdownMenuItem(value: m.id, child: Text(m.name)),
              ),
            ],
            onChanged: (v) => setState(() => _machineId = v ?? 0),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Категория'),
            items: categories
                .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                .toList(),
            onChanged: (v) => setState(() => _category = v ?? _category),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Сумма'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _noteController,
            decoration:
                const InputDecoration(labelText: 'Комментарий (необязательно)'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _save,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  void _setType(TxType t) {
    setState(() {
      _type = t;
      _category = t == TxType.income
          ? Transaction.incomeCategories.first
          : Transaction.machineExpenseCategories.first;
    });
  }

  void _save() {
    final amount = double.tryParse(_amountController.text.replaceAll(',', '.'));
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Введите корректную сумму')));
      return;
    }
    Storage.instance.addTransaction(
      _type,
      _machineId,
      _category,
      amount,
      DateTime.now(),
      _noteController.text.trim(),
    );
    Navigator.pop(context);
  }
}

/// Кнопка выбора типа: доход / расход. Активная — градиентная, неактивная —
/// полупрозрачная «стеклянная».
class _TypeButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final List<Color> selectedColors;
  final VoidCallback onTap;

  const _TypeButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.selectedColors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: selected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: selectedColors,
                )
              : null,
          color: selected ? null : Colors.white.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? Colors.transparent
                : const Color(0xFF8D6E63).withValues(alpha: 0.35),
            width: 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? Colors.white : const Color(0xFF6D4C41),
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: appFont(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : const Color(0xFF5D4037),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
