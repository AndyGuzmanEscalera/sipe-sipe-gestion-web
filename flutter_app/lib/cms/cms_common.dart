import 'package:flutter/material.dart';
import 'package:sipe_sipe_gestion/core/cms_display_order.dart';
import 'package:sipe_sipe_gestion/shared/widgets/app_action_icon_button.dart';

import 'cms_save.dart';

/// Separación vertical estándar entre campos en diálogos CMS.
const Widget cmsFieldGap = SizedBox(height: 12);

InputDecoration cmsField(String label, {String? helper, bool required = false}) =>
    InputDecoration(
      labelText: required ? '$label *' : label,
      helperText: helper,
      border: const OutlineInputBorder(),
    );

class CmsScaffold extends StatelessWidget {
  const CmsScaffold({required this.title, required this.onNew, required this.child, super.key});
  final String title;
  final VoidCallback onNew;
  final Widget child;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: onNew,
                icon: const Icon(Icons.add),
                label: Text('Nuevo – $title'),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: child),
          ],
        ),
      );
}

class CmsSimpleList extends StatelessWidget {
  const CmsSimpleList({
    required this.items,
    required this.onEdit,
    required this.onToggle,
    this.orderKey = 'display_order',
    this.onReorder,
    this.subtitleFor,
    this.shrinkWrap = false,
    super.key,
  });
  final List<dynamic> items;
  final void Function(Map) onEdit;
  final Future<void> Function(Map) onToggle;
  final String orderKey;
  final Future<void> Function(List<Map> reordered)? onReorder;
  final String Function(Map item)? subtitleFor;
  final bool shrinkWrap;

  Future<void> _move(BuildContext context, int index, int delta) async {
    if (onReorder == null) return;
    final next = index + delta;
    if (next < 0 || next >= items.length) return;
    final sorted = items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final row = sorted.removeAt(index);
    sorted.insert(next, row);
    await runCmsSave(context, action: () => onReorder!(sorted), successMessage: 'Orden actualizado.');
  }

  @override
  Widget build(BuildContext context) => ListView.separated(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
        itemCount: items.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final m = items[i] as Map;
          final title = m['title'] as String? ?? m['name'] as String? ?? m['label'] as String? ?? '';
          final order = m[orderKey] ?? m['sort_order'];
          final published = m['is_published'] == true;
          final subtitle = subtitleFor?.call(m) ??
              '${published ? 'Publicado' : 'Borrador'}${order != null ? ' · ${displayOrderLabel(order)}' : ''}';
          return ListTile(
            title: Text(title),
            subtitle: Text(subtitle),
            trailing: Wrap(
              spacing: 0,
              children: [
                if (onReorder != null) ...[
                  AppActionIconButton(
                    icon: Icons.arrow_upward,
                    tooltip: 'Subir posición',
                    onPressed: i == 0 ? null : () => _move(context, i, -1),
                  ),
                  AppActionIconButton(
                    icon: Icons.arrow_downward,
                    tooltip: 'Bajar posición',
                    onPressed: i >= items.length - 1 ? null : () => _move(context, i, 1),
                  ),
                ],
                AppActionIconButton(
                  icon: Icons.edit_outlined,
                  tooltip: 'Editar',
                  onPressed: () => onEdit(m),
                ),
                PublishToggleIconButton(
                  published: published,
                  onPressed: () => onToggle(m),
                ),
              ],
            ),
          );
        },
      );
}

/// Etiqueta de sección web para enlaces editoriales.
String editorialSectionPublicLabel(String section) => switch (section) {
      'hero_shortcut' => 'Inicio → accesos rápidos',
      'correspondence_query' => 'Consulta hoja de ruta',
      'services' => 'Servicios (footer / trámites)',
      'topbar' => 'Barra superior',
      'transparency' => 'Transparencia',
      'external' => 'Enlaces externos',
      _ => section,
    };