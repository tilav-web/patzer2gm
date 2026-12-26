import 'dart:io';

import 'package:patzer2gm/device_status.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("Windows holati o'qiladi", () async {
    final status = await readDeviceStatus();
    expect(status.freeBytes, greaterThan(0));
    expect(status.memoryBytes, greaterThan(1 << 30));
    expect(status.availableMemoryBytes, lessThan(status.memoryBytes!));
    expect(status.battery, anyOf(isNull, inInclusiveRange(0, 100)));
  }, skip: !Platform.isWindows);

  test("quvvatlanayotgan qurilma ogohlantirilmaydi", () {
    expect(const DeviceStatus(battery: 5).batteryAtMost(5), isTrue);
    expect(
      const DeviceStatus(battery: 5, charging: true).batteryAtMost(5),
      isFalse,
    );
    expect(const DeviceStatus().batteryAtMost(5), isFalse);
  });
}
