import 'dart:async';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:multistockfish/multistockfish.dart';

import 'device_status.dart';

/// Kompyuterda dvijok qancha protsessor va xotira oladi. Telefonda chegara
/// doim bir xil: u qizib ketmasligi kerak.
enum EnginePower {
  saver(0.25),
  normal(0.5),
  strong(0.75);

  const EnginePower(this._share);

  /// [strong] uchun kerakli operativ xotira. "8 GB" li kompyuterda tizim
  /// ko'radigan hajm biroz kamroq bo'ladi.
  static const strongMemory = 7 * 1024 * 1024 * 1024;

  final double _share;

  int threadsOf(int processors) => (processors * _share).floor().clamp(1, 24);

  /// Xotira shu paytda band bo'lsa, [strong] ham odatdagicha oladi.
  int hashMbFor(int? availableBytes) =>
      this == strong && (availableBytes ?? 0) >= 3 * 1024 * 1024 * 1024
      ? 1024
      : 256;
}

/// Dvijokni ishga tushiradi. Bu qurilmada dvijok bo'lmasa `null`.
///
/// Telefonda `netPath` berilsa, kuchli dvijok shu neyron tarmoq bilan ishlaydi.
/// [gentle]: bitta oqimda, qurilma qizimasin va shovqin qilmasin.
typedef EngineFactory = Future<ChessEngine?> Function({
  String? netPath,
  bool gentle,
});

Future<ChessEngine?> createEngine({
  String? netPath,
  bool gentle = false,
  EnginePower power = EnginePower.normal,
}) async {
  if (Platform.isWindows) return _startProcess(power, gentle: gentle);
  if (Platform.isAndroid || Platform.isIOS) {
    return _startInApp(netPath, gentle: gentle);
  }
  return null;
}

Future<ChessEngine?> _startProcess(
  EnginePower power, {
  required bool gentle,
}) async {
  final path =
      '${File(Platform.resolvedExecutable).parent.path}'
      r'\stockfish.exe';
  if (!File(path).existsSync()) return null;
  return UciEngine.start(
    path,
    // Bir qismi doim bo'sh: tahlil paytida kompyuter sekinlashmasin.
    threads: gentle ? 1 : power.threadsOf(Platform.numberOfProcessors),
    hashMb: gentle
        ? 64
        : power.hashMbFor((await readDeviceStatus()).availableMemoryBytes),
  );
}

/// Telefonda bir vaqtda faqat bitta dvijok ishlay oladi: keyingisi oldingisi
/// yopilishini kutadi.
Future<void> _slot = Future.value();

Future<ChessEngine> _startInApp(String? netPath, {required bool gentle}) async {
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
    threads: gentle ? 1 : (Platform.numberOfProcessors ~/ 2).clamp(1, 4),
    hashMb: 64,
  );
}
