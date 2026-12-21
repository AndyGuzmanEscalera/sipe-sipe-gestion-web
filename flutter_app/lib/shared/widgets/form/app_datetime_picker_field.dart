import 'package:flutter/material.dart';

import 'package:sipe_sipe_gestion/core/datetime/la_paz_datetime.dart';
import 'package:sipe_sipe_gestion/shared/widgets/form/app_form_field_style.dart';

class LaPazDateTime {
  LaPazDateTime(this.date, this.hour, this.minute);
  final DateTime date;
  final int hour;
  final int minute;

  static LaPazDateTime? fromApi(String? raw) {
    final dt = parseApiDateTimeLaPaz(raw);
    if (dt == null) return null;
    return LaPazDateTime(DateTime(dt.year, dt.month, dt.day), dt.hour, dt.minute);
  }

  String toApi() => formatApiDateTimeLaPaz(date, hour: hour, minute: minute);
}

/// Fecha y hora (24 h) en hora de La Paz.
class AppDateTimePickerField extends FormField<LaPazDateTime?> {
  AppDateTimePickerField({
    required LaPazDateTime? initialValue,
    required ValueChanged<LaPazDateTime?> onChanged,
    super.key,
    String dateLabel = 'Fecha',
    String timeLabel = 'Hora',
    bool required = true,
    bool allowClear = false,
  }) : super(
          initialValue: initialValue,
          validator: (value) {
            if (required && value == null) return 'Indique fecha y hora.';
            return null;
          },
          builder: (state) {
            final value = state.value;
            final dateText = value == null ? 'Sin fecha' : formatDisplayDate(value.date);
            final timeText = value == null
                ? '--:--'
                : '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dateLabel, style: AppFormFieldStyle.title),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final now = DateTime.now();
                            final current = value?.date ?? now;
                            final picked = await showDatePicker(
                              context: state.context,
                              initialDate: current,
                              firstDate: DateTime(2000),
                              lastDate: DateTime(now.year + 10),
                              locale: const Locale('es', 'BO'),
                            );
                            if (picked == null) return;
                            final next = LaPazDateTime(picked, value?.hour ?? 8, value?.minute ?? 0);
                            state.didChange(next);
                            onChanged(next);
                          },
                          icon: const Icon(Icons.calendar_today_outlined, size: 18),
                          label: Text(dateText),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: value == null
                              ? null
                              : () async {
                                  final picked = await showTimePicker(
                                    context: state.context,
                                    initialTime: TimeOfDay(hour: value.hour, minute: value.minute),
                                    helpText: timeLabel,
                                    cancelText: 'Cancelar',
                                    confirmText: 'Aceptar',
                                    builder: (context, child) {
                                      return MediaQuery(
                                        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
                                        child: child!,
                                      );
                                    },
                                  );
                                  if (picked == null) return;
                                  final next = LaPazDateTime(value.date, picked.hour, picked.minute);
                                  state.didChange(next);
                                  onChanged(next);
                                },
                          icon: const Icon(Icons.schedule, size: 18),
                          label: Text(timeText),
                        ),
                      ),
                      if (allowClear)
                        IconButton(
                          onPressed: value == null
                              ? null
                              : () {
                                  state.didChange(null);
                                  onChanged(null);
                                },
                          icon: const Icon(Icons.clear),
                        ),
                    ],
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