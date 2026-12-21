import 'package:dio/dio.dart';

/// Mensaje legible en español a partir de un error HTTP.
String messageFromDio(DioException error) {
  final status = error.response?.statusCode;
  final data = error.response?.data;
  if (data is Map && data['detail'] != null) {
    final detail = data['detail'];
    if (detail is String && detail.trim().isNotEmpty) {
      return detail;
    }
    if (detail is List && detail.isNotEmpty) {
      final messages = <String>[];
      for (final entry in detail) {
        if (entry is Map) {
          final loc = entry['loc'];
          final msg = entry['msg']?.toString();
          if (msg != null && msg.isNotEmpty) {
            if (loc is List && loc.isNotEmpty) {
              messages.add('${loc.last}: $msg');
            } else {
              messages.add(msg);
            }
          }
        }
      }
      if (messages.isNotEmpty) return messages.take(3).join('\n');
    }
  }
  if (status == 400) return 'La solicitud no es válida. Revise los datos ingresados.';
  if (status == 401) return 'Su sesión expiró. Vuelva a iniciar sesión.';
  if (status == 403) return 'No tiene permiso para realizar esta acción.';
  if (status == 404) return 'No se encontró el registro solicitado.';
  if (status == 409) return 'El registro ya existe o entra en conflicto con otro.';
  if (status == 422) return 'Revise los campos del formulario.';
  if (status == 429) return 'Demasiadas solicitudes. Espere un momento e intente de nuevo.';
  if (status != null && status >= 500) {
    return 'Error en el servidor. Intente nuevamente en unos minutos.';
  }
  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.connectionError:
      return 'No se pudo conectar con el servidor. Verifique la red.';
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.sendTimeout:
      return 'El servidor tardó demasiado en responder.';
    case DioExceptionType.badCertificate:
      return 'El certificado del servidor no es válido.';
    default:
      return 'Ocurrió un error inesperado. Intente nuevamente.';
  }
}