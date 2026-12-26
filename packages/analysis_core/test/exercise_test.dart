import 'dart:convert';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

/// `f3 e5 g4 Qh4#`: oqlarning ikkinchi yurishi qo'pol xato.
Exercise _exercise({List<int> clocks = const [], String speed = 'blitz'}) {
  final game = ChessGame(
    id: 'abc',
    variant: 'standard',
    speed: speed,
    rated: true,
    status: 'mate',
    clocks: [for (final seconds in clocks) Duration(seconds: seconds)],
    createdAt: DateTime.utc(2026, 12, 1),
    white: const ChessPlayer(name: 'Men'),
    black: const ChessPlayer(name: 'Raqib'),
    moves: const ['f3', 'e5', 'g4', 'Qh4#'],
    winner: 'black',
  );
  final steps = replayGame(game);
  Map<String, Object?> at(List<(int?, int?, String)> lines) => {
    'ms': 500,
    'lines': [
      for (final (cp, mate, pv) in lines)
        {'cp': ?cp, 'mate': ?mate, 'depth': 20, 'pv': pv},
    ],
  };
  final analysis = GameAnalyzer(
    steps: steps,
    saved: {
      'version': 1,
      'positions': [
        at([(20, null, 'e2e4 e7e5')]),
        at([(0, null, 'e7e5 e2e4')]),
        at([(-10, null, 'e2e4 b8c6'), (-30, null, 'd2d4 e5d4')]),
        at([(null, -1, 'd8h4')]),
        null,
      ],
    },
  ).current;
  expect(game.sideOf('men'), Side.white);
  return findExercises(
    game: game,
    side: game.sideOf('men'),
    steps: steps,
    analysis: analysis,
  ).single;
}

void main() {
  Move move(String uci) => Move.parse(uci)!;

  test('xatodan mashq yasaladi va yurishlar tekshiriladi', () {
    final exercise = _exercise();
    expect(exercise.ply, 3);
    expect(exercise.opponent, 'Raqib');
    expect(exercise.review.glyph, MoveGlyph.blunder);
    expect(exercise.bestMove, move('e2e4'));
    expect(exercise.ideas, isNotEmpty);
    expect(exercise.recaptures, isFalse);
    expect(exercise.check(move('e2e4')), isTrue);
    // Deyarli teng ikkinchi variant ham to'g'ri.
    expect(exercise.check(move('d2d4')), isTrue);
    expect(exercise.check(move('g2g4')), isFalse);
    expect(exercise.check(move('a2a3')), isNull);
    List<EngineLine> score(int cp) => [
      EngineLine(score: Score.cp(cp), depth: 10, pv: const ['b8c6']),
    ];
    expect(exercise.judge(move('a2a3'), score(-40)).glyph.isError, isFalse);
    expect(exercise.judge(move('a2a3'), score(-400)).glyph.isError, isTrue);
  });

  test("vaqt tanqisligi boshlang'ich vaqtga qarab aniqlanadi", () {
    expect(_exercise().lowOnTime, isFalse);
    expect(_exercise(clocks: [300, 300, 31, 300]).lowOnTime, isFalse);
    // Raqibning vaqti hisobga olinmaydi.
    expect(_exercise(clocks: [300, 5, 100, 5]).lowOnTime, isFalse);
    final low = _exercise(clocks: [300, 300, 29, 300]);
    expect(low.lowOnTime, isTrue);
    expect(low.solved(clean: true, now: DateTime(2026)).lowOnTime, isTrue);
    expect(Exercise.tryParse(low.toJson())!.lowOnTime, isTrue);
    expect(
      _exercise(clocks: [300, 300, 29, 300], speed: 'correspondence').lowOnTime,
      isFalse,
    );
  });

  test("takrorlash oralig'i uzayib boradi, xato orqaga qaytaradi", () {
    final now = DateTime(2026, 12, 31, 20);
    var exercise = _exercise();
    expect(exercise.isDue(now), isTrue);
    exercise = exercise.solved(clean: true, now: now);
    expect(exercise.due, DateTime(2027, 1, 1));
    expect(exercise.isDue(now), isFalse);
    expect(exercise.isDue(DateTime(2027, 1, 1)), isTrue);
    exercise = exercise.solved(clean: true, now: now);
    expect(exercise.due, DateTime(2027, 1, 3));
    exercise = exercise
        .solved(clean: true, now: now)
        .solved(clean: true, now: now)
        .solved(clean: true, now: now);
    expect((exercise.box, exercise.due), (5, DateTime(2027, 2, 4)));
    // Bitta xato hammasini yo'qotmaydi, lekin ertagayoq qaytadi.
    final failed = exercise.solved(clean: false, now: now);
    expect((failed.box, failed.due), (3, DateTime(2027, 1, 1)));
    exercise = exercise.solved(clean: true, now: now);
    expect(exercise.isLearned, isTrue);
    expect(exercise.isDue(DateTime(2030)), isFalse);
  });

  Exercise custom(
    String fen,
    String played,
    String best,
    Score score, {
    Score after = const Score.cp(0),
    String reply = '',
    String gameId = 'g',
    int day = 1,
  }) => Exercise(
    gameId: gameId,
    ply: 1,
    opponent: '',
    playedAt: DateTime(2026, 12, day),
    fen: fen,
    previousMove: null,
    playedMove: move(played),
    before: [EngineLine(score: score, depth: 20, pv: best.split(' '))],
    after: [
      EngineLine(
        score: after,
        depth: 20,
        pv: reply.isEmpty ? const [] : reply.split(' '),
      ),
    ],
    opponentGlyph: null,
  );
  Exercise fork({String gameId = 'g', int day = 1}) => custom(
    'r3k3/8/8/3N4/8/8/8/4K3 w - - 0 20',
    'd5f4',
    'd5c7 e8d7 c7a8 d7c8',
    const Score.cp(500),
    gameId: gameId,
    day: day,
  );

  test("yutuq keyin kelsa, davomi ham so'raladi", () {
    final exercise = fork();
    expect(exercise.solution, [move('d5c7'), move('e8d7'), move('c7a8')]);
    expect(exercise.steps, 2);
    expect(exercise.previousAt(1), move('e8d7'));
    expect(exercise.check(move('c7a8'), step: 1), isTrue);
    expect(exercise.check(move('c7b5'), step: 1), isNull);
    final verdict = exercise.judge(move('c7b5'), const [
      EngineLine(score: Score.cp(0), depth: 10, pv: ['a8a5']),
    ], step: 1);
    expect(verdict.glyph.isError, isTrue);
    expect(verdict.bestMove, move('c7a8'));
    // Oddiy olish bitta yurish.
    final capture = custom(
      '4k3/8/8/3n4/8/8/8/3RK3 w - - 0 20',
      'e1e2',
      'd1d5 e8e7 d5e5 e7d6',
      const Score.cp(500),
    );
    expect(capture.steps, 1);
  });

  test("mat oxirigacha so'raladi", () {
    final exercise = custom(
      '7k/8/8/8/8/8/R7/1R2K3 w - - 0 40',
      'e1e2',
      'a2a7 h8g8 b1b8',
      const Score.mate(2),
      after: const Score.cp(900),
    );
    expect(exercise.steps, 2);
    expect(exercise.isClear, isTrue);
    expect(exercise.check(move('b1b8'), step: 1), isTrue);
  });

  test("sababsiz sokin yurish mashqqa kirmaydi", () {
    final quiet = custom(
      '4k3/pppp4/8/8/8/8/PPPP4/4K3 w - - 0 20',
      'a2a3',
      'e1f2 e8f7',
      const Score.cp(100),
      after: const Score.cp(-300),
      reply: 'e8f7 e1f2',
    );
    expect(quiet.review.reason!.kind, ReasonKind.positional);
    expect(quiet.isClear, isFalse);
    expect(fork().isClear, isTrue);
  });

  test('bir xil pozitsiyadan bitta mashq qoladi', () {
    final old = fork(gameId: 'a'), fresh = fork(gameId: 'b', day: 5);
    String only(List<Exercise> all) => uniqueExercises(all).single.gameId;
    expect(only([old, fresh]), 'b');
    // Yangi o'yindan keyin ishlangani qoladi.
    final trained = old.solved(clean: true, now: DateTime(2026, 12, 6));
    expect(only([trained, fresh]), 'a');
    // Mashqdan keyin yana xato qilingan.
    final relapse = fork(gameId: 'c', day: 9);
    expect(only([relapse, trained, fresh]), 'c');
    expect(uniqueExercises([old.withHidden(true), fresh]), isEmpty);
  });

  test('saqlanadi, buzilgani tashlab yuboriladi', () {
    final exercise = _exercise()
        .solved(clean: true, now: DateTime(2026))
        .withHidden(true);
    final json = jsonDecode(jsonEncode(exercise)) as Map<String, dynamic>;
    final restored = Exercise.tryParse(json)!;
    expect(restored.toJson(), exercise.toJson());
    expect(restored.review.bestLine, exercise.review.bestLine);
    expect(restored.review.reason!.kind, exercise.review.reason!.kind);
    expect(Exercise.tryParse({...json, 'fen': 'x'}), isNull);
    expect(Exercise.tryParse({...json, 'playedMove': 'a1a8'}), isNull);
    expect(Exercise.tryParse({...json, 'before': <Object?>[]}), isNull);
    expect(Exercise.tryParse(null), isNull);
  });
}
