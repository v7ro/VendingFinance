import 'dart:math' as math;

import 'package:flutter/material.dart';


import '../models/transaction.dart';
import '../services/storage.dart';
import '../utils/app_font.dart';
import '../utils/format.dart';
import '../widgets/ui_kit.dart';
import 'add_transaction_screen.dart';
import 'machines_screen.dart';
import 'transactions_screen.dart';

/// Главный экран: мягкий градиент, узор «кофейные зёрна», состояние без
/// лишних данных. Демо-данные НЕ добавляются — приложение стартует пустым.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Демо-данные отключены. Если нужно показать примеры, раскомментируй:
    // Storage.instance.seedDemoData();
  }

  @override
  Widget build(BuildContext context) {
    final storage = Storage.instance;
    final recent = storage.transactions.take(4).toList();
    final machines = storage.machines;

    return Scaffold(
      // Переливающийся фон: три мягких кремово-кофейных оттенка.
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.6, -1.1),
            radius: 1.6,
            colors: [
              Color(0xFFFFF6EE),
              Color(0xFFF3E4D3),
              Color(0xFFE8D3BC),
            ],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: Stack(
          children: [
            // Узор «кофейные зёрна» на фоне.
            const Positioned.fill(child: CustomPaint(painter: _BeansPainter())),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  const _Header(),
                  const SizedBox(height: 20),
                  _BalanceCard(
                    profit: storage.totalProfit(),
                    income: storage.totalIncome(),
                    expense: storage.totalExpense(),
                  ),
                  const SizedBox(height: 16),
                  _ActionChips(
                    onIncome: () =>
                        _open(AddTransactionScreen(initialType: TxType.income)),
                    onExpense: () => _open(
                        AddTransactionScreen(initialType: TxType.expense)),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _MenuTile(
                          icon: Icons.local_cafe_rounded,
                          title: 'Аппараты',
                          subtitle: '${machines.length} шт.',
                          onTap: () => _open(const MachinesScreen()),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _MenuTile(
                          icon: Icons.receipt_long_rounded,
                          title: 'Операции',
                          subtitle: '${storage.transactions.length} записей',
                          onTap: () => _open(const TransactionsScreen()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  if (recent.isEmpty)
                    const _EmptyHint()
                  else ...[
                    Text(
                      'Последние операции',
                      style: appFont(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF3E2723),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...recent.map(
                      (t) => _TxTile(
                        transaction: t,
                        machineName:
                            _machineName(storage.machines, t.machineId),
                      ),
                    ),
                    const SizedBox(height: 28),
                    if (storage.totalExpense() > 0)
                      GlassCard(
                        child: ExpenseDonut(
                          expensesByCategory: storage.expensesByCategory(),
                        ),
                      )
                    else
                      const _EmptyHint(),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _machineName(List machines, int id) {
    if (id == 0) return 'Общий';
    for (final m in machines) {
      if (m.id == id) return m.name;
    }
    return '—';
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    setState(() {});
  }
}

/// Фоновый узор из стилизованных кофейных зёрен.
class _BeansPainter extends CustomPainter {
  const _BeansPainter();

  void _drawBean(Canvas canvas, Offset center, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    final outer = Paint()
      ..color = const Color(0xFF8D6E63).withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    final inner = Paint()
      ..color = const Color(0xFF8D6E63).withValues(alpha: 0.09)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    // Контур зерна.
    final rect = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-13, -8, 26, 16),
      const Radius.circular(8),
    );
    canvas.drawRRect(rect, outer);

    // Продольная «трещинка» зерна.
    final line = Path()
      ..moveTo(0, -7)
      ..quadraticBezierTo(3, 0, 0, 7);
    canvas.drawPath(line, inner);

    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    const spacingX = 66.0;
    const spacingY = 58.0;
    final offsetRow = spacingX / 2;

    var row = 0;
    for (var y = spacingY * 0.6; y < size.height; y += spacingY, row++) {
      final shift = row % 2 == 0 ? 0.0 : offsetRow;
      var col = 0;
      for (var x = spacingX * 0.4 + shift;
          x < size.width;
          x += spacingX, col++) {
        final angle = ((row * 7 + col * 13) % 6) * math.pi / 6 - math.pi / 2;
        _drawBean(canvas, Offset(x, y), angle * 0.4 + math.pi / 6);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Coffee Finance',
              style: appFont(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF3E2723),
              ),
            ),
            Text(
              'Учёт сети кофе-аппаратов',
              style: appFont(
                fontSize: 13,
                color: const Color(0xFF6D4C41).withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final double profit;
  final double income;
  final double expense;

  const _BalanceCard({
    required this.profit,
    required this.income,
    required this.expense,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7B5344), Color(0xFF4A2C21), Color(0xFF6B4234)],
          stops: [0.0, 0.55, 1.0],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3E2723).withValues(alpha: 0.30),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Чистая прибыль',
            style: appFont(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            formattedAmount(profit),
            style: appFont(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _MiniStat(
                  label: 'Выручка',
                  value: formattedAmount(income),
                  icon: Icons.trending_up_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MiniStat(
                  label: 'Расходы',
                  value: formattedAmount(expense),
                  icon: Icons.trending_down_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white70, size: 16),
              const SizedBox(width: 6),
              Text(
                label,
                style: appFont(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: appFont(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionChips extends StatelessWidget {
  final VoidCallback onIncome;
  final VoidCallback onExpense;

  const _ActionChips({required this.onIncome, required this.onExpense});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SoftActionChip(
            label: 'Доход',
            icon: Icons.add_rounded,
            colors: const [Color(0xFF8FAE8B), Color(0xFF5F8763)],
            onTap: onIncome,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SoftActionChip(
            label: 'Расход',
            icon: Icons.remove_rounded,
            colors: const [Color(0xFFC9846E), Color(0xFF9C5A46)],
            onTap: onExpense,
          ),
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFF8D6E63).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  color: const Color(0xFF5D4037),
                  size: 22,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: appFont(fontWeight: FontWeight.w700),
              ),
              Text(
                subtitle,
                style: appFont(
                  color: Colors.black.withValues(alpha: 0.5),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TxTile extends StatelessWidget {
  final Transaction transaction;
  final String machineName;

  const _TxTile({required this.transaction, required this.machineName});

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TxType.income;
    final amountColor =
        isIncome ? const Color(0xFF3E7C4F) : const Color(0xFFB0563B);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(15),
        radius: 18,
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFF8D6E63).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                CategoryIcon.of(transaction.category),
                color: const Color(0xFF5D4037),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    transaction.category,
                    style: appFont(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '$machineName • ${formatDate(transaction.date)}',
                    style: appFont(
                      color: Colors.black.withValues(alpha: 0.5),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              formattedAmount(transaction.amount),
              style: appFont(
                color: amountColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFF8D6E63).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.coffee_rounded,
              color: Color(0xFF5D4037),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'Операций пока нет.\nДобавьте доход или расход кнопками выше.',
              style: appFont(
                color: const Color(0xFF4E342E),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
