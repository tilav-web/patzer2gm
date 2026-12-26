import 'dart:async';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;

import 'engine_factory.dart';

/// Dvijokni ekrandagi va fondagi ish o'rtasida taqsimlaydi.
///
/// Telefonda bir vaqtda bitta dvijok ishlaydi. Foydalanuvchi ochgan ekran
/// oldin turadi: fondagi ish dvijokni bo'shatadi va navbatini kutadi.
class EngineHost {
  EngineHost(this._create);

  /// Bir ekrandan ikkinchisiga o'tishda dvijok behuda ochib-yopilmasin.
  static const _settleTime = Duration(seconds: 1);

  final EngineFactory _create;
  int _screens = 0;
  Completer<void>? _allClosed;

  /// Fondagi ishdan dvijokni so'raydi. Bo'shatilgach tugaydi.
  ///
  /// Fonda bir vaqtda bitta ish bo'ladi: yangisi o'zini shu yerga yozib,
  /// oldingisidan dvijokni so'raydi. Oldingisi esa shu joy bo'shashini kutadi.
  Future<void> Function()? background;

  /// Dvijok hozir ekranga kerakmi.
  bool get isBusy => _screens > 0;

  /// Ekran uchun dvijok. Yopilganda fondagi ish davom etadi.
  Future<ChessEngine?> open({String? netPath}) async {
    _screens++;
    var closed = false;
    void close() {
      if (closed) return;
      closed = true;
      if (--_screens > 0) return;
      _allClosed?.complete();
      _allClosed = null;
    }

    try {
      await background?.call();
      final engine = await _create(netPath: netPath);
      if (engine != null) return _ScreenEngine(engine, close);
      close();
      return null;
    } catch (_) {
      close();
      rethrow;
    }
  }

  /// Fondagi ish uchun. Oldin [whenFree] kutiladi.
  Future<ChessEngine?> openInBackground({bool gentle = false}) =>
      _create(gentle: gentle);

  Future<void> whenFree() async {
    while (isBusy) {
      await (_allClosed ??= Completer()).future;
      await Future<void>.delayed(_settleTime);
    }
  }
}

class _ScreenEngine implements ChessEngine {
  _ScreenEngine(this._engine, this._onClosed);

  final ChessEngine _engine;
  final void Function() _onClosed;

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) => _engine.analyse(
    initialFen: initialFen,
    moves: moves,
    turn: turn,
    moveTime: moveTime,
    multiPv: multiPv,
  );

  @override
  void stop() => _engine.stop();

  @override
  Future<void> dispose() => _engine.dispose().whenComplete(_onClosed);
}
