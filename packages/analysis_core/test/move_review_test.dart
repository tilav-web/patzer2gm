import 'package:analysis_core/analysis_core.dart';
import 'package:analysis_core/src/material.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

EngineLine line(int cp, String pv) =>
    EngineLine(score: Score.cp(cp), depth: 20, pv: pv.split(' '));

/// [fen] pozitsiyasidan [san] yurishini baholaydi.
MoveReview review(
  String fen,
  String san,
  List<EngineLine> before,
  EngineLine after, {
  MoveGlyph? opponentGlyph,
  bool inBook = false,
}) {
  final start = Chess.fromSetup(Setup.parseFen(fen));
  final move = start.parseSan(san)!;
  return reviewMove(
    previous: GameStep(position: start),
    current: GameStep(
      position: start.playUnchecked(move),
      move: move,
      san: san,
    ),
    before: before,
    after: [after],
    opponentGlyph: opponentGlyph,
    inBook: inBook,
  );
}

void main() {
  test("UCI qatori o'qiladi", () {
    final (index, result) = parseUciInfo(
      'info depth 18 seldepth 24 multipv 2 score cp 35 wdl 90 880 30 nodes 1 '
      'nps 1 hashfull 1 tbhits 0 time 300 pv e7e5 g1f3',
      Side.black,
    )!;
    expect(index, 2);
    expect(result.score.cp, -35);
    expect(result.depth, 18);
    expect(result.pv, ['e7e5', 'g1f3']);
    expect(
      parseUciInfo('info depth 9 score cp 5 lowerbound pv e2e4', Side.white),
      isNull,
    );
    expect(parseUciInfo('info string NNUE', Side.white), isNull);
  });

  test('almashinuv hisobi', () {
    Position at(String fen) => Chess.fromSetup(Setup.parseFen(fen));
    // Himoyasiz ot.
    expect(exchangeGain(at('4k3/8/8/3n4/8/8/3R4/3K4 w - - 0 1'), Square.d5), 3);
    // Piyoda himoyalagan ot: rux bilan olish foydasiz.
    expect(
      exchangeGain(at('4k3/8/4p3/3n4/8/8/3R4/3K4 w - - 0 1'), Square.d5),
      0,
    );
  });

  test('farzinni tekin berish: ?? va sababi', () {
    final r = review('4k3/8/4p3/8/8/8/8/3QK3 w - - 0 1', 'Qd5', [
      line(900, 'd1d4 e8e7'),
      line(890, 'd1d3 e8e7'),
    ], line(-100, 'e6d5 e1e2 e8e7'));
    expect(r.glyph, MoveGlyph.blunder);
    expect(r.reason!.kind, ReasonKind.pieceLost);
    expect(r.reason!.pieces, [Role.queen]);
    expect(r.reason!.material, 9);
    expect(r.reason!.square, Square.d5);
    expect(r.replyMove, Move.parse('e6d5'));
    expect(r.bestLine, startsWith('1. Qd4 Ke7'));
  });

  test('vilka tanib olinadi', () {
    final r = review('4k3/8/8/8/1n6/8/4P3/R3K3 w - - 0 1', 'e3', [
      line(300, 'e1d2 e8e7 d2c3'),
      line(280, 'a1b1 e8e7'),
    ], line(-300, 'b4c2 e1d2 c2a1 d2c3 e8e7'));
    expect(r.glyph, MoveGlyph.blunder);
    expect(r.reason!.kind, ReasonKind.fork);
    expect(r.reason!.pieces, containsAll([Role.king, Role.rook]));
    expect(r.reason!.material, 5);
  });

  test("majburiy matni o'tkazib yuborish", () {
    final r = review('6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1', 'Ra2', const [
      EngineLine(score: Score.mate(1), depth: 20, pv: ['a1a8']),
      EngineLine(score: Score.cp(500), depth: 20, pv: ['a1a7']),
    ], line(500, 'h7h6 a2a8'));
    expect(r.glyph, MoveGlyph.miss);
    expect((r.reason!.kind, r.reason!.mateIn), (ReasonKind.mateMissed, 1));
    expect(r.bestMove, Move.parse('a1a8'));
  });

  test("eng yaxshi yurish xato deb belgilanmaydi, rokirovka ham taniladi", () {
    final r = review('4k3/8/8/8/8/8/8/4K2R w K - 0 1', 'O-O', [
      line(500, 'e1h1 e8e7'),
      line(495, 'e1e2 e8e7'),
    ], line(200, 'e8e7'));
    expect(r.isBest, isTrue);
    expect(r.glyph, MoveGlyph.best);
  });

  test('qurbonlik !! va yagona yurish !', () {
    // Morphy: 16.Qb8+!! Nxb8 17.Rd8#
    const morphy = '4kb1r/p2n1ppp/4q3/4p1B1/4P3/1Q6/PPP2PPP/2KR4 w k - 1 16';
    final brilliant = review(morphy, 'Qb8+', const [
      EngineLine(score: Score.mate(2), depth: 20, pv: ['b3b8', 'd7b8', 'd1d8']),
      EngineLine(score: Score.cp(100), depth: 20, pv: ['b3e6']),
    ], const EngineLine(score: Score.mate(1), depth: 20, pv: ['d7b8', 'd1d8']));
    expect(brilliant.glyph, MoveGlyph.brilliant);

    final great = review(
      'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
      'e4',
      [line(100, 'e2e4 e7e5'), line(-100, 'd2d4 d7d5')],
      line(100, 'e7e5'),
    );
    expect(great.glyph, MoveGlyph.great);
  });

  group('oddiy yurishlar, kitob va boy berilgan imkoniyat', () {
    const start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
    MoveReview after(int cp, {MoveGlyph? opponent, bool book = false}) =>
        review(
          start,
          'a3',
          [line(200, 'e2e4 e7e5'), line(190, 'd2d4 d7d5')],
          line(cp, 'e7e5'),
          opponentGlyph: opponent,
          inBook: book,
        );

    test("a'lo va yaxshi", () {
      expect(after(190).glyph, MoveGlyph.excellent);
      expect(after(160).glyph, MoveGlyph.good);
    });

    test('raqib xatosidan foydalanilmasa: boy berilgan imkoniyat', () {
      expect(after(20).glyph, MoveGlyph.blunder);
      final missed = after(20, opponent: MoveGlyph.blunder);
      expect(missed.glyph, MoveGlyph.miss);
      // O'zi yutqazadigan holatga tushsa, bu oddiy qo'pol xato.
      expect(after(-300, opponent: MoveGlyph.blunder).glyph, MoveGlyph.blunder);
    });

    test("kitobiy yurish, lekin qo'pol xato yashirilmaydi", () {
      expect(after(130, book: true).glyph, MoveGlyph.book);
      expect(after(-300, book: true).glyph, MoveGlyph.blunder);
    });
  });

  test('kitob faqat uzluksiz nazariya davomida amal qiladi', () async {
    final steps = replayGame(
      ChessGame(
        id: 'x',
        variant: 'standard',
        speed: 'blitz',
        rated: true,
        status: 'resign',
        createdAt: DateTime(2026),
        white: const ChessPlayer(),
        black: const ChessPlayer(),
        moves: const ['e4', 'e5', 'Nf3', 'Nc6'],
      ),
    );
    final result = await GameAnalyzer(
      steps: steps,
      book: {
        for (final i in [1, 2, 4]) bookKey(steps[i].position),
      },
    ).run(_FlatEngine(), const Duration(milliseconds: 1)).last;
    expect(
      [for (final r in result.reviews.skip(1)) r!.glyph == MoveGlyph.book],
      [true, true, false, false],
    );
  });

  group("material yo'qotmagan xatoning sababi", () {
    const italian =
        'r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3';
    ReasonKind? reason(String fen, String san, String best, String reply) =>
        review(fen, san, [line(60, best)], line(-40, reply)).reason?.kind;

    test('donalar chiqarilmadi', () {
      expect(
        reason(italian, 'a3', 'f1c4 g8f6', 'g8f6 f1c4'),
        ReasonKind.slowDevelopment,
      );
      // Ot chiqdi yoki markaz egallandi: vaqt yo'qotilgani yo'q.
      expect(
        reason(italian, 'Nc3', 'f1c4 g8f6', 'g8f6 f1c4'),
        ReasonKind.positional,
      );
      expect(
        reason(Chess.initial.fen, 'd4', 'g1f3 g8f6', 'g8f6 g1f3'),
        ReasonKind.positional,
      );
    });

    test("markazga hujum vaqt yo'qotish emas", () {
      expect(
        reason(
          'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 2',
          'f4',
          'g1f3 b8c6',
          'g8f6 g1f3',
        ),
        ReasonKind.positional,
      );
    });

    test("rokirovka yo'qoldi", () {
      expect(
        reason(italian, 'Ke2', 'f1c4 g8f6', 'g8f6 d2d3'),
        ReasonKind.castlingLost,
      );
    });

    test('foydasiz almashuv', () {
      expect(
        reason(
          '4k3/3r1ppp/8/8/8/8/5PPP/3R2K1 w - - 0 25',
          'Rxd7',
          'h2h3 h7h6',
          'e8d7 g1f1',
        ),
        ReasonKind.badTrade,
      );
    });
  });
}

class _FlatEngine implements ChessEngine {
  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async => [line(0, 'a2a3')];

  @override
  void stop() {}

  @override
  Future<void> dispose() async {}
}
