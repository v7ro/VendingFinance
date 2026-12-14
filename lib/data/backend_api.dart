import 'package:dio/dio.dart';

import '../domain/entities.dart';
import '../domain/errors.dart';
import '../domain/repositories.dart';
import 'secure_store.dart';

/// Адрес backend. Для продакшна — только HTTPS (TLS 1.2+).
/// Задаётся при сборке: --dart-define=API_URL=https://example.com
/// (10.0.2.2 — это localhost хоста для Android-эмулятора).
const String kApiUrl =
    String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:8000');

/// Клиент backend: JWT (короткий access + refresh) и прокси к Bank API.
/// Банковские токены в приложение никогда не передаются (NFR-10).
class BackendApi implements BankGateway {
  BackendApi(this._store, {Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: kApiUrl,
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 30),
            ));

  final SecureStore _store;
  final Dio _dio;

  // ---------- авторизация ----------

  Future<void> _saveTokens(Map<String, dynamic> data) async {
    await _store.write(SecureStore.kAccess, data['access_token'] as String);
    await _store.write(SecureStore.kRefresh, data['refresh_token'] as String);
  }

  Future<void> _login() async {
    final user = await _store.read(SecureStore.kApiUser);
    final pass = await _store.read(SecureStore.kApiPass);
    if (user == null || pass == null) {
      final newUser = 'owner-${randomHex(6)}';
      final newPass = randomHex(16);
      final r = await _dio.post('/auth/register',
          data: {'username': newUser, 'password': newPass});
      await _store.write(SecureStore.kApiUser, newUser);
      await _store.write(SecureStore.kApiPass, newPass);
      await _saveTokens(r.data as Map<String, dynamic>);
      return;
    }
    final r = await _dio
        .post('/auth/login', data: {'username': user, 'password': pass});
    await _saveTokens(r.data as Map<String, dynamic>);
  }

  Future<void> _refreshOrLogin() async {
    final refresh = await _store.read(SecureStore.kRefresh);
    if (refresh != null) {
      try {
        final r =
            await _dio.post('/auth/refresh', data: {'refresh_token': refresh});
        await _saveTokens(r.data as Map<String, dynamic>);
        return;
      } on DioException {
        // refresh просрочен — входим заново
      }
    }
    await _login();
  }

  Future<Response<dynamic>> _send(String method, String path,
      {Object? data, bool retry = true}) async {
    var token = await _store.read(SecureStore.kAccess);
    if (token == null) {
      await _login();
      token = await _store.read(SecureStore.kAccess);
    }
    try {
      return await _dio.request<dynamic>(path,
          data: data,
          options: Options(
              method: method, headers: {'Authorization': 'Bearer $token'}));
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 && retry) {
        await _refreshOrLogin();
        return _send(method, path, data: data, retry: false);
      }
      rethrow;
    }
  }

  Future<Response<dynamic>> _call(String method, String path,
      {Object? data}) async {
    try {
      return await _send(method, path, data: data);
    } on DioException catch (e) {
      throw _map(e);
    }
  }

  SyncException _map(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return SyncException(
            'Нет соединения с сервером. Работаем с локальными данными.',
            offline: true);
      default:
        final data = e.response?.data;
        if (data is Map && data['detail'] is String) {
          return SyncException(data['detail'] as String);
        }
        return SyncException('Ошибка сервера (${e.response?.statusCode ?? '—'})');
    }
  }

  // ---------- банк ----------

  /// Ссылка на страницу авторизации банка (OAuth 2.0) для WebView.
  Future<Uri> startBankAuth() async {
    final r = await _call('POST', '/bank/oauth/start');
    return Uri.parse((r.data as Map)['url'] as String);
  }

  Future<bool> bankConnected() async {
    final r = await _call('GET', '/bank/status');
    return (r.data as Map)['connected'] == true;
  }

  /// Отзыв токена на backend.
  Future<void> disconnectBank() async {
    await _call('DELETE', '/bank/account');
  }

  @override
  Future<List<RemoteTransaction>> sync(
      Map<String, int> terminalToMachine) async {
    final r = await _call('POST', '/sync', data: {
      'mappings': [
        for (final e in terminalToMachine.entries)
          {'terminal_id': e.key, 'machine_id': e.value},
      ],
    });
    final list = (r.data as Map)['transactions'] as List;
    return [
      for (final t in list.cast<Map<String, dynamic>>())
        RemoteTransaction(
          externalId: t['external_id'] as String,
          terminalId: t['terminal_id'] as String,
          amount: t['amount'] as int,
          date: DateTime.parse(t['operation_date'] as String).toLocal(),
          description: (t['description'] as String?) ?? '',
        ),
    ];
  }
}
