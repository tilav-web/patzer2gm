import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

/// Holatlar haqiqiy o'yinlardan, variantlar Stockfish'niki. Baholar oq
/// tomondan, santipiyodada.
MoveStory storyOf(
  String fen,
  String san, {
  required (int, String) best,
  required (int, String) reply,
}) => _tell(fen, san, best: best, reply: reply).$2;

(MoveReview, List<Insight>) insightsOf(
  String fen,
  String san, {
  required (int, String) best,
  required (int, String) reply,
}) {
  final (review, story) = _tell(fen, san, best: best, reply: reply);
  return (review, story.insights);
}

(MoveReview, MoveStory) _tell(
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
  return (review, story);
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

  group('Izoh zanjiri', () {
    test("ketadigan dona, yo'li va uni to'xtatadigan yurish", () {
      final (review, story) = _tell(
        'r1b4r/pp1p3p/4nkp1/3p4/8/1P6/P4PPP/R1B2RK1 b - - 0 16',
        'Nd4',
        best: (-620, 'b7b6 c1b2 d5d4 f2f4 h8e8 a1d1 c8a6'),
        reply: (10, 'c1b2 f6f7 b2d4 h8e8 f1d1 b7b6 a2a4 c8a6 d1d2'),
      );
      final loss = story.chain.loss!;
      expect(loss.role, Role.knight);
      expect(loss.square, Square.d4);
      expect([for (final s in loss.path) s.move.uci], ['c1b2', 'b2d4']);
      // Ot bog'langan, buni "qochadigan joyi yo'q" deb bo'lmaydi.
      expect(story.insights.first.trapped, isFalse);
      expect(review.reason!.kind, ReasonKind.materialLost);
    });

    test("eng yaxshi yurish zarba katagini qo'riqlaydi", () {
      final story = storyOf(
        'rnb1kbnr/pppp1ppp/5q2/4p2Q/4P3/5N2/PPPP1PPP/RNB1KB1R b KQkq - 3 3',
        'g6',
        best: (-10, 'b8c6 b1c3 g7g6 h5g5 f8h6 g5f6 g8f6'),
        reply: (160, 'h5e5 f6e5 f3e5 d7d6 e5c4 f7f5'),
      );
      expect(story.chain.help!.kind, HelpKind.guards);
      expect(story.chain.help!.square, Square.e5);
    });

    test("nishon joyida bo'lmasa, bu bog'lash emas", () {
      final story = storyOf(
        'rnbqkb1r/ppp1pppp/3p1n2/8/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3',
        'e5',
        best: (30, 'b1c3 c7c5 d2d4 c5d4 f3d4'),
        reply: (-30, 'd6e5 f3e5 b8d7 e5c4'),
      );
      expect(story.chain.help, isNull);
    });

    test("boy berilgan foyda faqat eng yaxshi variantda bo'lsa aytiladi", () {
      final story = storyOf(
        'r2qkb1r/pp2pppp/2np1n2/2p5/2B1P1b1/2PP1N2/PP3PPP/RNBQK2R w KQkq - 3 6',
        'Nbd2',
        best: (140, 'd1b3 d8b6 c4f7 e8d7 f3d2 b6b3 f7b3 e7e6'),
        reply: (-20, 'e7e6 e1h1 f8e7 f1e1 h7h6 c4b5 e8h8'),
      );
      expect(story.chain.loss, isNull);
      expect(story.chain.chance!.role, Role.pawn);
      expect(story.chain.chance!.square, Square.f7);
    });

    test("keyin yurib boradigan piyodaning yo'qolishi aytilmaydi", () {
      final story = storyOf(
        'r4r2/4ppk1/pq1p2p1/1ppQb3/4P2B/P2P1R1P/1PP3P1/5R1K b - - 0 23',
        'f6',
        best: (10, 'e7e6 d5b3 b6c7 h4f6 e5f6 f3f6 c7e7'),
        reply: (70, 'c2c3 a8e8 d5e6 b6d8 h4f2 d6d5 e4d5 d8d6'),
      );
      expect(story.chain.loss, isNull);
    });

    test("himoyalangan yoki to'silgan dona ketadi deb aytilmaydi", () {
      // Fil b2 ni ot to'sib turganda ola olmaydi.
      final blocked = storyOf(
        'r4rk1/ppp2pp1/1qp4p/8/3b4/P1N2Q2/1PP2PPP/1R2R1K1 b - - 0 16',
        'c5',
        best: (-170, 'a8e8 c3e2 d4b2 e1d1 b6a6 b1b2 e8e2 b2b7 e2f2'),
        reply: (-10, 'c3d5 b6d6 d5e7 g8h8 c2c3 d4e5 f3h5 d6e7 e1e5'),
      );
      expect(blocked.chain.chance, isNull);
      // f4 ni c4 dagi rux himoya qiladi.
      final guarded = storyOf(
        '2k5/7p/4n1p1/2p5/2R2PP1/4r1KP/8/8 w - - 1 35',
        'Kh4',
        best: (-490, 'g3g2 g6g5 f4f5 e6f4 g2f2 e3h3 c4c5 c8d7 c5b5'),
        reply: (-690, 'c8d7 c4a4 d7d6 a4a6 d6d5 a6a7 e6f4 g4g5 f4e6'),
      );
      // Yo'li aytilmaydi, faqat nishon.
      expect(guarded.chain.loss!.isLate, isTrue);
      expect(guarded.chain.loss!.path, isEmpty);
    });

    test("raqib javobisiz tushunarsiz yo'lda javob ham ko'rsatiladi", () {
      final story = storyOf(
        '8/1p2kp2/8/1r6/p3Pb2/4NP2/PPP2P2/1K5R w - - 0 34',
        'Nc4',
        best: (740, 'e3d5 b5d5 e4d5 f4d6 c2c3 e7f6 h1h4 a4a3 h4e4'),
        reply: (560, 'b5g5 c4b6 e7d6 b6a4 g5g2 h1f1 f4h2 a4c3 d6e5'),
      );
      final gain = story.chain.chance!;
      expect([for (final s in gain.path) s.move.uci], ['e3d5', 'b5d5', 'e4d5']);
      expect(gain.isAnswer(gain.path[1]), isTrue);
      expect(gain.isAnswer(gain.path[2]), isFalse);
    });

    test("asosiy sabab aytgan narsa takrorlanmaydi", () {
      const move = NormalMove(from: Square.a1, to: Square.a7);
      final gain = LineGain(
        path: [(before: Chess.initial, move: move)],
        square: Square.a7,
        material: 1,
        role: Role.pawn,
      );
      const reason = MoveReason(ReasonKind.positional);
      Insight insight(IdeaKind kind) =>
          Insight(InsightKind.allowedHit, move: move, idea: MoveIdea(kind));
      final chain = Chain(loss: gain);
      expect(chain.shownWith(reason, null).loss, same(gain));
      expect(chain.shownWith(reason, insight(IdeaKind.winsPiece)).loss, isNull);
      expect(
        chain.shownWith(reason, insight(IdeaKind.attack)).loss!.path,
        isEmpty,
      );
    });
  });

  test('variant natijasi ikkala tomon uchun ham hisoblanadi', () {
    final start = GameStep(
      position: Chess.fromSetup(
        Setup.parseFen('4k3/8/8/3q4/8/2N5/8/4K3 b - - 0 1'),
      ),
    );
    final move = Move.parse('d5e5')!;
    final line = Punishment.follow(
      previous: start,
      current: GameStep(
        position: start.position.playUnchecked(move),
        move: move,
        san: 'Qe5+',
        mover: Side.black,
      ),
      pv: ['e1d1', 'e5c3', 'd1e2', 'c3c2', 'e2e3', 'c2c3'],
      loser: Side.white,
    )!;
    expect(line.materialLost, 3);
    expect(line.lostBy(Side.white, line.steps.length - 1), [Role.knight]);
    expect(line.ideas(2), isNotEmpty);
  });
}
