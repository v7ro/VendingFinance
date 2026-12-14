import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/app_font.dart';

/// Полупрозрачная «стеклянная» карточка (frosted glass).
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.65),
              width: 1,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Мягкая полупрозрачная кнопка действия (доход / расход).
class SoftActionChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  const SoftActionChip({
    super.key,
    required this.label,
    required this.icon,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        borderRadius: BorderRadius.circular(18),
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: colors.last.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: appFont(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Круговая диаграмма расходов по категориям.
class ExpenseDonut extends StatelessWidget {
  final Map<String, double> expensesByCategory;

  const ExpenseDonut({super.key, required this.expensesByCategory});

  static const palette = [
    Color(0xFF7B4B3A), // какао — тёмно-коричневый
    Color(0xFF5F8763), // шалфей — приглушённый зелёный
    Color(0xFFD08C60), // карамель — тёплый оранжевый
    Color(0xFFA98FC1), // лаванда — мягкий фиолетовый
    Color(0xFFC9756F), // терракота — розово-красный
    Color(0xFF6B8FA3), // пыльно-синий
    Color(0xFFD9B36C), // горчица — жёлто-охристый
    Color(0xFF8FAE8B), // светло-зелёный
  ];

  @override
  Widget build(BuildContext context) {
    final entries = expensesByCategory.entries
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total =
        entries.fold<double>(0, (s, e) => s + e.value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Расходы по категориям',
          style: appFont(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF3E2723),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            SizedBox(
              width: 116,
              height: 116,
              child: total <= 0
                  ? const SizedBox.shrink()
                  : CustomPaint(
                      painter: _DonutPainter(
                        entries: entries,
                        total: total,
                        palette: palette,
                      ),
                    ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: entries.isEmpty || total <= 0
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < entries.length && i < 5; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: palette[i % palette.length],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    entries[i].key,
                                    style: appFont(fontSize: 13),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '${(entries[i].value / total * 100).round()}%',
                                  style: appFont(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF5D4037),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<MapEntry<String, double>> entries;
  final double total;
  final List<Color> palette;

  const _DonutPainter({
    required this.entries,
    required this.total,
    required this.palette,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final stroke = radius * 0.42;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    var start = -math.pi / 2;
    final gap = 0.03;
    for (var i = 0; i < entries.length; i++) {
      final sweep = entries[i].value / total * 2 * math.pi;
      paint.color = palette[i % palette.length];
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - stroke / 2),
        start + gap / 2,
        (sweep - gap).clamp(0.01, 2 * math.pi),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Иконки категорий операций (замена картинкам).
class CategoryIcon {
  static IconData of(String category) {
    final c = category.toLowerCase();
    if (c.contains('выручк') || c.contains('продаж')) {
      return Icons.savings_rounded;
    }
    if (c.contains('зёрн') || c.contains('зерн')) {
      return Icons.spa_rounded;
    }
    if (c.contains('стакан') || c.contains('крышк')) {
      return Icons.local_drink_rounded;
    }
    if (c.contains('молок')) {
      return Icons.water_drop_rounded;
    }
    if (c.contains('сахар')) {
      return Icons.bubble_chart_rounded;
    }
    if (c.contains('аренд')) {
      return Icons.store_rounded;
    }
    if (c.contains('ремонт') || c.contains('сервис')) {
      return Icons.build_rounded;
    }
    if (c.contains('транспорт') || c.contains('доставк')) {
      return Icons.local_shipping_rounded;
    }
    if (c.contains('закупк') || c.contains('товар')) {
      return Icons.shopping_basket_rounded;
    }
    if (c.contains('фискал') || c.contains('касс')) {
      return Icons.point_of_sale_rounded;
    }
    if (c.contains('электр') || c.contains('коммунал')) {
      return Icons.bolt_rounded;
    }
    if (c.contains('налог') || c.contains('взнос')) {
      return Icons.receipt_long_rounded;
    }
    if (c.contains('зарплат')) {
      return Icons.badge_rounded;
    }
    return Icons.category_rounded;
  }
}
