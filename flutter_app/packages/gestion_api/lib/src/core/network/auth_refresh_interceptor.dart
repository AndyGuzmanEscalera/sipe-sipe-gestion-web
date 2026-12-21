import 'package:dio/dio.dart';

import 'auth_interceptor.dart';
import 'auth_refresh_coordinator.dart';

/// Intercepta las respuestas 401 de endpoints protegidos y:
///
/// 1. Pide al [AuthRefreshCoordinator] que refresque (single-flight).
/// 2. Si el refresco funcionó, reintenta la petición original UNA vez con
///    el nuevo access token.
/// 3. Si el refresco falló, el coordinador ya limpió el token y avisó a la
///    aplicación; aquí sólo se propaga el error original.
///
/// Las peticiones a los endpoints de autenticación (`/auth/login`,
/// `/auth/refresh`, `/auth/logout`) NUNCA disparan otro refresco: eso
/// provocaría un bucle infinito de 401 → refresh → 401.
///
/// Usa [onResponse] porque el cliente fija `validateStatus` para que el 401
/// llegue como respuesta normal y no como excepción.
class AuthRefreshInterceptor extends Interceptor {
  AuthRefreshInterceptor({
    required Dio mainDio,
    required AuthRefreshCoordinator coordinator,
  })  : _mainDio = mainDio,
        _coordinator = coordinator;

  final Dio _mainDio;
  final AuthRefreshCoordinator _coordinator;

  static const _authPaths = <String>{
    '/api/admin/auth/login',
    '/api/admin/auth/refresh',
    '/api/admin/auth/logout',
  };

  @override
  Future<void> onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) async {
    final retried = await _retryIfUnauthorized(
      response.requestOptions,
      statusCode: response.statusCode,
    );
    if (retried != null) {
      handler.resolve(retried);
      return;
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final retried = await _retryIfUnauthorized(
      err.requestOptions,
      statusCode: err.response?.statusCode,
    );
    if (retried != null) {
      handler.resolve(retried);
      return;
    }
    handler.next(err);
  }

  Future<Response<dynamic>?> _retryIfUnauthorized(
    RequestOptions requestOptions, {
    required int? statusCode,
  }) async {
    final path = requestOptions.path;
    final isAuthEndpoint = _authPaths.any(path.endsWith);
    final retriedAlready =
        requestOptions.extra['__retried_after_refresh'] == true;

    if (statusCode != 401 || isAuthEndpoint || retriedAlready) {
      return null;
    }

    final generation =
        requestOptions.extra[AuthInterceptor.sessionGeneration] as int?;
    final newToken = await _coordinator.refresh(generation: generation);
    if (newToken == null || !_coordinator.isCurrent(generation)) {
      return null;
    }

    final retried = requestOptions
      ..headers['Authorization'] = 'Bearer $newToken'
      ..extra['__retried_after_refresh'] = true;

    try {
      return await _mainDio.fetch<dynamic>(retried);
    } on DioException {
      return null;
    }
  }
}
