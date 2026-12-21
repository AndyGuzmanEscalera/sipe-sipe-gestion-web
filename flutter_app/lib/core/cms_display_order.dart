/// Etiquetas de orden para funcionarios (posición 1, 2, 3…).
///
/// La API almacena `display_order` desde 0; solo la capa de presentación suma 1.
int displayOrderFromStorage(dynamic value) {
  if (value == null) return 1;
  if (value is int) return value + 1;
  return (int.tryParse(value.toString()) ?? 0) + 1;
}

String displayOrderLabel(dynamic value, {String prefix = 'Orden'}) =>
    '$prefix ${displayOrderFromStorage(value)}';