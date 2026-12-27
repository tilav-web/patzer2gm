import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

/// Holatlar haqiqiy o'yinlardan, variantlar Stockfish'niki. Baholar oq
/// tomondan, santipiyodada.
(MoveReview, List<Insight>) insightsOf(
  String fen,
  String san, {
  required (int, String) best,
  required (int, String) reply,
}) {
  final position = Chess.fromSetup(Setup.parseFen(fen));
  final move = position.parseSan(san)!;
  final steps = [
    GameStep(position: position),
    GameStep(
      position: position.playUnchecked(move),
      move: move,
      san: san,
      mover: position.turn,
    ),
  ];
  EngineLine line((int, String) data) =>
      EngineLine(score: Score.cp(data.$1), depth: 20, pv: data.$2.split(' '));
  final before = [line(best)], after = [line(reply)];
  final review = reviewMove(
    previous: steps[0],
    current: steps[1],
    before: before,
    after: after,
  );
  final story = tellMove(
    steps: steps,
    ply: 1,
    review: review,
    before: before,
    after: after,
  );
  return (review, story.insights);
}

void main() {
  test("oldin ham yursa bo'ladigan hujum tahdid deb aytilmaydi", () {
    final (_, insights) = insightsOf(
      'r1b1r1k1/5ppp/p1pq1n2/3pp1N1/3P4/2PQ4/PP3PPP/RN3RK1 w - - 0 14',
      'Re1',
      best: (-60, 'd4e5 e8e5 g5f3 c8f5'),
      reply: (-270, 'e5e4 d3g3 d6b8 b2b4'),
    );
    expect(insights.first.kind, InsightKind.allowedHit);
    expect(insights.first.move!.uci, 'e5e4');
    expect(insights.first.idea!.targets, [Role.queen]);
    // Farzinni himoya qilish baribir yordam bermasdi.
    expect(insights.first.loose, isFalse);
  });

  test("oldindan bor tahdid to'xtatilmagan", () {
    final (_, insights) = insightsOf(
      '5rk1/2Q2pbp/p3p1p1/3pN3/3Pn3/1B1bP2P/PP1q1PP1/2R1R1K1 w - - 4 23',
      'Rcd1',
      best: (350, 'e5d3 d2d3 b3c2 d3b5 c2e4 d5e4'),
      reply: (-600, 'd2f2 g1h1 d3f1 e1f1 e4g3 h1h2'),
    );
    expect(insights.first.kind, InsightKind.threatIgnored);
    expect(insights.first.move!.uci, 'd2f2');
  });

  test("bog'langan donaga yana hujum", () {
    final (_, insights) = insightsOf(
      'r1bq1rk1/ppp2ppp/2np1n2/2b1p1B1/2B1P3/2NP1N2/PPP2PPP/R2Q1RK1 b - - 1 7',
      'Re8',
      best: (10, 'h7h6 g5h4 c6d4 f3d4'),
      reply: (200, 'c3d5 c8e6 g5f6 g7f6'),
    );
    expect(insights.first.kind, InsightKind.pinnedHit);
    expect(insights.first.square, Square.f6);
    expect(insights.first.behind, Role.queen);
  });

  test('piyoda ketib, katak raqib otiga qolgan', () {
    final (_, insights) = insightsOf(
      'r1bqkbnr/2p3pp/p4p2/3pp3/8/2NP1N2/PPP2PPP/R1BQ1RK1 b kq - 0 8',
      'd4',
      best: (-100, 'g8e7 d3d4 e5e4 f3e1'),
      reply: (70, 'c3e4 g8e7 c2c3 d4c3'),
    );
    expect(insights.first.kind, InsightKind.squareGivenUp);
    expect(insights.first.square, Square.e4);
    expect(insights.first.piece, Role.knight);
  });

  test("dona o'z piyodasini to'sgan", () {
    final (_, insights) = insightsOf(
      'rnbqkbnr/pppp1ppp/8/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R b KQkq - 1 2',
      'Bd6',
      best: (20, 'b8c6 d2d4 e5d4 f3d4'),
      reply: (90, 'd2d4 b8c6 c2c3 g8f6'),
    );
    expect(insights.first.kind, InsightKind.blocksPawn);
    expect(insights.first.square, Square.d7);
  });

  test("noto'g'ri dona bilan qaytarib olingan", () {
    final (_, insights) = insightsOf(
      'rnb1kb1r/pp2pppp/4Qn2/2p5/8/2N5/PPPP1PPP/R1B1KBNR b KQkq - 0 6',
      'fxe6',
      best: (10, 'c8e6 d2d4 b8c6 d4c5'),
      reply: (140, 'b2b3 g7g6 c1b2 f8h6'),
    );
    expect(insights.first.kind, InsightKind.doubledPawns);
    expect(insights.first.piece, Role.bishop);
  });

  test('zarba raqibning ikkinchi yurishida', () {
    final (_, insights) = insightsOf(
      'r1b3k1/ppp2pp1/2np3p/2b1p1q1/2B1P2N/3P4/PPP2PPP/R2Q1RK1 w - - 0 14',
      'g3',
      best: (150, 'd1f3 c6d8 h4f5 c7c6'),
      reply: (-20, 'c8g4 d1c1 c6d4 g1g2'),
    );
    expect(
      insights.map((i) => i.kind),
      anyElement(anyOf(InsightKind.laterHit, InsightKind.allowedHit)),
    );
  });

  test('shoh oldidagi piyodalar buziladi', () {
    final (_, insights) = insightsOf(
      'rn1q1rk1/ppp2ppp/3p1n2/1Nb1p1B1/4P3/3P1N1P/PPP2PP1/R2QK2R b KQ - 0 8',
      'a6',
      best: (0, 'b8d7 c2c4 c7c6 b5c3 h7h6 g5d2 a7a5 e1h1'),
      reply: (210, 'g5f6 g7f6 b5c3 c5b4 e1h1 b4c3 b2c3 g8h8'),
    );
    expect(insights.first.kind, InsightKind.shelterBroken);
    expect(insights.first.squares, [Square.g8]);
  });

  test('boy berilgan vilka', () {
    final (review, insights) = insightsOf(
      'r4rk1/ppp2ppp/2pqbn2/4N3/2P1P3/3P3P/PBP2PP1/R2QK2R b KQ - 2 11',
      'b5',
      best: (-600, 'd6b4 c2c3 b4b2 d1c1 b2c1 a1c1'),
      reply: (180, 'e1h1 b5c4 d1c1 f8b8'),
    );
    expect(review.reason!.kind, ReasonKind.materialMissed);
    expect(insights.first.kind, InsightKind.missedIdea);
    expect(insights.first.idea!.kind, IdeaKind.fork);
  });

  test('variant oxirida ketgan piyoda imkoniyat deb aytilmaydi', () {
    final (review, _) = insightsOf(
      'rnbqkb1r/ppp1pp1p/3p1np1/8/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 0 4',
      'Ng5',
      best: (30, 'b1c3 f8g7 d2d4 e8h8 e1h1 f6e4 c3e4 d6d5 c4d3'),
      reply: (-40, 'e7e6 d1e2 b8c6 c4b5'),
    );
    expect(review.reason!.kind, isNot(ReasonKind.materialMissed));
  });

  test("shoh qochib donani himoya qilsa, bu vilka emas", () {
    final position = Chess.fromSetup(
      Setup.parseFen('rn3r2/7k/p1ppQ2p/2b3p1/8/2P5/PP3PPP/1RB2RK1 w - - 2 22'),
    );
    final ideas = findIdeas(position, Move.parse('e6e7')!);
    expect(ideas.map((i) => i.kind), isNot(contains(IdeaKind.fork)));
  });
}
