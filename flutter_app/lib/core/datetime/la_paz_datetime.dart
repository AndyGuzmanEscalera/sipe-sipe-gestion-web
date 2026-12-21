import 'package:intl/intl.dart';

/// Bolivia (La Paz) no usa horario de verano: UTC−4 fijo.
const Duration laPazUtcOffset = Duration(hours: -4);

final _displayDate = DateFormat('dd/MM/yyyy', 'es_BO');
final _displayTime = DateFormat('HH:mm', 'es_BO');

/// Fecha de calendario (sin hora) desde `AAAA-MM-DD` o inicio de ISO datetime.
DateTime? parseApiDateOnly(String? raw) {
  if (raw == null) return null;
  final text = raw.trim();
  if (text.isEmpty) return null;
  final head = text.length >= 10 ? text.substring(0, 10) : text;
  final parts = head.split('-');
  if (parts.length != 3) return null;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return null;
  final date = DateTime(y, m, d);
  if (date.year != y || date.month != m || date.day != d) return null;
  return date;
}

String formatApiDateOnly(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String formatDisplayDate(DateTime date) => _displayDate.format(date);

/// Interpreta un datetime de API en hora de La Paz (componentes locales).
DateTime? parseApiDateTimeLaPaz(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final parsed = DateTime.tryParse(raw.trim());
  if (parsed == null) return null;
  final utc = parsed.toUtc();
  final local = utc.add(laPazUtcOffset);
  return DateTime(local.year, local.month, local.day, local.hour, local.minute, local.second);
}

/// Serializa fecha+hora en La Paz como ISO 8601 con offset −04:00.
String formatApiDateTimeLaPaz(DateTime date, {required int hour, required int minute}) {
  final y = date.year.toString().padLeft(4, '0');
  final mo = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  final h = hour.toString().padLeft(2, '0');
  final mi = minute.toString().padLeft(2, '0');
  return '$y-$mo-${d}T$h:$mi:00-04:00';
}

String formatDisplayTime(DateTime dateTime) => _displayTime.format(dateTime);