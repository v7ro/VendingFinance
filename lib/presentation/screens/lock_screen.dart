import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../providers.dart';
import '../widgets/common.dart';
import '../widgets/pin_pad.dart';

/// Экран блокировки: биометрия, а при её недоступности — PIN-код (NFR-08).
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _auth = LocalAuthentication();
  bool _bioAvailable = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initBio());
  }

  Future<void> _initBio() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final enrolled = await _auth.getAvailableBiometrics();
      if (!mounted) return;
      final ok = supported && enrolled.isNotEmpty;
      setState(() => _bioAvailable = ok);
      if (ok) await _authenticate();
    } catch (_) {
      // Биометрия недоступна — остаётся вход по PIN-коду.
    }
  }

  Future<void> _authenticate() async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Подтвердите личность для входа',
        options: const AuthenticationOptions(
            biometricOnly: true, stickyAuth: true),
      );
      if (ok && mounted) {
        ref.read(gateProvider.notifier).unlockByBiometrics();
      }
    } catch (_) {
      // Не распознали — пользователь вводит PIN.
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: PinPad(
        title: 'Введите PIN-код',
        subtitle: 'ВендингФинанс',
        onSubmit: (pin) async {
          final ok = await ref.read(gateProvider.notifier).unlockWithPin(pin);
          return ok ? null : 'Неверный PIN-код';
        },
        extra: _bioAvailable
            ? IconButton(
                icon: const Icon(Icons.fingerprint, size: 36, color: kBrown),
                tooltip: 'Войти по биометрии',
                onPressed: _authenticate,
              )
            : null,
      ),
    );
  }
}
