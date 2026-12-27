import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

EngineLine line(Score score, String pv) =>
    EngineLine(score: score, depth: 20, pv: pv.isEmpty ? [] : pv.split(' '));

/// [fen] dan [moves] o'ynaladi, oxirgisining hikoyasi qaytariladi.
(MoveReview, MoveStory) tell(
  String fen,
  List<String> moves,
  List<EngineLine> before,
  EngineLine after,
) {
  var position = Chess.fromSetup(Setup.parseFen(fen)) as Position;
  final steps = [GameStep(position: position)];
  for (final san in moves) {
    final move = position.parseSan(san)!;
    final mover = position.turn;
    position = position.playUnchecked(move);
    steps.add(GameStep(position: position, move: move, san: san, mover: mover));
  }
  final ply = steps.length - 1;
  final review = reviewMove(
    previous: steps[ply - 1],
    current: steps[ply],
    before: before,
    after: [after],
  );
  return (
    review,
    tellMove(
      steps: steps,
      ply: ply,
      review: review,
      before: before,
      after: [after],
    ),
  );
}

List<String> uci(List<StoryMove> moves) => [
  for (final step in moves) step.move.uci,
];

void main() {
  const even = Score.cp(0);

  test("raqibning yangi hujumi e'tiborsiz qoldirilgan", () {
    // Qora rux d5 dagi otga hujum qiladi, oq boshqa narsa bilan band.
    final (review, story) = tell(
      '4k3/7r/8/3N4/8/8/P7/4K3 b - - 0 1',
      ['Rd7', 'a4'],
      [line(even, 'd5f4 d7d4')],
      line(const Score.cp(-500), 'd7d5 a4a5 d5a5 e1e2'),
    );
    expect(review.reason!.kind, ReasonKind.pieceLost);
    expect(story.cause!.kind, CauseKind.ignoredAttack);
    expect(story.cause!.victim, Role.knight);
    expect(story.cause!.square, Square.d5);
    expect(story.cause!.attacker, Role.rook);
    expect(uci(story.consequence).first, 'd7d5');
  });

  test('hujum oldin ham bor edi', () {
    final (_, story) = tell(
      '4k3/3r3p/8/3N4/8/8/P7/4K3 b - - 0 1',
      ['h6', 'a4'],
      [line(even, 'd5f4 d7d4')],
      line(const Score.cp(-500), 'd7d5 e1e2 h6h5'),
    );
    expect(story.cause!.kind, CauseKind.oldAttack);
  });

  test('himoyachi ketib qolgan', () {
    // f3 dagi ot d4 dagi filni ushlab turgan edi.
    final (_, story) = tell(
      '3rk3/8/8/8/3B4/5N2/8/4K3 w - - 0 1',
      ['Ng5'],
      [line(even, 'e1e2 d8d7')],
      line(const Score.cp(-500), 'd8d4 e1e2 d4d5'),
    );
    expect(story.cause!.kind, CauseKind.leftDefence);
    expect(story.cause!.square, Square.d4);
    expect(uci(story.consequence), ['d8d4']);
  });

  test("yo'l ochilib qolgan", () {
    final (_, story) = tell(
      '3rk3/8/8/3P4/8/8/3N4/7K w - - 0 1',
      ['d6'],
      [line(even, 'h1g2 d8d7')],
      line(const Score.cp(-100), 'd8d6 h1g2 d6d5'),
    );
    // d6 dagi piyodaning o'zi zarba ostida.
    expect(story.cause!.kind, CauseKind.steppedIntoAttack);

    final (_, opened) = tell(
      '3rk3/8/8/8/3N4/8/3B4/7K w - - 0 1',
      ['Nf5'],
      [line(even, 'h1g2 d8d7')],
      line(const Score.cp(-500), 'd8d2 h1g1 d2d5'),
    );
    expect(opened.cause!.kind, CauseKind.openedLine);
    expect(opened.cause!.victim, Role.bishop);
  });

  test("zarba ostiga qo'yilgan dona himoyalangan yoki yo'q", () {
    final (_, story) = tell(
      '4k3/2p5/8/8/8/1R6/8/4K3 w - - 0 1',
      ['Rb6'],
      [line(const Score.cp(400), 'e1e2 e8e7')],
      line(const Score.cp(-300), 'c7b6 e1e2 e8e7'),
    );
    expect(story.cause!.kind, CauseKind.steppedIntoAttack);
    expect(story.cause!.defended, isFalse);
    expect(story.cause!.attacker, Role.pawn);
  });

  test("teng almashuv sabab deb ko'rsatilmaydi", () {
    // Farzinlar almashadi, e7 dagi piyoda esa keyin ketadi.
    final (review, story) = tell(
      '1r1q1rk1/4ppbp/p1pp2p1/2p1n1B1/N3P3/1P1P3Q/P1P2PPP/1R3RK1 b - - 2 15',
      ['Qd7'],
      [line(Score.cp(50), 'f7f6 g5d2')],
      line(const Score.cp(575), 'h3d7 e5d7 g5e7 g7e5 e7f8 g8f8 a4c3 f8e7'),
    );
    expect(review.reason!.kind, ReasonKind.materialLost);
    expect(story.cause, isNull);
  });

  test("mat tahdidi ko'rilmagan", () {
    final (_, mated) = tell(
      '6k1/5ppp/8/8/8/P7/r4PPP/6K1 w - - 0 1',
      ['a4'],
      [line(even, 'h2h3 g8f8')],
      line(Score.mate(-1), 'a2a1'),
    );
    expect(mated.cause!.kind, CauseKind.ignoredMate);
    expect(uci(mated.consequence), ['a2a1']);
  });

  test("yagona yurish: boshqasi nimaga olib kelardi", () {
    final (review, story) = tell(
      '6k1/5ppp/8/8/8/P7/r4PPP/6K1 w - - 0 1',
      ['h3'],
      [line(even, 'h2h3 g8f8'), line(Score.mate(-1), 'a3a4 a2a1')],
      line(even, 'g8f8 g1h2'),
    );
    expect(review.glyph.isError, isFalse);
    expect(story.alternative!.mateIn, 1);
    expect(story.alternative!.move.uci, 'a3a4');
  });

  test("tinch yurishda sabab va davom o'ylab topilmaydi", () {
    final (_, story) = tell(
      Chess.initial.fen,
      ['a3'],
      [line(const Score.cp(30), 'e2e4 e7e5')],
      line(const Score.cp(10), 'e7e5 e2e4'),
    );
    expect(story.cause, isNull);
    expect(story.consequence, isEmpty);
    expect(story.alternative, isNull);
    expect(story.gained, isNull);
  });
}
