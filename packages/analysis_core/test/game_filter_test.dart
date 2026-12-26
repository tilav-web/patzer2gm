import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:test/test.dart';

GameEntry entry(
  String id, {
  String opponent = 'Ali',
  int? rating = 1500,
  String? winner,
  String status = 'mate',
  String speed = 'blitz',
  String? opening,
  Side side = Side.white,
  double? accuracy,
}) {
  final me = const ChessPlayer(name: 'Men', rating: 1500);
  final other = ChessPlayer(name: opponent, rating: rating);
  final mine = SideSummary(accuracy: accuracy, counts: const {});
  return (
    game: ChessGame(
      id: id,
      variant: 'standard',
      speed: speed,
      rated: true,
      status: status,
      createdAt: DateTime.utc(2026, 1, int.parse(id)),
      white: side == Side.white ? me : other,
      black: side == Side.white ? other : me,
      moves: const ['e4'],
      winner: winner,
      openingName: opening,
    ),
    side: side,
    opponent: opponent,
    summary: accuracy == null ? null : GameSummary(white: mine, black: mine),
  );
}

void main() {
  // Yangisi birinchi, ro'yxatdagidek.
  final entries = [
    entry('5', winner: 'white', opening: 'Sicilian Defense: Najdorf'),
    entry('4', opponent: 'Vali', winner: 'white', side: Side.black),
    entry('3', status: 'draw', rating: 1900, accuracy: 80),
    entry('2', status: 'aborted', rating: null),
    entry('1', winner: 'black', speed: 'rapid', accuracy: 55),
  ];
  List<String> ids(GameFilter filter) => [
    for (final game in filter.apply(entries)) game.id,
  ];

  test("shartlar", () {
    expect(ids(const GameFilter()), ['5', '4', '3', '2', '1']);
    expect(ids(const GameFilter(result: GameResult.win)), ['5']);
    expect(ids(const GameFilter(result: GameResult.loss)), ['4', '1']);
    // Bekor qilingan o'yin durang emas.
    expect(ids(const GameFilter(result: GameResult.draw)), ['3']);
    expect(ids(const GameFilter(side: Side.black)), ['4']);
    expect(ids(const GameFilter(speed: 'rapid')), ['1']);
    expect(ids(const GameFilter(analysed: true)), ['3', '1']);
    expect(ids(const GameFilter(analysed: false)), ['5', '4', '2']);
    expect(ids(const GameFilter(result: GameResult.loss, side: Side.white)), [
      '1',
    ]);
  });

  test("qidiruv: ism va debyut, so'zlar istalgan tartibda", () {
    expect(ids(const GameFilter(query: ' VALI ')), ['4']);
    expect(ids(const GameFilter(query: 'najdorf sicil')), ['5']);
    expect(ids(const GameFilter(query: 'najdorf vali')), isEmpty);
  });

  test('tartib', () {
    expect(ids(const GameFilter(sort: GameSort.strongestOpponent)), [
      '3',
      '5',
      '4',
      '1',
      '2',
    ]);
    expect(ids(const GameFilter(sort: GameSort.lowestAccuracy)), [
      '1',
      '3',
      '5',
      '4',
      '2',
    ]);
  });

  test("shartni olib tashlash", () {
    const filter = GameFilter(query: 'a', side: Side.white, speed: 'blitz');
    final cleared = filter.copyWith(side: () => null);
    expect((cleared.side, cleared.speed, cleared.query), (null, 'blitz', 'a'));
    expect(const GameFilter(query: '  ').isActive, isFalse);
    expect(const GameFilter(sort: GameSort.lowestAccuracy).isActive, isTrue);
  });
}
