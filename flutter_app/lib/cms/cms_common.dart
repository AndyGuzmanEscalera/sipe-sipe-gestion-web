import 'package:flutter/material.dart';

InputDecoration cmsField(String label) => InputDecoration(labelText: label, border: const OutlineInputBorder());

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
            Align(alignment: Alignment.centerLeft, child: FilledButton.icon(onPressed: onNew, icon: const Icon(Icons.add), label: Text('Nuevo – $title'))),
            const SizedBox(height: 12),
            Expanded(child: child),
          ],
        ),
      );
}

class CmsSimpleList extends StatelessWidget {
  const CmsSimpleList({required this.items, required this.onEdit, required this.onToggle, super.key});
  final List<dynamic> items;
  final void Function(Map) onEdit;
  final Future<void> Function(Map) onToggle;
  @override
  Widget build(BuildContext context) => ListView.separated(
        itemCount: items.length,
        separatorBuilder: (_, __) => const Divider(),
        itemBuilder: (_, i) {
          final m = items[i] as Map;
          return ListTile(
            title: Text(m['title'] as String? ?? m['name'] as String? ?? m['label'] as String? ?? ''),
            subtitle: Text(m['is_published'] == true ? 'Publicado' : 'Borrador'),
            trailing: Wrap(
              spacing: 4,
              children: [
                IconButton(icon: const Icon(Icons.edit), onPressed: () => onEdit(m)),
                IconButton(icon: const Icon(Icons.publish), onPressed: () => onToggle(m)),
              ],
            ),
          );
        },
      );
}