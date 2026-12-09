import 'package:flutter/material.dart';

import '../models/machine.dart';
import '../services/storage.dart';
import '../utils/format.dart';

class MachinesScreen extends StatefulWidget {
  const MachinesScreen({super.key});

  @override
  State<MachinesScreen> createState() => _MachinesScreenState();
}

class _MachinesScreenState extends State<MachinesScreen> {
  @override
  Widget build(BuildContext context) {
    final storage = Storage.instance;
    final machines = storage.machines;

    return Scaffold(
      appBar: AppBar(title: const Text('Аппараты')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addMachine,
        icon: const Icon(Icons.add),
        label: const Text('Аппарат'),
      ),
      body: machines.isEmpty
          ? const Center(child: Text('Нет аппаратов'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: machines.length,
              itemBuilder: (context, i) {
                final m = machines[i];
                final income = storage.machineIncome(m.id);
                final expense = storage.machineExpense(m.id);
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_cafe),
                    title: Text(m.name),
                    subtitle: Text(m.location),
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Выручка: ${formatRub(income)}',
                            style: const TextStyle(color: Colors.green)),
                        Text('Расходы: ${formatRub(expense)}',
                            style: const TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _addMachine() async {
    final nameController = TextEditingController();
    final locationController = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Новый аппарат'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(labelText: 'Название'),
            ),
            TextField(
              controller: locationController,
              decoration: const InputDecoration(labelText: 'Место установки'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Добавить'),
          ),
        ],
      ),
    );

    if (ok == true && nameController.text.trim().isNotEmpty) {
      Storage.instance
          .addMachine(nameController.text.trim(), locationController.text.trim());
      setState(() {});
    }
  }
}
