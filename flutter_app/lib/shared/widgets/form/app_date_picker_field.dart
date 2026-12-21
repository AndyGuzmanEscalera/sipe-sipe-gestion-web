import 'package:flutter/material.dart';

import 'package:sipe_sipe_gestion/core/datetime/la_paz_datetime.dart';
import 'package:sipe_sipe_gestion/shared/widgets/form/app_form_field_style.dart';

/// Selector de fecha con calendario (sin escribir ISO manualmente).
class AppDatePickerField extends FormField<DateTime?> {
  AppDatePickerField({
    required DateTime? initialValue,
    required ValueChanged<DateTime?> onChanged,
    super.key,
    String label = 'Fecha',
    String? helperText,
    bool required = true,
    DateTime? firstDate,
    DateTime? lastDate,
  }) : super(
          initialValue: initialValue,
          validator: (value) {
            if (required && value == null) return 'Seleccione una fecha.';
            return null;
          },
          builder: (state) {
            final value = state.value;
            final text = value == null ? 'Sin fecha' : formatDisplayDate(value);
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppFormFieldStyle.title),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: state.context,
                              initialDate: value ?? now,
                              firstDate: firstDate ?? DateTime(2000),
                              lastDate: lastDate ?? DateTime(now.year + 5),
                              locale: const Locale('es', 'BO'),
                              helpText: 'Seleccionar fecha',
                              cancelText: 'Cancelar',
                              confirmText: 'Aceptar',
                            );
                            if (picked != null) {
                              state.didChange(picked);
                              onChanged(picked);
                            }
                          },
                          icon: const Icon(Icons.calendar_today_outlined, size: 20),
                          label: Text(text),
                        ),
                      ),
                      if (!required) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Quitar fecha',
                          onPressed: value == null
                              ? null
                              : () {
                                  state.didChange(null);
                                  onChanged(null);
                                },
                          icon: const Icon(Icons.clear),
                        ),
                      ],
                    ],
                  ),
                  if (helperText != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(helperText, style: Theme.of(state.context).textTheme.bodySmall),
                    ),
                  if (state.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(state.errorText!, style: TextStyle(color: Theme.of(state.context).colorScheme.error)),
                    ),
                ],
              ),
            );
          },
        );
}