import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

/// Qurilma holati. Aniqlab bo'lmagan qiymat `null`.
class DeviceStatus {
  const DeviceStatus({
    this.battery,
    this.charging = false,
    this.freeBytes,
    this.memoryBytes,
    this.availableMemoryBytes,
  });

  /// Zaryad, foiz. Batareyasiz kompyuterda `null`.
  final int? battery;
  final bool charging;

  /// Diskdagi bo'sh joy.
  final int? freeBytes;

  /// Operativ xotira hajmi.
  final int? memoryBytes;

  /// Shundan hozir bo'sh turgani. Faqat Windows'da.
  final int? availableMemoryBytes;

  bool batteryAtMost(int percent) =>
      !charging && battery != null && battery! <= percent;
}

typedef DeviceStatusReader = Future<DeviceStatus> Function();

const _channel = MethodChannel('patzer2gm/device');

/// Holat faqat ogohlantirish uchun: o'qib bo'lmasa, tahlil to'sib qo'yilmaydi.
Future<DeviceStatus> readDeviceStatus() async {
  if (Platform.isWindows) return _readWindows();
  try {
    final values = await _channel.invokeMapMethod<String, Object?>('status');
    return DeviceStatus(
      battery: values?['battery'] as int?,
      charging: values?['charging'] as bool? ?? false,
      freeBytes: values?['freeBytes'] as int?,
      memoryBytes: values?['memoryBytes'] as int?,
    );
  } on PlatformException {
    return const DeviceStatus();
  } on MissingPluginException {
    return const DeviceStatus();
  }
}

/// Uzoq tahlil paytida telefon ekrani o'chsa, tizim ilovani to'xtatib qo'yadi.
Future<void> keepScreenOn(bool on) async {
  if (Platform.isWindows) return;
  try {
    await _channel.invokeMethod<void>('keepScreenOn', on);
  } on PlatformException {
    // Tahlil ekran yoniq turganicha davom etadi.
  } on MissingPluginException {
    // Testlarda.
  }
}

/// `SYSTEM_POWER_STATUS`.
final class _PowerStatus extends Struct {
  @Uint8()
  external int acLine;
  @Uint8()
  external int batteryFlag;
  @Uint8()
  external int batteryPercent;
  @Uint8()
  external int systemStatus;
  @Uint32()
  external int lifeTime;
  @Uint32()
  external int fullLifeTime;
}

/// `MEMORYSTATUSEX`.
final class _MemoryStatus extends Struct {
  @Uint32()
  external int length;
  @Uint32()
  external int load;
  @Uint64()
  external int total;
  @Uint64()
  external int available;
  @Array(5)
  external Array<Uint64> rest;
}

DeviceStatus _readWindows() {
  final kernel = DynamicLibrary.open('kernel32.dll');
  final getPower = kernel
      .lookupFunction<
        Int32 Function(Pointer<_PowerStatus>),
        int Function(Pointer<_PowerStatus>)
      >('GetSystemPowerStatus');
  final getFreeSpace = kernel
      .lookupFunction<
        Int32 Function(
          Pointer<Utf16>,
          Pointer<Uint64>,
          Pointer<Uint64>,
          Pointer<Uint64>,
        ),
        int Function(
          Pointer<Utf16>,
          Pointer<Uint64>,
          Pointer<Uint64>,
          Pointer<Uint64>,
        )
      >('GetDiskFreeSpaceExW');
  final getMemory = kernel
      .lookupFunction<
        Int32 Function(Pointer<_MemoryStatus>),
        int Function(Pointer<_MemoryStatus>)
      >('GlobalMemoryStatusEx');

  return using((arena) {
    final power = arena<_PowerStatus>();
    final hasPower = getPower(power) != 0;
    // 255: batareya yo'q yoki noma'lum.
    final percent = hasPower ? power.ref.batteryPercent : 255;

    final folder = Platform.environment['LOCALAPPDATA'] ?? r'C:\';
    final free = arena<Uint64>();
    final hasFree =
        getFreeSpace(
          folder.toNativeUtf16(allocator: arena),
          free,
          nullptr,
          nullptr,
        ) !=
        0;
    final memory = arena<_MemoryStatus>();
    memory.ref.length = sizeOf<_MemoryStatus>();
    final hasMemory = getMemory(memory) != 0;
    return DeviceStatus(
      battery: percent <= 100 ? percent : null,
      charging: hasPower && power.ref.acLine == 1,
      freeBytes: hasFree ? free.value : null,
      memoryBytes: hasMemory ? memory.ref.total : null,
      availableMemoryBytes: hasMemory ? memory.ref.available : null,
    );
  });
}
