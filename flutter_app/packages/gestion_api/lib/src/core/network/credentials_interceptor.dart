import 'package:dio/dio.dart';

/// Envía las cookies del navegador (refresh token HttpOnly) en Flutter Web.
///
/// `BrowserHttpClientAdapter` lee esta opción oficial de Dio para adjuntar
/// las cookies en peticiones cross-origin. Debe estar en `BaseOptions` para
/// que AMBAS instancias (principal y de refresco) la transporten.
class CredentialsInterceptor extends Interceptor {
  const CredentialsInterceptor();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.extra['withCredentials'] = true;
    handler.next(options);
  }
}
