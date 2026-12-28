import 'dart:convert';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

/// Otlar oldinga-orqaga yuradi, soat [white] bo'yicha.
ChessGame _game(List<int> white, {int? increment, String speed = 'blitz'}) {
  const moves = ['Nf3', 'Nf6', 'Ng1', 'Ng8'];
  return ChessGame(
    id: 'x',
    variant: 'standard',
    speed: speed,
    rated: true,
    status: 'resign',
    createdAt: DateTime.utc(2026),
    white: const ChessPlayer(name: 'Men'),
    black: const ChessPlayer(),
    moves: [for (var i = 0; i < white.length * 2; i++) moves[i % 4]],
    clocks: [
      for (final s in white) ...[Duration(seconds: s), Duration(seconds: 200)],
    ],
    increment: increment == null ? null : Duration(seconds: increment),
  );
}

TimeUse _use(ChessGame game) =>
    TimeUse.of(game: game, side: Side.white, steps: replayGame(game));

/// 11-yurish [spent] soniya olgan o'yin yozuvi va undagi xato.
PlayedGame _played(int i, TimeUse time) => PlayedGame(
  id: 'g$i',
  playedAt: DateTime.utc(2026).add(Duration(days: i)),
  result: GameResult.win,
  accuracy: 80,
  moves: const {},
  time: time,
);

Exercise _mistake(int game, int ply) => Exercise(
  gameId: 'g$game',
  ply: ply,
  opponent: '',
  playedAt: DateTime.utc(2026),
  fen: '4k3/8/4p3/8/8/2N5/8/4K3 w - - 0 30',
  previousMove: null,
  playedMove: Move.parse('c3d5')!,
  before: const [
    EngineLine(score: Score.cp(300), depth: 20, pv: ['e1e2', 'e8e7']),
  ],
  after: const [
    EngineLine(score: Score.cp(-100), depth: 20, pv: ['e6d5', 'e1e2', 'e8e7']),
  ],
  opponentGlyph: null,
);

void main() {
  test("ketgan vaqt qo'shimcha vaqt bilan hisoblanadi", () {
    final use = _use(_game([180, 178, 180, 150], increment: 2));
    expect([for (final m in use.moves) m.spent.inSeconds], [4, 0, 32]);
    expect(use.moves.first.ply, 3);
    expect(use.moves.first.number, 2);
    expect(use.moves.last.left.inSeconds, 180);
    // Sayt aytmasa, soatning eng katta oshishidan olinadi.
    final guessed = _use(_game([180, 178, 180, 150]));
    expect(guessed.increment, const Duration(seconds: 2));
  });

  test("sur'at boshlang'ich vaqtga nisbatan", () {
    // 200 / 40 = 5 soniya: 1,6 dan kami shoshish, 15 dan ko'pi uzoq.
    final use = _use(_game([200, 199, 194, 178, 15, 14], increment: 0));
    expect(
      [for (final m in use.moves) use.paceOf(m)],
      [Pace.rushed, Pace.normal, Pace.long, Pace.long, Pace.low],
    );
    expect(use.counted, isEmpty);
  });

  test("soatsiz va yozishmali o'yinda bo'sh, eski yozuvda null", () {
    expect(_use(_game([])).moves, isEmpty);
    expect(_use(_game([200, 100, 50], speed: 'correspondence')).moves, isEmpty);
    final use = _use(_game([200, 150, 100], increment: 1));
    final game = _played(1, use);
    final json = jsonDecode(jsonEncode(game)) as Map<String, dynamic>;
    expect(PlayedGame.tryParse(json)!.toJson(), game.toJson());
    expect(PlayedGame.tryParse({...json}..remove('time'))!.time, isNull);
  });

  test("qo'shimcha vaqt saytdan va PGN'dan olinadi", () {
    final game = _game([200], increment: 3);
    expect(ChessGame.fromJson(game.toJson()).increment!.inSeconds, 3);
    expect(ChessGame.fromJson(_game([200]).toJson()).increment, isNull);
    Duration? of(String control) => parsePgnGames(
      '[TimeControl "$control"]\n[Result "1-0"]\n\n1. e4 e5 1-0',
      now: DateTime.utc(2026),
    ).games.single.increment;
    expect(of('180+2'), const Duration(seconds: 2));
    expect(of('600'), Duration.zero);
    expect(of('1/86400'), isNull);
  });

  test("shoshganda ko'p xato qilinsa, shu aytiladi", () {
    // 12-yurishdan boshlab navbat bilan: tez (1 s) va odatdagi (5 s).
    final clocks = [for (var i = 0; i < 11; i++) 200];
    for (var i = 0; i < 20; i++) {
      clocks.add(clocks.last - (i.isEven ? 1 : 5));
    }
    final time = _use(_game([...clocks, 80, 10, 9], increment: 0));
    final fast = time.counted.where((m) => time.paceOf(m) == Pace.rushed);
    final stats = MistakeStats(
      games: [for (var i = 0; i < 5; i++) _played(i, time)],
      mistakes: [
        for (var i = 0; i < 5; i++) _mistake(i, fast.elementAt(1).ply),
        // O'yin boshidagi xato sur'atga kirmaydi.
        _mistake(0, 3),
      ],
    );
    expect(stats.byPace[Pace.rushed], (moves: 55, mistakes: 5));
    expect(stats.mistakeRate(Pace.normal), 0);
    expect(stats.mistakeRate(Pace.low), isNull);
    expect(stats.worstPace, Pace.rushed);
    expect(stats.timedMistakes, 5);
    final long = stats.longThinks(max: 1).single;
    expect(long.move.spent, greaterThan(const Duration(seconds: 50)));
    expect((long.isMistake, long.ranLow), (false, true));
  });
}
