import 'dart:io';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_font.dart';
import '../../domain/entities.dart';
import '../../domain/errors.dart';

const kBrown = Color(0xFF3E2723);
const kIncomeColor = Color(0xFF3E7C4F);
const kExpenseColor = Color(0xFFB0563B);

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

void showError(BuildContext context, Object e) {
  final known = e is ValidationException ||
      e is DuplicateTerminalException ||
      e is CategoryInUseException ||
      e is ReadOnlyOperationException ||
      e is SyncException;
  showMessage(context, known ? e.toString() : 'Произошла ошибка: $e');
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String text,
  String ok = 'Да',
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r == true;
}

/// Создаёт файл и открывает системное меню «Поделиться».
Future<void> shareFile(
    BuildContext context, Future<File> Function() make) async {
  try {
    final f = await make();
    await Share.shareXFiles([XFile(f.path)]);
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

Machine? findMachine(List<Machine> list, int? id) {
  if (id == null) return null;
  for (final m in list) {
    if (m.id == id) return m;
  }
  return null;
}

/// Экран с мягким градиентным фоном в стиле приложения.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    this.title,
    this.actions,
    required this.body,
    this.fab,
  });

  final String? title;
  final List<Widget>? actions;
  final Widget body;
  final Widget? fab;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-0.6, -1.1),
          radius: 1.6,
          colors: [Color(0xFFFFF6EE), Color(0xFFF3E4D3), Color(0xFFE8D3BC)],
          stops: [0.0, 0.55, 1.0],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: title == null
            ? null
            : AppBar(
                title: Text(title!,
                    style: appFont(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: kBrown)),
                actions: actions,
              ),
        floatingActionButton: fab,
        body: body,
      ),
    );
  }
}

/// Строка «название — значение» для отчётов.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow(this.label, this.value,
      {super.key, this.bold = false, this.color});
  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = appFont(
      fontSize: 14,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: color ?? kBrown,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 8),
        child: Text(text,
            style: appFont(
                fontSize: 16, fontWeight: FontWeight.w800, color: kBrown)),
      );
}
