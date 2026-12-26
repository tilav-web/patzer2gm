import 'dart:async';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:multistockfish/multistockfish.dart';

/// Dvijokni ishga tushiradi. Bu qurilmada dvijok bo'lmasa `null`.
///
/// Telefonda `netPath` berilsa, kuchli dvijok shu neyron tarmoq bilan ishlaydi.
typedef EngineFactory = Future<ChessEngine?> Function({String? netPath});

Future<ChessEngine?> createEngine({String? netPath}) async {
  if (Platform.isWindows) return _startProcess();
  if (Platform.isAndroid || Platform.isIOS) return _startInApp(netPath);
  return null;
}

Future<ChessEngine?> _startProcess() async {
  final path =
      '${File(Platform.resolvedExecutable).parent.path}'
      r'\stockfish.exe';
  if (!File(path).existsSync()) return null;
  return UciEngine.start(
    path,
    // Yarmi bo'sh qoladi: tahlil paytida kompyuter sekinlashmasin.
    threads: (Platform.numberOfProcessors ~/ 2).clamp(1, 16),
    hashMb: 256,
  );
}

/// Telefonda bir vaqtda faqat bitta dvijok ishlay oladi: keyingisi oldingisi
/// yopilishini kutadi.
Future<void> _slot = Future.value();

Future<ChessEngine> _startInApp(String? netPath) async {
  final previous = _slot;
  final released = Completer<void>();
  _slot = released.future;
  await previous;
  final Stockfish stockfish;
  try {
    // Yengil dvijokning kichik tarmog'i ilova ichida.
    stockfish = await Stockfish.create(
      flavor: netPath == null
          ? StockfishFlavor.light
          : StockfishFlavor.latestNoNNUE,
      nnuePath: netPath,
    );
  } catch (_) {
    released.complete();
    rethrow;
  }
  return UciEngine.connect(
    stockfish.stdout,
    send: (line) {
      if (stockfish.state.value != StockfishState.ready) {
        throw const EngineException("Dvijok to'xtab qolgan");
      }
      stockfish.stdin = line;
    },
    close: () => stockfish.dispose().whenComplete(released.complete),
    // Telefon qizib ketmasin va interfeys silliq qolsin.
    threads: (Platform.numberOfProcessors ~/ 2).clamp(1, 4),
    hashMb: 64,
  );
}
