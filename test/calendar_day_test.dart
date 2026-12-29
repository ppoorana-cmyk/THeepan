import 'package:flutter_test/flutter_test.dart';
import 'package:personal_health_records/widgets/form_helpers.dart';

void main() {
  test('a stored calendar date keeps its day in every time zone', () {
    final stored = DateTime.utc(2026, 11, 20);
    final local = localCalendarDay(stored);
    expect(local.isUtc, isFalse);
    expect([local.year, local.month, local.day], [2026, 11, 20]);
    // Round trip back to storage.
    expect(DateTime.utc(local.year, local.month, local.day), stored);
  });
}
