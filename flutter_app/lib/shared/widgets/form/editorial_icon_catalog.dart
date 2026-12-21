import 'package:flutter/material.dart';

/// Identificadores almacenados en backend (compatibles con `editorial-icons.ts` del Website).
class EditorialIconOption {
  const EditorialIconOption(this.id, this.label, this.previewIcon);
  final String id;
  final String label;
  final IconData previewIcon;
}

const editorialIconOptions = <EditorialIconOption>[
  EditorialIconOption('document', 'Documento', Icons.description_outlined),
  EditorialIconOption('building', 'Edificio municipal', Icons.account_balance_outlined),
  EditorialIconOption('users', 'Personas / Concejo', Icons.groups_outlined),
  EditorialIconOption('newspaper', 'Noticias', Icons.newspaper_outlined),
  EditorialIconOption('calendar', 'Calendario / eventos', Icons.calendar_month_outlined),
  EditorialIconOption('pin', 'Ubicación', Icons.place_outlined),
  EditorialIconOption('tourism', 'Turismo', Icons.landscape_outlined),
  EditorialIconOption('tramites', 'Trámites', Icons.assignment_outlined),
  EditorialIconOption('services', 'Servicios', Icons.build_outlined),
  EditorialIconOption('search', 'Buscar documento', Icons.search),
  EditorialIconOption('route', 'Hoja de ruta', Icons.route_outlined),
  EditorialIconOption('transparency', 'Transparencia', Icons.policy_outlined),
  EditorialIconOption('gallery', 'Galería', Icons.photo_library_outlined),
  EditorialIconOption('phone', 'Teléfono', Icons.phone_outlined),
  EditorialIconOption('mail', 'Correo', Icons.mail_outline),
  EditorialIconOption('external', 'Enlace externo', Icons.open_in_new),
  EditorialIconOption('download', 'Descargas', Icons.download_outlined),
  EditorialIconOption('info', 'Información', Icons.info_outline),
  EditorialIconOption('citizen', 'Atención ciudadana', Icons.support_agent_outlined),
  EditorialIconOption('chart', 'Indicadores', Icons.bar_chart_outlined),
  EditorialIconOption('clock', 'Horarios', Icons.schedule_outlined),
  EditorialIconOption('check', 'Confirmación', Icons.check_circle_outline),
];

String normalizeEditorialIconId(String? raw) {
  final id = (raw ?? '').trim().toLowerCase();
  if (editorialIconOptions.any((o) => o.id == id)) return id;
  return 'document';
}

EditorialIconOption editorialIconMeta(String? raw) {
  final id = normalizeEditorialIconId(raw);
  return editorialIconOptions.firstWhere((o) => o.id == id);
}