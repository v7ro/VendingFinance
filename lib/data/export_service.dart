import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/money.dart';
import '../domain/report.dart';

/// Экспорт отчётов в PDF и XLSX (кириллица: Roboto вшит в assets).
class ExportService {
  static String _money(int kopecks) {
    final f = NumberFormat('#,##0.00', 'ru_RU').format(kopecks / 100);
    return '${f.replaceAll(RegExp('[\u00a0\u202f]'), ' ')} руб.';
  }

  Future<File> _write(String name, List<int> bytes) async {
    final dir = await getTemporaryDirectory();
    final ts = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final dot = name.lastIndexOf('.');
    final file =
        File(p.join(dir.path, '${name.substring(0, dot)}_$ts${name.substring(dot)}'));
    return file.writeAsBytes(bytes, flush: true);
  }

  Future<pw.Document> _doc() async {
    final regular =
        pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf'));
    final bold =
        pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf'));
    return pw.Document(theme: pw.ThemeData.withFont(base: regular, bold: bold));
  }

  // ---------- по аппарату ----------

  Future<File> machinePdf(MachineReport r) async {
    final doc = await _doc();
    doc.addPage(pw.MultiPage(build: (_) => [
          pw.Header(level: 0, child: pw.Text('Отчёт по аппарату')),
          pw.Text('Аппарат: ${r.machine.name}'),
          pw.Text('Адрес: ${r.machine.address}'),
          pw.Text('Период: ${r.period.label}'),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: ['Показатель', 'Сумма'],
            data: [
              ['Доход (безналичный)', _money(r.income)],
              ['Привязанные расходы', _money(r.expenses)],
              ['Рентабельность', _money(r.profit)],
            ],
          ),
        ]));
    return _write('machine_report.pdf', await doc.save());
  }

  Future<File> machineXlsx(MachineReport r) async {
    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'Аппарат');
    final s = excel['Аппарат'];
    s.appendRow([TextCellValue('Отчёт по аппарату')]);
    s.appendRow([TextCellValue('Аппарат'), TextCellValue(r.machine.name)]);
    s.appendRow([TextCellValue('Адрес'), TextCellValue(r.machine.address)]);
    s.appendRow([TextCellValue('Период'), TextCellValue(r.period.label)]);
    s.appendRow([TextCellValue('')]);
    s.appendRow([TextCellValue('Показатель'), TextCellValue('Сумма, руб.')]);
    s.appendRow([
      TextCellValue('Доход (безналичный)'),
      DoubleCellValue(kopecksToRub(r.income))
    ]);
    s.appendRow([
      TextCellValue('Привязанные расходы'),
      DoubleCellValue(kopecksToRub(r.expenses))
    ]);
    s.appendRow([
      TextCellValue('Рентабельность'),
      DoubleCellValue(kopecksToRub(r.profit))
    ]);
    return _write('machine_report.xlsx', excel.encode()!);
  }

  // ---------- сводный ----------

  Future<File> summaryPdf(SummaryReport r) async {
    final doc = await _doc();
    doc.addPage(pw.MultiPage(build: (_) => [
          pw.Header(level: 0, child: pw.Text('Сводный отчёт о движении денежных средств')),
          pw.Text('Период: ${r.period.label}'),
          pw.SizedBox(height: 12),
          pw.Text('Доходы по аппаратам',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.TableHelper.fromTextArray(
            headers: ['Аппарат', 'Адрес', 'Доход'],
            data: [
              for (final l in r.incomeByMachine)
                [l.machine.name, l.machine.address, _money(l.income)],
              ['Итого', '', _money(r.totalIncome)],
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Text('Расходы по категориям',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
          pw.TableHelper.fromTextArray(
            headers: ['Категория', 'Сумма'],
            data: [
              for (final l in r.expenseByCategory)
                [l.category, _money(l.amount)],
              ['Итого', _money(r.totalExpense)],
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Text('Результат за период: ${_money(r.profit)}',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        ]));
    return _write('summary_report.pdf', await doc.save());
  }

  Future<File> summaryXlsx(SummaryReport r) async {
    final excel = Excel.createExcel();
    excel.rename('Sheet1', 'Сводный');
    final s = excel['Сводный'];
    s.appendRow([TextCellValue('Сводный отчёт о движении денежных средств')]);
    s.appendRow([TextCellValue('Период'), TextCellValue(r.period.label)]);
    s.appendRow([TextCellValue('')]);
    s.appendRow([TextCellValue('Доходы по аппаратам')]);
    s.appendRow([
      TextCellValue('Аппарат'),
      TextCellValue('Адрес'),
      TextCellValue('Доход, руб.')
    ]);
    for (final l in r.incomeByMachine) {
      s.appendRow([
        TextCellValue(l.machine.name),
        TextCellValue(l.machine.address),
        DoubleCellValue(kopecksToRub(l.income)),
      ]);
    }
    s.appendRow([
      TextCellValue('Итого'),
      TextCellValue(''),
      DoubleCellValue(kopecksToRub(r.totalIncome))
    ]);
    s.appendRow([TextCellValue('')]);
    s.appendRow([TextCellValue('Расходы по категориям')]);
    s.appendRow([TextCellValue('Категория'), TextCellValue('Сумма, руб.')]);
    for (final l in r.expenseByCategory) {
      s.appendRow(
          [TextCellValue(l.category), DoubleCellValue(kopecksToRub(l.amount))]);
    }
    s.appendRow([
      TextCellValue('Итого'),
      DoubleCellValue(kopecksToRub(r.totalExpense))
    ]);
    s.appendRow([TextCellValue('')]);
    s.appendRow([
      TextCellValue('Результат за период'),
      DoubleCellValue(kopecksToRub(r.profit))
    ]);
    return _write('summary_report.xlsx', excel.encode()!);
  }
}
