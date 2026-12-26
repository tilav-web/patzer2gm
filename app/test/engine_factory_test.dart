import 'package:flutter_test/flutter_test.dart';
import 'package:patzer2gm/engine_factory.dart';

void main() {
  test("dvijok kuchi protsessor va bo'sh xotiraga qarab belgilanadi", () {
    int threads(int cpu, EnginePower power) => power.threadsOf(cpu);
    expect([for (final p in EnginePower.values) threads(16, p)], [4, 8, 12]);
    expect([for (final p in EnginePower.values) threads(2, p)], [1, 1, 1]);

    const gb = 1024 * 1024 * 1024;
    expect(EnginePower.strong.hashMbFor(6 * gb), 1024);
    expect(EnginePower.strong.hashMbFor(2 * gb), 256);
    expect(EnginePower.strong.hashMbFor(null), 256);
    expect(EnginePower.normal.hashMbFor(6 * gb), 256);
  });
}
