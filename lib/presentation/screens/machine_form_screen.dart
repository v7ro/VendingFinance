import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities.dart';
import '../../domain/errors.dart';
import '../providers.dart';
import '../widgets/common.dart';

/// Добавление и редактирование аппарата (FEAT-01-02, 01-03, 01-06, 01-07).
class MachineFormScreen extends ConsumerStatefulWidget {
  const MachineFormScreen({super.key, this.machine});

  /// null — создание нового аппарата.
  final Machine? machine;

  @override
  ConsumerState<MachineFormScreen> createState() => _MachineFormScreenState();
}

class _MachineFormScreenState extends ConsumerState<MachineFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _tid;
  late bool _active;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final m = widget.machine;
    _name = TextEditingController(text: m?.name ?? '');
    _address = TextEditingController(text: m?.address ?? '');
    _tid = TextEditingController(text: m?.terminalId ?? '');
    _active = m?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _tid.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref.read(saveMachineProvider)(
        Machine(
          id: widget.machine?.id ?? 0,
          name: _name.text,
          address: _address.text,
          isActive: _active,
        ),
        terminalId: _tid.text,
      );
      bumpData(ref);
      if (mounted) Navigator.of(context).pop();
    } on DuplicateTerminalException catch (e) {
      // Предупреждение: TID уже занят другим аппаратом (FEAT-01-07).
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.warning_amber_rounded,
                color: kExpenseColor, size: 36),
            title: const Text('Терминал уже занят'),
            content: Text(e.toString()),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Понятно'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.machine != null;
    return AppScaffold(
      title: editing ? 'Редактирование аппарата' : 'Новый аппарат',
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Наименование *',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Введите наименование' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _address,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Адрес *',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Введите адрес' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _tid,
              decoration: const InputDecoration(
                labelText: 'Terminal ID (TID)',
                helperText: 'Идентификатор платёжного терминала из банка, '
                    'например T-1001. Пусто — не привязывать.',
                helperMaxLines: 2,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Аппарат активен'),
              subtitle: const Text(
                  'Неактивные аппараты не выбираются для новых операций'),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 16),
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
