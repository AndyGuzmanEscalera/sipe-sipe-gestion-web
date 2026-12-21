String? cmsRequiredText(String? value, {String message = 'Campo obligatorio.'}) {
  if (value == null || value.trim().isEmpty) return message;
  return null;
}

String? cmsNonNegativeInt(String? value, {String message = 'Indique un número entero mayor o igual a cero.'}) {
  if (value == null || value.trim().isEmpty) return message;
  final n = int.tryParse(value.trim());
  if (n == null || n < 0) return message;
  return null;
}

String? cmsOptionalNonNegativeInt(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final n = int.tryParse(value.trim());
  if (n == null || n < 0) return 'Indique un número válido mayor o igual a cero.';
  return null;
}

String? cmsMaxLength(String? value, int max, {String? message}) {
  if (value != null && value.length > max) {
    return message ?? 'Máximo $max caracteres.';
  }
  return null;
}