import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:gestion_api/gestion_api.dart';

/// Ejecuta guardado CMS con feedback y sin cerrar el diálogo si falla.
Future<bool> runCmsSave(
  BuildContext context, {
  required Future<void> Function() action,
  String? successMessage,
}) async {
  try {
    await action();
    if (successMessage != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
    }
    return true;
  } on DioException catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(messageFromDio(error)), duration: const Duration(seconds: 5)),
      );
    }
    return false;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo completar la operación.')),
      );
    }
    return false;
  }
}