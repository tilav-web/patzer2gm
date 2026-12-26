import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

void main() {
  String keyAfter(String moves) {
    Position position = Chess.initial;
    for (final san in moves.split(' ')) {
      position = position.playUnchecked(position.parseSan(san)!);
    }
    return bookKey(position);
  }

  final names = {
    keyAfter('e4 c5'): 'Sicilian Defense',
    keyAfter('e4 c5 Nf3 d6'): 'Sicilian Defense: Modern Variations',
    keyAfter('e4 e5'): "King's Pawn Game",
  };

  var day = 0;
  ChessGame game(String moves, {String? winner, String? fen}) => ChessGame(
    id: 'g${++day}',
    variant: 'standard',
    speed: 'blitz',
    rated: true,
    status: 'resign',
    createdAt: DateTime.utc(2026, 1, day),
    white: const ChessPlayer(name: 'Men'),
    black: const ChessPlayer(name: 'Raqib'),
    moves: moves.split(' '),
    winner: winner,
    initialFen: fen,
  );

  test('debyut oxirgi nomli pozitsiyadan topiladi', () {
    expect(findOpening(game('e4 c5 a3'), names), 'Sicilian Defense');
    expect(
      findOpening(game('Nf3 c5 e4 d6 d4'), names),
      'Sicilian Defense: Modern Variations',
      reason: "yurishlar tartibi boshqa bo'lsa ham",
    );
    expect(findOpening(game('a3 a6'), names), isNull);
    expect(findOpening(game('e4 c5', fen: Chess.initial.fen), names), isNull);
    expect(
      openingFamily('Sicilian Defense: Modern Variations'),
      'Sicilian Defense',
    );
  });

  test("natijalar debyut oilasi va rang bo'yicha yig'iladi", () {
    final games = [
      game('e4 c5', winner: 'white'),
      game('e4 c5 Nf3 d6', winner: 'black'),
      game('e4 c5 a3'),
      game('e4 e5', winner: 'white'),
      game('a3 a6', winner: 'white'),
    ];
    PlayedGame played(ChessGame g, double accuracy) => PlayedGame(
      id: g.id,
      playedAt: g.createdAt,
      result: GameResult.win,
      accuracy: accuracy,
      moves: const {},
    );
    final stats = OpeningStats(
      games: games,
      sideOf: (g) => g.sideOf('Men'),
      names: names,
      analysed: MistakeStats(
        games: [played(games[0], 80), played(games[1], 60)],
        mistakes: const [],
      ),
    );
    expect(stats.games, 4);
    expect(stats.of(Side.black), isEmpty);
    final [sicilian, open] = stats.of(Side.white);
    expect(sicilian.name, 'Sicilian Defense');
    expect((sicilian.wins, sicilian.draws, sicilian.losses), (1, 1, 1));
    expect(sicilian.games.first, games[2], reason: 'yangisi birinchi');
    expect(sicilian.accuracy, 70);
    expect(sicilian.firstMistake, isNull);
    expect(sicilian.isReliable, isTrue);
    expect(open.isReliable, isFalse);
    expect(open.accuracy, isNull);
  });

  test("zaif debyut topiladi va uning boshigacha yurishlar beriladi", () {
    final stats = OpeningStats(
      games: [
        for (var i = 0; i < 6; i++) game('Nf3 c5 e4 d6 d4', winner: 'black'),
        game('e4 c5 Nf3 d6', winner: 'white'),
        for (var i = 0; i < 9; i++) game('e4 e5 Nf3', winner: 'white'),
        for (var i = 0; i < 2; i++) game('a3 a6', winner: 'black'),
      ],
      sideOf: (g) => g.sideOf('Men'),
      names: names,
      analysed: MistakeStats(games: const [], mistakes: const []),
    );
    final weak = stats.weakest.single;
    expect(weak.name, 'Sicilian Defense');
    expect(weak.score, closeTo(1 / 7, 1e-9));
    expect(openingStart(weak, names)!.skip(1).map((s) => s.san), [
      'Nf3',
      'c5',
      'e4',
      'd6',
    ]);
    expect(openingStart(weak, const {}), isNull);
  });
}
