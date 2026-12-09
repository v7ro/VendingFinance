import 'package:flutter/material.dart';

import '../models/transaction.dart';
import '../services/storage.dart';
import '../utils/format.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final storage = Storage.instance;
    final transactions = storage.transactions;
    final machines = storage.machines;

    return Scaffold(
      appBar: AppBar(title: const Text('Все операции')),
      body: transactions.isEmpty
          ? const Center(child: Text('Операций пока нет'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: transactions.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final t = transactions[i];
                final isIncome = t.type == TxType.income;
                String machineName = 'Общий';
                for (final m in machines) {
                  if (m.id == t.machineId) machineName = m.name;
                }
                return Card(
                  child: ListTile(
                    leading: Icon(
                      isIncome ? Icons.south_west : Icons.north_east,
                      color: isIncome ? Colors.green : Colors.red,
                    ),
                    title: Text(t.category),
                    subtitle: Text('$machineName • ${formatDate(t.date)}'
                        '${t.note.isNotEmpty ? ' • ${t.note}' : ''}'),
                    trailing: Text(
                      formattedAmount(t.amount),
                      style: TextStyle(
                        color: isIncome ? Colors.green : Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
