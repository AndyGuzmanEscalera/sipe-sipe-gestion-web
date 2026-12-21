import 'package:dio/dio.dart';

import 'auth_token_store.dart';

/// Añade `Authorization: Bearer <access_token>` cuando hay token.
///
/// También marca la petición con la generación de sesión para que el
/// refresco pueda detectar si la sesión cambió mientras esperaba.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required this.tokenStore});

  final AuthTokenStore tokenStore;
  static const sessionGeneration = 'auth_session_generation';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra[sessionGeneration] = tokenStore.generation;
    final token = tokenStore.accessToken;
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}
