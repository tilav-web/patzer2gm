import 'dart:convert';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

/// `f3 e5 g4 Qh4#`: oqlarning ikkinchi yurishi qo'pol xato.
Exercise _exercise() {
  final game = LichessGame(
    id: 'abc',
    variant: 'standard',
    speed: 'blitz',
    rated: true,
    status: 'mate',
    createdAt: DateTime.utc(2026, 12, 1),
    white: const LichessPlayer(name: 'Men'),
    black: const LichessPlayer(name: 'Raqib'),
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

  test("takrorlash oralig'i uzayib boradi, xato boshidan boshlaydi", () {
    final now = DateTime(2026, 12, 31, 20);
    var exercise = _exercise();
    expect(exercise.isDue(now), isTrue);
    exercise = exercise.solved(clean: true, now: now);
    expect(exercise.due, DateTime(2027, 1, 1));
    expect(exercise.isDue(now), isFalse);
    expect(exercise.isDue(DateTime(2027, 1, 1)), isTrue);
    exercise = exercise.solved(clean: true, now: now);
    expect(exercise.due, DateTime(2027, 1, 3));
    final failed = exercise.solved(clean: false, now: now);
    expect((failed.box, failed.due), (0, DateTime(2027, 1, 1)));
    exercise = exercise
        .solved(clean: true, now: now)
        .solved(clean: true, now: now);
    expect(exercise.isLearned, isTrue);
    expect(exercise.isDue(DateTime(2030)), isFalse);
  });

  test('saqlanadi, buzilgani tashlab yuboriladi', () {
    final exercise = _exercise().solved(clean: true, now: DateTime(2026));
    final json = jsonDecode(jsonEncode(exercise)) as Map<String, dynamic>;
    final restored = Exercise.tryParse(json)!;
    expect(restored.toJson(), exercise.toJson());
    expect(restored.review.explanation, exercise.review.explanation);
    expect(Exercise.tryParse({...json, 'fen': 'x'}), isNull);
    expect(Exercise.tryParse({...json, 'playedMove': 'a1a8'}), isNull);
    expect(Exercise.tryParse({...json, 'before': <Object?>[]}), isNull);
    expect(Exercise.tryParse(null), isNull);
  });
}
