import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_font.dart';
import '../providers.dart';
import '../widgets/common.dart';
import '../widgets/pin_pad.dart';
import '../widgets/ui_kit.dart';
import 'bank_connect_screen.dart';

/// Создание PIN-кода (4–6 цифр) с повторным вводом.
/// Используется при первом запуске и при смене PIN в настройках.
class SetupPinScreen extends StatefulWidget {
  const SetupPinScreen({
    super.key,
    required this.onCreated,
    this.canCancel = false,
  });

  final Future<void> Function(String pin) onCreated;
  final bool canCancel;

  @override
  State<SetupPinScreen> createState() => _SetupPinScreenState();
}

class _SetupPinScreenState extends State<SetupPinScreen> {
  String? _first;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final confirming = _first != null;
    return AppScaffold(
      title: widget.canCancel ? 'Смена PIN-кода' : null,
      body: PinPad(
        key: ValueKey('$confirming-$_error'),
        title: confirming ? 'Повторите PIN-код' : 'Придумайте PIN-код',
        subtitle: confirming
            ? null
            : 'От 4 до 6 цифр. Он защищает доступ к приложению.',
        initialError: _error,
        onSubmit: (pin) async {
          if (_first == null) {
            setState(() {
              _first = pin;
              _error = null;
            });
            return null;
          }
          if (pin != _first) {
            setState(() {
              _first = null;
              _error = 'PIN-коды не совпали. Попробуйте снова';
            });
            return null;
          }
          await widget.onCreated(pin);
          return null;
        },
      ),
    );
  }
}

/// Шаг первичной настройки: подключение банка (можно пропустить).
class SetupBankScreen extends ConsumerWidget {
  const SetupBankScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final connected = ref.watch(syncProvider).connected;
    return AppScaffold(
      title: 'Подключение банка',
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GlassCard(
              child: Column(
                children: [
                  const Icon(Icons.account_balance_rounded,
                      size: 48, color: kBrown),
                  const SizedBox(height: 12),
                  Text(
                    'Доходы поступают автоматически из банка и распределяются '
                    'по аппаратам по Terminal ID. Подключите банковский счёт '
                    'сейчас или сделайте это позже в настройках.',
                    textAlign: TextAlign.center,
                    style: appFont(fontSize: 14, color: kBrown),
                  ),
                  if (connected) ...[
                    const SizedBox(height: 12),
                    const Chip(
                      avatar: Icon(Icons.check_circle, color: kIncomeColor),
                      label: Text('Банк подключён'),
                    ),
                  ],
                ],
              ),
            ),
            const Spacer(),
            if (!connected)
              FilledButton.icon(
                icon: const Icon(Icons.link),
                label: const Text('Подключить банк'),
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16)),
                onPressed: () => Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const BankConnectScreen()),
                ),
              ),
            const SizedBox(height: 12),
            connected
                ? FilledButton(
                    style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16)),
                    onPressed: () =>
                        ref.read(gateProvider.notifier).finishSetup(),
                    child: const Text('Продолжить'),
                  )
                : OutlinedButton(
                    style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16)),
                    onPressed: () =>
                        ref.read(gateProvider.notifier).finishSetup(),
                    child: const Text('Пропустить'),
                  ),
          ],
        ),
      ),
    );
  }
}
