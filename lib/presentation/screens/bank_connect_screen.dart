import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/app_font.dart';
import '../../domain/errors.dart';
import '../providers.dart';
import '../widgets/common.dart';

/// Подключение банковского счёта через OAuth 2.0 в WebView (FEAT-06-01).
/// Банковские токены остаются на backend и в приложение не попадают (NFR-10).
class BankConnectScreen extends ConsumerStatefulWidget {
  const BankConnectScreen({super.key});

  @override
  ConsumerState<BankConnectScreen> createState() => _BankConnectScreenState();
}

class _BankConnectScreenState extends ConsumerState<BankConnectScreen> {
  WebViewController? _controller;
  String? _error;
  bool _loading = true;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() {
      _error = null;
      _controller = null;
      _loading = true;
    });

    try {
      final uri = await ref.read(backendApiProvider).startBankAuth();
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(NavigationDelegate(
          onPageFinished: (url) {
            if (mounted) setState(() => _loading = false);
            _onUrl(url);
          },
          onWebResourceError: (error) {
            if (mounted && (error.isForMainFrame ?? true)) {
              setState(() => _error = 'Не удалось загрузить страницу банка');
            }
          },
        ))
        ..loadRequest(uri);

      if (!mounted) return;
      setState(() => _controller = controller);
    } on SyncException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Не удалось начать подключение');
    }
  }

  /// Банк вернул пользователя на callback backend — авторизация завершена.
  Future<void> _onUrl(String url) async {
    if (_done || !url.contains('/bank/oauth/callback')) return;

    _done = true;
    await ref.read(syncProvider.notifier).setConnected(true);
    if (!mounted) return;
    Navigator.of(context).pop(true);

    // Первая синхронизация сразу после подключения.
    ref.read(syncProvider.notifier).sync();
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (_error != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 48, color: kBrown),
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: appFont(fontSize: 14, color: kBrown),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _start,
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    } else if (_controller == null) {
      content = const Center(child: CircularProgressIndicator());
    } else {
      content = Stack(
        children: [
          WebViewWidget(controller: _controller!),
          if (_loading) const LinearProgressIndicator(),
        ],
      );
    }

    return AppScaffold(title: 'Подключение банка', body: content);
  }
}
