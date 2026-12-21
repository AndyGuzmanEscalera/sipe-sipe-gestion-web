import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sipe_sipe_gestion/core/datetime/la_paz_datetime.dart';
import 'package:sipe_sipe_gestion/shared/widgets/form/app_datetime_picker_field.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es_BO', null);
  });
  test('parseApiDateOnly roundtrip', () {
    final d = parseApiDateOnly('2026-03-15');
    expect(d, isNotNull);
    expect(formatApiDateOnly(d!), '2026-03-15');
    expect(formatDisplayDate(d), contains('15'));
  });

  test('La Paz datetime API format uses -04:00', () {
    final dt = LaPazDateTime(DateTime(2026, 3, 15), 14, 30);
    expect(dt.toApi(), '2026-03-15T14:30:00-04:00');
  });
}