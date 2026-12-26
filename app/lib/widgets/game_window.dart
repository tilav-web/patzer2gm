// Flutter'da alohida oyna ochish hali sinov bosqichida va rasman ochilmagan.
// Shuning uchun u faqat shu faylda ishlatiladi. Flutter yangilanganda alohida
// oynani qo'lda tekshirish kerak.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'dart:async';
import 'dart:ffi' as ffi;
import 'dart:math';
import 'dart:ui' show Display;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/foundation.dart';
import 'package:flutter/src/foundation/_features.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:flutter/src/widgets/_window_win32.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../app_settings.dart';
import '../screens/game_screen.dart';
import 'app_shell.dart';
import 'window_placement.dart';

/// Alohida oynalarni yoqadi. Flutter ishga tushishidan oldin chaqiriladi.
void enableGameWindows() {
  if (defaultTargetPlatform == TargetPlatform.windows) {
    isWindowingEnabled = true;
  }
}

/// O'yinni ochadi: kompyuterda alohida oynada, telefonda to'liq ekranda.
void openGame(
  BuildContext context, {
  required ChessGame game,
  required Side userSide,
  required AppServices services,
}) {
  final screen = GameScreen(game: game, userSide: userSide, services: services);
  final opened =
      context.findAncestorStateOfType<_GameWindowsState>()?._open(
        game,
        View.of(context).display,
        screen,
      ) ??
      false;
  if (opened) return;
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
}

/// Asosiy oyna bilan birga ochiq turgan o'yin oynalarini chizadi.
class GameWindows extends StatefulWidget {
  const GameWindows({super.key, required this.services, required this.child});

  final AppServices services;
  final Widget child;

  @override
  State<GameWindows> createState() => _GameWindowsState();
}

class _GameWindowsState extends State<GameWindows> {
  final _windows = <String, ({WindowController controller, Widget child})>{};
  final _placements = <String, _PlacementKeeper>{};
  late final _store = widget.services.store;
  late String? _userId = _store.user?.id;

  @override
  void initState() {
    super.initState();
    _store.addListener(_closeOnProfileChange);
  }

  @override
  void dispose() {
    _store.removeListener(_closeOnProfileChange);
    final open = _windows.entries.toList();
    _windows.clear();
    for (final MapEntry(:key, value: window) in open) {
      _placements.remove(key)?.close();
      window.controller.destroy();
    }
    super.dispose();
  }

  /// Boshqa profilning o'yini yangi profil ma'lumotiga yozilib qolmasin.
  void _closeOnProfileChange() {
    final userId = _store.user?.id;
    if (userId == _userId) return;
    _userId = userId;
    _closeAll();
  }

  void _closeAll() => _windows.keys.toList().forEach(_close);

  void _close(String gameId) {
    _placements.remove(gameId)?.close();
    _windows[gameId]?.controller.destroy();
  }

  /// Oyna ochilmasa `false`.
  bool _open(ChessGame game, Display display, Widget screen) {
    if (!isWindowingEnabled) return false;
    if (_windows[game.id] case final window?) {
      _bringToFront(window.controller);
      return true;
    }
    final desktop = display.size / display.devicePixelRatio;
    const smallest = Size(400, 480);
    try {
      final controller = WindowController(
        size: Size(
          max(smallest.width, min(1240, desktop.width * 0.85)),
          max(smallest.height, min(800, desktop.height * 0.8)),
        ),
        constraints: BoxConstraints(
          minWidth: smallest.width,
          minHeight: smallest.height,
        ),
        title: _title(game),
        delegate: _WindowDelegate(
          onClose: () => _close(game.id),
          onDestroyed: () => _forget(game.id),
        ),
      );
      if (controller case final BaseWindowControllerWin32 window) {
        _placements[game.id] = _PlacementKeeper(
          controller,
          window.windowHandle,
          widget.services.settings,
          above: _placements.values.lastOrNull,
        );
      }
      setState(
        () => _windows[game.id] = (
          controller: controller,
          child: AppShell(
            settings: widget.services.settings,
            onClose: () => _close(game.id),
            home: screen,
          ),
        ),
      );
      return true;
    } catch (e) {
      debugPrint("Alohida oyna ochilmadi: $e");
      return false;
    }
  }

  void _forget(String gameId) {
    _placements.remove(gameId)?.dispose();
    if (_windows.remove(gameId) != null) setState(() {});
  }

  @override
  Widget build(BuildContext context) => ViewAnchor(
    view: ViewCollection(
      views: [
        for (final MapEntry(:key, value: window) in _windows.entries)
          Window(
            key: ValueKey(key),
            controller: window.controller,
            child: window.child,
          ),
      ],
    ),
    child: widget.child,
  );
}

String _title(ChessGame game) {
  final names = [?game.white.name, ?game.black.name].join(' – ');
  return names.isEmpty ? 'Patzer2GM' : names;
}

void _bringToFront(WindowController controller) {
  if (controller.isMinimized) controller.activate();
  if (controller case final BaseWindowControllerWin32 window) {
    _setForegroundWindow(window.windowHandle);
  }
}

final _setForegroundWindow = ffi.DynamicLibrary.open('user32.dll')
    .lookupFunction<
      ffi.Int32 Function(ffi.Pointer<ffi.Void>),
      int Function(ffi.Pointer<ffi.Void>)
    >('SetForegroundWindow');

class _WindowDelegate with WindowControllerDelegate {
  _WindowDelegate({required this.onClose, required this.onDestroyed});

  final VoidCallback onClose;
  final VoidCallback onDestroyed;

  @override
  void onWindowCloseRequested(WindowController controller) => onClose();

  @override
  void onWindowDestroyed() => onDestroyed();
}

/// O'yin oynasini oldingi joyida ochadi va joyini eslab qoladi.
class _PlacementKeeper {
  _PlacementKeeper(
    this._controller,
    this._window,
    this._settings, {
    _PlacementKeeper? above,
  }) {
    final saved = WindowPlacement.tryParse(_settings.gameWindow);
    if (above != null) {
      // Oldingi oynaning ustini yopib qo'ymasin.
      final placement = readPlacement(above._window);
      final area = workAreaOf(above._window);
      if (placement != null && area != null) {
        final step = 32 * _controller.rootView.devicePixelRatio;
        applyPlacement(_window, placement.cascaded(step.round(), area: area));
        _untouched = '${readPlacement(_window)}';
      }
    } else if (saved != null) {
      applyPlacement(_window, saved);
      _maximizeLater = saved.maximized;
    }
    _controller.addListener(_onChanged);
  }

  static const _delay = Duration(milliseconds: 500);

  final WindowController _controller;
  final ffi.Pointer<ffi.Void> _window;
  final AppSettings _settings;
  Timer? _timer;

  /// Oyna birinchi marta ko'ringach kattalashtiriladi.
  bool _maximizeLater = false;

  /// Surib ochilgan joy. Foydalanuvchi uni o'zgartirmasa saqlanmaydi, aks
  /// holda oyna har safar biroz siljib boraveradi.
  String? _untouched;

  /// O'lcham yoki faol oyna o'zgardi. Ilova asosiy oynadan yopilsa, bu oyna
  /// yopilgani haqida xabar kelmaydi, shuning uchun oldindan saqlanadi.
  void _onChanged() {
    _timer?.cancel();
    if (_maximizeLater) {
      if (!isWindowVisible(_window)) return;
      _maximizeLater = false;
      // Windows xabari ichida emas, undan keyin.
      _timer = Timer(Duration.zero, () {
        if (!_controller.isDestroyed) _controller.setMaximized(true);
      });
      return;
    }
    _timer = Timer(_delay, _save);
  }

  void _save() {
    if (_controller.isDestroyed || _maximizeLater) return;
    final placement = readPlacement(_window);
    if (placement == null || '$placement' == _untouched) return;
    _settings.gameWindow = '$placement';
  }

  /// Oyna yopilishidan oldin.
  void close() {
    _save();
    dispose();
  }

  void dispose() {
    _timer?.cancel();
    _controller.removeListener(_onChanged);
  }
}
