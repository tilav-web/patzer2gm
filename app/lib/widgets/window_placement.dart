import 'dart:ffi';

import 'package:ffi/ffi.dart';

/// Windows oynasining joyi, o'lchami va kattalashtirilgani.
class WindowPlacement {
  const WindowPlacement(
    this.left,
    this.top,
    this.right,
    this.bottom, {
    this.maximized = false,
  });

  /// [toString] yozgan matndan. Buzilgan bo'lsa `null`.
  static WindowPlacement? tryParse(String? text) {
    final parts = text?.split(',').map(int.tryParse).toList();
    if (parts
        case [
          final int left,
          final int top,
          final int right,
          final int bottom,
          final int maximized,
        ]
        when right > left && bottom > top) {
      return WindowPlacement(
        left,
        top,
        right,
        bottom,
        maximized: maximized == 1,
      );
    }
    return null;
  }

  final int left;
  final int top;
  final int right;
  final int bottom;
  final bool maximized;

  @override
  String toString() => [left, top, right, bottom, maximized ? 1 : 0].join(',');

  /// Ustma-ust tushmasligi uchun [step] ga surilgani. [area] ga sig'may
  /// qolsa, uning burchagidan boshlanadi.
  WindowPlacement cascaded(int step, {required WindowPlacement area}) {
    final fits =
        right + step <= area.right &&
        bottom + step <= area.bottom &&
        left + step >= area.left &&
        top + step >= area.top;
    final x = fits ? left + step : area.left;
    final y = fits ? top + step : area.top;
    return WindowPlacement(x, y, x + right - left, y + bottom - top);
  }
}

/// `WINDOWPLACEMENT`.
final class _Placement extends Struct {
  @Uint32()
  external int length;
  @Uint32()
  external int flags;
  @Uint32()
  external int show;
  @Array(4)
  external Array<Int32> minAndMax;
  external _Rect normal;
}

final class _Rect extends Struct {
  @Int32()
  external int left;
  @Int32()
  external int top;
  @Int32()
  external int right;
  @Int32()
  external int bottom;
}

/// `MONITORINFO`.
final class _Monitor extends Struct {
  @Uint32()
  external int size;
  external _Rect full;
  external _Rect work;
  @Uint32()
  external int flags;
}

const _hide = 0;
const _showMinimized = 2;
const _showMaximized = 3;
const _restoreToMaximized = 2;
const _nearestMonitor = 2;

typedef _Window = Pointer<Void>;

final _user32 = DynamicLibrary.open('user32.dll');
final _get = _user32
    .lookupFunction<
      Int32 Function(_Window, Pointer<_Placement>),
      int Function(_Window, Pointer<_Placement>)
    >('GetWindowPlacement');
final _set = _user32
    .lookupFunction<
      Int32 Function(_Window, Pointer<_Placement>),
      int Function(_Window, Pointer<_Placement>)
    >('SetWindowPlacement');
final _isVisible = _user32
    .lookupFunction<Int32 Function(_Window), int Function(_Window)>(
      'IsWindowVisible',
    );
final _monitorOf = _user32
    .lookupFunction<
      Pointer<Void> Function(_Window, Uint32),
      Pointer<Void> Function(_Window, int)
    >('MonitorFromWindow');
final _monitorInfo = _user32
    .lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<_Monitor>),
      int Function(Pointer<Void>, Pointer<_Monitor>)
    >('GetMonitorInfoW');

bool isWindowVisible(Pointer<Void> window) => _isVisible(window) != 0;

WindowPlacement? readPlacement(Pointer<Void> window) => using((arena) {
  final placement = arena<_Placement>();
  placement.ref.length = sizeOf<_Placement>();
  if (_get(window, placement) == 0) return null;
  final _Placement(:show, :flags, :normal) = placement.ref;
  return WindowPlacement(
    normal.left,
    normal.top,
    normal.right,
    normal.bottom,
    maximized:
        show == _showMaximized ||
        show == _showMinimized && flags & _restoreToMaximized != 0,
  );
});

/// Hali ko'rinmagan oynaning joyi va o'lchamini belgilaydi. Kattalashtirish
/// bu yerda foydasiz: Flutter oynani birinchi kadrda oddiy holatda ko'rsatadi.
///
/// Ekranda butunlay ko'rinmaydigan joyni (masalan, monitor uzilgan) Windows
/// o'zi ko'rinadigan joyga suradi.
void applyPlacement(Pointer<Void> window, WindowPlacement value) =>
    using((arena) {
      final placement = arena<_Placement>();
      // Boshqa masshtabli monitorga o'tganda Windows o'lchamni o'zgartiradi,
      // ikkinchi marta aynan so'ralgani qoladi.
      for (var i = 0; i < 2; i++) {
        placement.ref
          ..length = sizeOf<_Placement>()
          ..flags = 0
          ..show = _hide;
        placement.ref.normal
          ..left = value.left
          ..top = value.top
          ..right = value.right
          ..bottom = value.bottom;
        _set(window, placement);
      }
    });

/// Oyna turgan monitorning vazifalar panelidan bo'sh qismi.
WindowPlacement? workAreaOf(Pointer<Void> window) => using((arena) {
  final info = arena<_Monitor>();
  info.ref.size = sizeOf<_Monitor>();
  if (_monitorInfo(_monitorOf(window, _nearestMonitor), info) == 0) {
    return null;
  }
  final work = info.ref.work;
  return WindowPlacement(work.left, work.top, work.right, work.bottom);
});
