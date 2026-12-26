import 'dart:convert';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

PlayedGame _game(
  int day, {
  GameResult result = GameResult.win,
  double? accuracy = 80,
}) => PlayedGame(
  id: 'g$day',
  playedAt: DateTime.utc(2026, 1, 1).add(Duration(days: day)),
  result: result,
  accuracy: accuracy,
  moves: const {GamePhase.opening: 10, GamePhase.middlegame: 20},
);

/// Himoyasiz qolgan ot: `pieceLost`.
Exercise _hanging(int day) => Exercise(
  gameId: 'g$day',
  ply: 1,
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
  test("o'yin bosqichi", () {
    Position at(String fen) => Chess.fromSetup(Setup.parseFen(fen));
    expect(GamePhase.of(Chess.initial), GamePhase.opening);
    expect(
      GamePhase.of(
        at('r1bqkbnr/pppppppp/2n5/8/8/2N5/PPPPPPPP/R1BQKBNR w KQkq - 0 15'),
      ),
      GamePhase.middlegame,
    );
    // Farzinlar erta almashsa ham endshpil bo'lishi mumkin.
    expect(
      GamePhase.of(at('4k2r/8/8/8/8/8/8/R3K3 w - - 0 9')),
      GamePhase.endgame,
    );
  });

  test("o'yin yozuvi saqlanadi", () {
    final steps = replayGame(
      LichessGame(
        id: 'x',
        variant: 'standard',
        speed: 'blitz',
        rated: true,
        status: 'resign',
        createdAt: DateTime.utc(2026),
        white: const LichessPlayer(name: 'Men'),
        black: const LichessPlayer(),
        moves: const ['e4', 'e5', 'Nf3'],
        winner: 'black',
      ),
    );
    final record = PlayedGame.of(
      game: LichessGame(
        id: 'x',
        variant: 'standard',
        speed: 'blitz',
        rated: true,
        status: 'resign',
        createdAt: DateTime.utc(2026),
        white: const LichessPlayer(name: 'Men'),
        black: const LichessPlayer(),
        moves: const [],
        winner: 'black',
      ),
      side: Side.white,
      steps: steps,
      summary: const GameSummary(
        white: SideSummary(accuracy: 71.5, counts: {}),
        black: SideSummary(accuracy: 90, counts: {}),
      ),
    );
    expect(record.result, GameResult.loss);
    expect(record.accuracy, 71.5);
    expect(record.moves, {GamePhase.opening: 2});
    final json = jsonDecode(jsonEncode(record));
    expect(PlayedGame.tryParse(json)!.toJson(), record.toJson());
    expect(PlayedGame.tryParse({...json as Map, 'result': '?'}), isNull);
    expect(PlayedGame.tryParse(null), isNull);
  });

  test('turlar, bosqichlar va yetarli emaslik', () {
    final stats = MistakeStats(
      games: [
        _game(2),
        _game(1, result: GameResult.loss),
      ],
      // Uchinchi o'yin yozuvi yo'q: xatosi ham sanalmaydi.
      mistakes: [_hanging(1), _hanging(2), _hanging(3)],
    );
    expect(stats.games.first.id, 'g1');
    expect(stats.kinds, [(kind: ReasonKind.pieceLost, count: 2)]);
    expect(stats.mainWeakness, ReasonKind.pieceLost);
    expect(stats.inPhase(GamePhase.endgame).mistakes, 2);
    expect(stats.inPhase(GamePhase.opening), (moves: 20, mistakes: 0));
    expect(stats.overall.mistakesPerGame, 1);
    expect(stats.isReliable, isFalse);
    expect(stats.isMostlyLosses, isFalse);
    expect(stats.progress, isNull);
    final empty = MistakeStats(games: const [], mistakes: const []);
    expect(empty.overall, (mistakesPerGame: 0.0, accuracy: null));
    expect(empty.mainWeakness, isNull);
  });

  test("o'sish oxirgi ikki davr bo'yicha", () {
    final stats = MistakeStats(
      games: [
        for (var i = 0; i < 25; i++)
          _game(
            i,
            accuracy: i < 15 ? 60 : 80,
            result: i < 5 ? GameResult.win : GameResult.loss,
          ),
      ],
      mistakes: [for (var i = 0; i < 15; i++) _hanging(i)],
    );
    expect(stats.progress!.before, (mistakesPerGame: 1.0, accuracy: 60.0));
    expect(stats.progress!.now, (mistakesPerGame: 0.0, accuracy: 80.0));
    expect(stats.isMostlyLosses, isTrue);
  });
}
