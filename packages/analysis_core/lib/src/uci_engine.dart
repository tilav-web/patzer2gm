import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartchess/dartchess.dart' show Side;

import 'engine.dart';
import 'evaluation.dart';

/// UCI matn protokoli bilan gaplashadigan dvijok.
class UciEngine implements ChessEngine {
  UciEngine._(
    Stream<String> output, {
    required void Function(String line) send,
    required this._close,
  }) : _write = send {
    _output = output.listen(_onLine, onDone: _onExit);
  }

  static const _replyTimeout = Duration(seconds: 15);

  final void Function(String line) _write;
  final Future<void> Function() _close;
  late final StreamSubscription<String> _output;
  void Function(String line)? _listener;
  Completer<void>? _pending;
  bool _searching = false;
  bool _closed = false;
  bool _disposed = false;

  /// [path] dagi dasturni alohida jarayon sifatida ishga tushiradi.
  static Future<UciEngine> start(
    String path, {
    int threads = 1,
    int hashMb = 64,
  }) async {
    final process = await Process.start(path, const []);
    // O'qilmagan stderr jarayonni to'xtatib qo'ymasin.
    process.stderr.drain<void>().ignore();
    // Jarayon o'lsa, yozishdagi xato [_onExit] orqali bildiriladi.
    process.stdin.done.ignore();
    return connect(
      process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      send: process.stdin.writeln,
      close: () async => process.kill(),
      threads: threads,
      hashMb: hashMb,
    );
  }

  /// Ishlab turgan dvijokka ulanadi. Xato bo'lsa ham uni [close] bilan yopadi.
  static Future<UciEngine> connect(
    Stream<String> output, {
    required void Function(String line) send,
    required Future<void> Function() close,
    int threads = 1,
    int hashMb = 64,
  }) async {
    final engine = UciEngine._(output, send: send, close: close);
    try {
      await engine._request('uci', until: 'uciok');
      engine
        .._send('setoption name Threads value $threads')
        .._send('setoption name Hash value $hashMb')
        .._send('setoption name UCI_Chess960 value true');
      await engine._request('isready', until: 'readyok');
      return engine;
    } catch (_) {
      await engine.dispose();
      rethrow;
    }
  }

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    final lines = <int, EngineLine>{};
    _send('setoption name MultiPV value $multiPv');
    _send(
      'position fen $initialFen'
      '${moves.isEmpty ? '' : ' moves ${moves.join(' ')}'}',
    );
    final done = _request(
      'go movetime ${moveTime.inMilliseconds}',
      until: 'bestmove',
      timeout: moveTime + _replyTimeout,
      onLine: (line) {
        if (parseUciInfo(line, turn) case (final index, final result)?) {
          lines[index] = result;
        }
      },
    );
    _searching = true;
    try {
      await done;
    } finally {
      _searching = false;
    }
    if (!lines.containsKey(1)) {
      throw const EngineException('Dvijok baho qaytarmadi');
    }
    return [for (var i = 1; lines.containsKey(i); i++) lines[i]!];
  }

  @override
  void stop() {
    // Qidiruvdan tashqari yuborilgan `stop` keyingisiga xalal bermasin.
    if (!_searching || _closed) return;
    _searching = false;
    _send('stop');
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _onExit();
    await _output.cancel();
    await _close();
  }

  void _send(String command) {
    if (_closed) throw const EngineException('Dvijok yopilgan');
    _write(command);
  }

  Future<void> _request(
    String command, {
    required String until,
    Duration timeout = _replyTimeout,
    void Function(String line)? onLine,
  }) async {
    if (_pending != null) throw StateError('Dvijok band');
    final done = _pending = Completer<void>();
    _listener = (line) {
      if (line == until || line.startsWith('$until ')) {
        if (!done.isCompleted) done.complete();
      } else {
        onLine?.call(line);
      }
    };
    try {
      _send(command);
      await done.future.timeout(
        timeout,
        onTimeout: () => throw const EngineException('Dvijok javob bermadi'),
      );
    } finally {
      _pending = null;
      _listener = null;
    }
  }

  void _onLine(String line) => _listener?.call(line.trim());

  void _onExit() {
    _closed = true;
    final pending = _pending;
    if (pending != null && !pending.isCompleted) {
      pending.completeError(const EngineException('Dvijok yopildi'));
    }
  }
}

/// `info ... multipv N score ... pv ...` qatorini o'qiydi.
///
/// Yakuniy bo'lmagan (`lowerbound`, `upperbound`) va boshqa qatorlar uchun
/// `null`.
(int, EngineLine)? parseUciInfo(String line, Side turn) {
  final words = line.split(RegExp(r'\s+'));
  if (words.first != 'info' ||
      words.contains('lowerbound') ||
      words.contains('upperbound')) {
    return null;
  }
  int? number(String key) {
    final i = words.indexOf(key);
    return i < 0 || i + 1 >= words.length ? null : int.tryParse(words[i + 1]);
  }

  final cp = number('cp'), mate = number('mate'), depth = number('depth');
  final pv = words.indexOf('pv');
  if (depth == null || pv < 0 || (cp == null && mate == null)) return null;
  return (
    number('multipv') ?? 1,
    EngineLine(
      score: Score.fromUci(cp: cp, mate: mate, turn: turn),
      depth: depth,
      pv: words.sublist(pv + 1),
    ),
  );
}
