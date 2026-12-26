import 'dart:async';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Chess, Side;
import 'package:test/test.dart';

void main() {
  test('ulangan dvijok bilan gaplashadi va uni bir marta yopadi', () async {
    final output = StreamController<String>.broadcast();
    final sent = <String>[];
    var closed = 0;
    final engine = await UciEngine.connect(
      output.stream,
      send: (line) {
        sent.add(line);
        final reply = switch (line.split(' ').first) {
          'uci' => ['id name X', 'uciok'],
          'isready' => ['readyok'],
          'go' => [
            'info depth 9 multipv 1 score cp 30 pv e7e5 g1f3',
            'bestmove e7e5',
          ],
          _ => const <String>[],
        };
        reply.forEach(output.add);
      },
      close: () async => closed++,
      threads: 3,
    );
    expect(sent, contains('setoption name Threads value 3'));

    final lines = await engine.analyse(
      initialFen: Chess.initial.fen,
      moves: ['e2e4'],
      turn: Side.black,
      moveTime: const Duration(milliseconds: 10),
    );
    expect(lines.single.score.cp, -30);
    expect(lines.single.pv, ['e7e5', 'g1f3']);

    // Dvijok o'zi to'xtasa ham resursi bo'shatiladi.
    await output.close();
    await engine.dispose();
    await engine.dispose();
    expect(closed, 1);
  });

  test("stop qidiruvni tugatadi, bo'sh dvijokka yuborilmaydi", () async {
    final output = StreamController<String>.broadcast();
    final sent = <String>[];
    final engine = await UciEngine.connect(
      output.stream,
      send: (line) {
        sent.add(line);
        final reply = switch (line.split(' ').first) {
          'uci' => ['uciok'],
          'isready' => ['readyok'],
          'go' => ['info depth 9 multipv 1 score cp 30 pv e2e4'],
          'stop' => ['bestmove e2e4'],
          _ => const <String>[],
        };
        reply.forEach(output.add);
      },
      close: () async {},
    );
    engine.stop();
    expect(sent, isNot(contains('stop')));

    final search = engine.analyse(
      initialFen: Chess.initial.fen,
      moves: const [],
      turn: Side.white,
      moveTime: const Duration(minutes: 1),
    );
    await Future<void>.delayed(Duration.zero);
    engine
      ..stop()
      ..stop();
    expect((await search).single.pv, ['e2e4']);
    expect(sent.where((s) => s == 'stop'), hasLength(1));
    engine.stop();
    expect(sent.where((s) => s == 'stop'), hasLength(1));
    await engine.dispose();
    engine.stop();
  });

  test('javob bermagan dvijok ham yopiladi', () async {
    var closed = false;
    await expectLater(
      UciEngine.connect(
        const Stream.empty(),
        send: (_) {},
        close: () async => closed = true,
      ),
      throwsA(isA<EngineException>()),
    );
    expect(closed, isTrue);
  });
}
