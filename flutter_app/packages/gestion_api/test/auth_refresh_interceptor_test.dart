import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestion_api/src/core/network/auth_interceptor.dart';
import 'package:gestion_api/src/core/network/auth_refresh_coordinator.dart';
import 'package:gestion_api/src/core/network/auth_refresh_interceptor.dart';
import 'package:gestion_api/src/core/network/auth_token_store.dart';

void main() {
  group('AuthRefreshInterceptor', () {
    test('un 401 en una petición protegida refresca y reintenta una vez',
        () async {
      var originalCalls = 0;
      var retryCalls = 0;
      var refreshCalls = 0;

      final tokenStore = AuthTokenStore()..setAccessToken('expired-token');
      final coordinator = AuthRefreshCoordinator(
        refreshTokens: () async {
          refreshCalls++;
          return 'fresh-token';
        },
        tokenStore: tokenStore,
        onSessionEnded: () {},
      );

      final dio = Dio(BaseOptions(
        baseUrl: 'http://localhost',
        validateStatus: (status) => status != null && status < 600,
      ));
      dio.interceptors.add(AuthInterceptor(tokenStore: tokenStore));
      dio.interceptors.add(
        AuthRefreshInterceptor(mainDio: dio, coordinator: coordinator),
      );
      dio.httpClientAdapter = _SequentialAdapter(
        handler: (options) {
          if (options.extra['__retried_after_refresh'] == true) {
            retryCalls++;
            return _jsonResponse(
              200,
              {'id': 'u1', 'username': 'admin', 'is_active': true},
            );
          }
          if (options.path.endsWith('/api/admin/auth/me')) {
            originalCalls++;
            return _jsonResponse(401, {'detail': 'Token inválido'});
          }
          fail('Unexpected request: ${options.path}');
        },
      );

      final response = await dio.get('/api/admin/auth/me');

      expect(response.statusCode, 200);
      expect(response.data['username'], 'admin');
      expect(originalCalls, 1);
      expect(refreshCalls, 1);
      expect(retryCalls, 1);
      expect(tokenStore.accessToken, 'fresh-token');
    });

    test('los endpoints de autenticación nunca disparan un refresco', () async {
      var refreshCalls = 0;
      final tokenStore = AuthTokenStore()..setAccessToken('expired-token');
      final coordinator = AuthRefreshCoordinator(
        refreshTokens: () async {
          refreshCalls++;
          return 'fresh-token';
        },
        tokenStore: tokenStore,
        onSessionEnded: () {},
      );

      final dio = Dio(BaseOptions(
        baseUrl: 'http://localhost',
        validateStatus: (status) => status != null && status < 600,
      ));
      dio.interceptors.add(AuthInterceptor(tokenStore: tokenStore));
      dio.interceptors.add(
        AuthRefreshInterceptor(mainDio: dio, coordinator: coordinator),
      );
      dio.httpClientAdapter = _SequentialAdapter(
        handler: (options) => _jsonResponse(401, {'detail': 'Sesión inválida'}),
      );

      await dio.get('/api/admin/auth/refresh');

      expect(refreshCalls, 0);
    });

    test('no se reintenta más de una vez (sin bucle de 401)', () async {
      var calls = 0;
      var refreshCalls = 0;
      final tokenStore = AuthTokenStore()..setAccessToken('expired-token');
      final coordinator = AuthRefreshCoordinator(
        refreshTokens: () async {
          refreshCalls++;
          return 'fresh-token';
        },
        tokenStore: tokenStore,
        onSessionEnded: () {},
      );

      final dio = Dio(BaseOptions(
        baseUrl: 'http://localhost',
        validateStatus: (status) => status != null && status < 600,
      ));
      dio.interceptors.add(AuthInterceptor(tokenStore: tokenStore));
      dio.interceptors.add(
        AuthRefreshInterceptor(mainDio: dio, coordinator: coordinator),
      );
      dio.httpClientAdapter = _SequentialAdapter(
        handler: (options) {
          calls++;
          return _jsonResponse(401, {'detail': 'Token inválido'});
        },
      );

      final response = await dio.get('/api/admin/gaceta');

      expect(response.statusCode, 401);
      expect(calls, 2, reason: 'original + un único reintento');
      expect(refreshCalls, 1);
    });
  });
}

ResponseBody _jsonResponse(int status, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _SequentialAdapter implements HttpClientAdapter {
  _SequentialAdapter({required this.handler});

  final ResponseBody Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }
}
