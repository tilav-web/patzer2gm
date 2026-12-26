import 'package:flutter_test/flutter_test.dart';
import 'package:patzer2gm/formatting.dart';

void main() {
  test("kun va oy nomi o'zbekcha", () {
    final now = DateTime(2026, 3, 1, 0, 30);
    expect(formatDay(DateTime(2026, 3, 1, 0, 5), now: now), 'Bugun 00:05');
    expect(formatDay(DateTime(2026, 2, 28, 23, 59), now: now), 'Kecha 23:59');
    expect(formatDay(DateTime(2026, 2, 27, 9, 5), now: now), '27-fevral 09:05');
    expect(formatMonth(DateTime(2025, 12, 31)), 'Dekabr 2025');
  });
}
