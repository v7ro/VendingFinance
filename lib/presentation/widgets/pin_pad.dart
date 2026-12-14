import 'package:flutter/material.dart';

import '../../core/app_font.dart';
import 'common.dart';

/// Цифровая клавиатура для ввода PIN-кода (4–6 цифр).
/// [onSubmit] возвращает текст ошибки или null, если всё хорошо.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.title,
    required this.onSubmit,
    this.subtitle,
    this.extra,
    this.initialError,
  });

  final String title;
  final String? subtitle;
  final Future<String?> Function(String pin) onSubmit;
  final Widget? extra;
  final String? initialError;

  static const minLength = 4;
  static const maxLength = 6;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _error = widget.initialError;
  }

  void _add(String d) {
    if (_busy || _pin.length >= PinPad.maxLength) return;
    setState(() {
      _pin += d;
      _error = null;
    });
  }

  void _back() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    if (_busy || _pin.length < PinPad.minLength) return;
    setState(() => _busy = true);
    final error = await widget.onSubmit(_pin);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
      _pin = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          const SizedBox(height: 32),
          Text(widget.title,
              textAlign: TextAlign.center,
              style: appFont(
                  fontSize: 20, fontWeight: FontWeight.w800, color: kBrown)),
          if (widget.subtitle != null) ...[
            const SizedBox(height: 6),
            Text(widget.subtitle!,
                textAlign: TextAlign.center,
                style: appFont(
                    fontSize: 13, color: kBrown.withValues(alpha: 0.7))),
          ],
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < PinPad.maxLength; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length
                        ? kBrown
                        : kBrown.withValues(alpha: 0.15),
                  ),
                ),
            ],
          ),
          SizedBox(
            height: 40,
            child: Center(
              child: Text(_error ?? '',
                  style: appFont(fontSize: 13, color: kExpenseColor)),
            ),
          ),
          Expanded(
            child: Center(
              child: SizedBox(
                width: 300,
                child: GridView.count(
                  shrinkWrap: true,
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9'])
                      _Key(label: d, onTap: () => _add(d)),
                    widget.extra ?? const SizedBox.shrink(),
                    _Key(label: '0', onTap: () => _add('0')),
                    _Key(icon: Icons.backspace_outlined, onTap: _back),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 24),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed:
                    _pin.length >= PinPad.minLength && !_busy ? _submit : null,
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16)),
                child: const Text('Продолжить'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({this.label, this.icon, required this.onTap});
  final String? label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.7),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Center(
          child: icon != null
              ? Icon(icon, color: kBrown)
              : Text(label!,
                  style: appFont(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: kBrown)),
        ),
      ),
    );
  }
}
