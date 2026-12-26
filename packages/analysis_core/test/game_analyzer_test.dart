import 'dart:convert';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:test/test.dart';

void main() {
  final game = LichessGame.fromJson(
    jsonDecode(File('test/fixtures/q7ZvsdUF.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final steps = replayGame(game);
  const quick = Duration(milliseconds: 100), deep = Duration(seconds: 3);

  List<Object?> view(GameAnalysis a) => [
    for (final r in a.reviews)
      [r?.glyph, r?.reason?.kind, r?.lostPercent, r?.bestLine],
    a.summary!.toJson(),
  ];

  test(
    "saqlangan tahlil bir xil natija beradi va qayta hisoblanmaydi",
    () async {
      final engine = _Engine();
      final analyzer = GameAnalyzer(steps: steps);
      final fresh = await analyzer.run(engine, quick).last;
      final calls = engine.calls;

      final saved =
          jsonDecode(jsonEncode(analyzer.toJson())) as Map<String, dynamic>;
      final restored = GameAnalyzer(steps: steps, saved: saved);
      expect(view(restored.current), view(fresh));
      expect(LichessGame.fromJson(game.toJson()).toJson(), game.toJson());
      expect(await restored.run(engine, quick).isEmpty, isTrue);
      expect(engine.calls, calls);

      // To'xtatilgan chuqur tahlil qolgan joyidan davom etadi.
      await restored.run(engine, deep).take(10).drain<void>();
      final left = restored.remaining(deep);
      final resumed = GameAnalyzer(
        steps: steps,
        saved:
            jsonDecode(jsonEncode(restored.toJson())) as Map<String, dynamic>,
      );
      expect(resumed.remaining(deep), left);
      expect(left, lessThan(steps.length));
    },
  );

  test("mos kelmagan yozuv e'tiborsiz qoladi", () {
    for (final saved in <Map<String, dynamic>>[
      {},
      {'version': 1, 'positions': <Object?>[]},
      {'version': 1, 'positions': List.filled(steps.length, 'x')},
      {'version': 99, 'positions': List.filled(steps.length, null)},
    ]) {
      expect(GameAnalyzer(steps: steps, saved: saved).current.summary, isNull);
    }
  });
}

/// Har pozitsiyaga boshqacha, lekin doim bir xil javob.
class _Engine implements ChessEngine {
  int calls = 0;

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    calls++;
    final n = moves.length;
    return [
      EngineLine(
        score: n % 17 == 5
            ? Score.mate(n.isEven ? 3 : -3)
            : Score.cp(n * 37 % 400 - 200),
        depth: 10,
        pv: List.filled(12, 'a2a3'),
      ),
    ];
  }

  @override
  Future<void> dispose() async {}
}
