import 'dart:convert';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:test/test.dart';

void main() {
  final game = ChessGame.fromJson(
    jsonDecode(File('test/fixtures/q7ZvsdUF.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final steps = replayGame(game);
  const quick = Duration(milliseconds: 100), deep = Duration(seconds: 3);
  const time = DeepTime(
    critical: Duration(seconds: 10),
    rest: Duration(milliseconds: 1500),
  );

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
      expect(ChessGame.fromJson(game.toJson()).toJson(), game.toJson());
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

  test("chuqur tahlil vaqtni hal qiluvchi pozitsiyalarga beradi", () async {
    final analyzer = GameAnalyzer(steps: steps);
    await analyzer.run(_Steady(), quick).drain<void>();
    expect(analyzer.deepChanges, isNull);

    // 9-yurish xato ko'ringan, chuqurroq qaralsa xato emas ekan.
    final engine = _Steady(settled: true);
    final expected = analyzer.deepRemaining(time);
    await analyzer.runDeep(engine, time).drain<void>();
    expect(engine.asked.first, (8, 10000));
    expect(engine.asked.skip(1).map((a) => a.$2).toSet(), {1500});
    // Xato bekor bo'lgach, undan keyingi pozitsiyaga ham ko'p vaqt ketmaydi.
    expect(
      Duration(milliseconds: engine.asked.fold(8500, (sum, a) => sum + a.$2)),
      expected,
    );
    expect(analyzer.deepRemaining(time), Duration.zero);

    final restored = GameAnalyzer(
      steps: steps,
      saved: jsonDecode(jsonEncode(analyzer.toJson())) as Map<String, dynamic>,
    );
    for (final a in [analyzer, restored]) {
      final change = a.deepChanges!.single;
      expect(change.ply, 9);
      expect(change.isErrorCancelled, isTrue);
    }
  });

  test("to'xtatilgan chuqur tahlil qolganidan davom etadi", () async {
    final analyzer = GameAnalyzer(steps: steps);
    await analyzer.run(_Steady(), quick).drain<void>();
    final engine = _Steady();
    await analyzer.runDeep(engine, time).take(3).drain<void>();
    await analyzer.runDeep(engine, time).drain<void>();
    expect(engine.asked.toSet().length, engine.asked.length);
    expect(analyzer.deepChanges, isEmpty);
  });

  test("kitobdagi pozitsiyalar chuqur tahlilda qayta hisoblanmaydi", () async {
    final analyzer = GameAnalyzer(
      steps: steps,
      book: {for (final step in steps.take(5)) bookKey(step.position)},
    );
    await analyzer.run(_Steady(), quick).drain<void>();
    final engine = _Steady();
    await analyzer.runDeep(engine, time).drain<void>();
    expect(engine.asked.map((a) => a.$1), isNot(contains(lessThan(4))));
    expect(engine.asked.map((a) => a.$1), contains(4));
  });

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

/// Teng o'yin, faqat 9-yurish xato. [settled] bo'lsa, u ham xato emas.
class _Steady implements ChessEngine {
  _Steady({this.settled = false});

  final bool settled;
  final asked = <(int, int)>[];

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    final n = moves.length;
    asked.add((n, moveTime.inMilliseconds));
    // Chuqurroq qaralsa, ustunlik oldinroq qo'ldan ketgan ekan.
    return [
      EngineLine(
        score: Score.cp(n >= (settled ? 8 : 9) ? -300 : 0),
        depth: 10,
        pv: const ['a2a3'],
      ),
    ];
  }

  @override
  void stop() {}

  @override
  Future<void> dispose() async {}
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
  void stop() {}

  @override
  Future<void> dispose() async {}
}
