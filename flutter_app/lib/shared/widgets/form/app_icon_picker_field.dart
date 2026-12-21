import 'package:flutter/material.dart';

import 'app_form_field_style.dart';
import 'editorial_icon_catalog.dart';

/// Selector visual de icono editorial (sin escribir identificadores técnicos).
class AppIconPickerField extends FormField<String> {
  AppIconPickerField({
    required String initialValue,
    required ValueChanged<String> onChanged,
    super.key,
    String label = 'Icono',
    String? helperText,
  }) : super(
          initialValue: normalizeEditorialIconId(initialValue),
          validator: (v) => (v == null || v.isEmpty) ? 'Seleccione un icono.' : null,
          builder: (state) {
            final selected = editorialIconMeta(state.value);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    final picked = await showDialog<String>(
                      context: state.context,
                      builder: (ctx) => _IconPickerDialog(selected: selected.id),
                    );
                    if (picked != null) {
                      state.didChange(picked);
                      onChanged(picked);
                    }
                  },
                  child: InputDecorator(
                    decoration: AppFormFieldStyle.decoration(
                      label: label,
                      helperText: helperText ?? 'Se muestra en el sitio web como icono gráfico.',
                    ).copyWith(errorText: state.errorText),
                    child: Row(
                      children: [
                        Icon(selected.previewIcon, color: Theme.of(state.context).colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(child: Text(selected.label, style: AppFormFieldStyle.fieldText)),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        );
}

class _IconPickerDialog extends StatelessWidget {
  const _IconPickerDialog({required this.selected});
  final String selected;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Seleccionar icono'),
        content: SizedBox(
          width: 420,
          height: 420,
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.95,
            ),
            itemCount: editorialIconOptions.length,
            itemBuilder: (_, i) {
              final opt = editorialIconOptions[i];
              final active = opt.id == selected;
              return Material(
                color: active ? Theme.of(context).colorScheme.primaryContainer : Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.pop(context, opt.id),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(opt.previewIcon, size: 28),
                        const SizedBox(height: 6),
                        Text(
                          opt.label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ],
      );
}