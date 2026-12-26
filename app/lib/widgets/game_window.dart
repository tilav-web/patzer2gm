// Flutter'da alohida oyna ochish hali sinov bosqichida va rasman ochilmagan.
// Shuning uchun u faqat shu faylda ishlatiladi. Flutter yangilanganda alohida
// oynani qo'lda tekshirish kerak.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member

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
import '../app_store.dart';
import '../screens/game_screen.dart';
import 'app_shell.dart';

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
  final windows = context.findAncestorStateOfType<_GameWindowsState>();
  final opened =
      windows?._open(
        game,
        View.of(context).display,
        (close) => GameScreen(
          game: game,
          userSide: userSide,
          services: services,
          onClose: close,
        ),
      ) ??
      false;
  if (opened) return;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          GameScreen(game: game, userSide: userSide, services: services),
    ),
  );
}

/// Asosiy oyna bilan birga ochiq turgan o'yin oynalarini chizadi.
class GameWindows extends StatefulWidget {
  const GameWindows({super.key, required this.store, required this.child});

  final AppStore store;
  final Widget child;

  @override
  State<GameWindows> createState() => _GameWindowsState();
}

class _GameWindowsState extends State<GameWindows> {
  final _windows = <String, ({WindowController controller, Widget child})>{};
  late String? _userId = widget.store.user?.id;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_closeOnProfileChange);
  }

  @override
  void dispose() {
    widget.store.removeListener(_closeOnProfileChange);
    final open = _windows.values.toList();
    _windows.clear();
    for (final window in open) {
      window.controller.destroy();
    }
    super.dispose();
  }

  /// Boshqa profilning o'yini yangi profil ma'lumotiga yozilib qolmasin.
  void _closeOnProfileChange() {
    final userId = widget.store.user?.id;
    if (userId == _userId) return;
    _userId = userId;
    _closeAll();
  }

  void _closeAll() {
    for (final window in _windows.values.toList()) {
      window.controller.destroy();
    }
  }

  /// Oyna ochilmasa `false`.
  bool _open(
    ChessGame game,
    Display display,
    Widget Function(VoidCallback close) build,
  ) {
    if (!isWindowingEnabled) return false;
    if (_windows[game.id] case final window?) {
      _bringToFront(window.controller);
      return true;
    }
    final screen = display.size / display.devicePixelRatio;
    const smallest = Size(400, 480);
    try {
      final controller = WindowController(
        size: Size(
          max(smallest.width, min(1240, screen.width * 0.85)),
          max(smallest.height, min(800, screen.height * 0.8)),
        ),
        constraints: BoxConstraints(
          minWidth: smallest.width,
          minHeight: smallest.height,
        ),
        title: _title(game),
        delegate: _WindowDelegate(() => _forget(game.id)),
      );
      setState(
        () => _windows[game.id] = (
          controller: controller,
          child: AppShell(home: build(controller.destroy)),
        ),
      );
      return true;
    } catch (e) {
      debugPrint("Alohida oyna ochilmadi: $e");
      return false;
    }
  }

  void _forget(String gameId) {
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
  _WindowDelegate(this._onDestroyed);

  final VoidCallback _onDestroyed;

  @override
  void onWindowDestroyed() => _onDestroyed();
}
