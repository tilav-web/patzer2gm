import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

EngineLine line(Score score, String pv) =>
    EngineLine(score: score, depth: 20, pv: pv.split(' '));

Position position(String fen) => Chess.fromSetup(Setup.parseFen(fen));

Punishment? punish(
  String fen,
  String san, {
  required EngineLine before,
  required EngineLine after,
}) {
  final start = position(fen);
  final game = CoachGame(
    side: start.turn,
    start: [GameStep(position: start)],
  );
  return Punishment.of(
    game.judge(start.parseSan(san)!, before: [before], after: [after]),
  );
}

void main() {
  test('mat oxirigacha ko\'rsatiladi', () {
    final line_ = punish(
      'rnbqkbnr/pppp1ppp/8/4p3/8/5P2/PPPPP1PP/RNBQKBNR w KQkq - 0 2',
      'g4',
      before: line(const Score.cp(0), 'e2e4'),
      after: line(const Score.mate(-1), 'd8h4'),
    )!;
    expect(line_.steps.map((s) => s.san), ['g4', 'Qh4#']);
    expect(line_.isMate, isTrue);
  });

  test("bir necha yurishdan keyingi yo'qotishgacha boradi", () {
    // Ot vilka qiladi: shoh qochadi, keyin rux olinadi va qaytarib bo'lmaydi.
    const fen = '4k3/8/8/8/3n4/8/P6P/R3K3 w Q - 0 1';
    final result = punish(
      fen,
      'h4',
      before: line(const Score.cp(200), 'e1d2'),
      after: line(const Score.cp(-300), 'd4c2 e1d2 c2a1 h4h5 e8f7'),
    )!;
    expect(result.steps.map((s) => s.san), ['h4', 'Nc2+', 'Kd2', 'Nxa1']);
    expect(result.materialLost, 5);
    expect(result.lostBy(Side.white, 2), isEmpty);
    expect(result.lostBy(Side.white, 3), [Role.rook]);
    expect(result.lostBy(Side.black, 3), isEmpty);
    expect(result.before(0).fen, position(fen).fen);
  });

  test("almashinuv o'rtasida to'xtamaydi, sof yo'qotishni sanaydi", () {
    // Farzin ruxni oladi, piyoda bilan qaytariladi.
    final result = punish(
      '3r2k1/8/8/8/8/8/3Q2PP/6K1 w - - 0 1',
      'Qxd8+',
      before: line(const Score.cp(900), 'd2d8'),
      after: line(const Score.cp(900), 'g8g7 d8d4 g7g8'),
    )!;
    expect(result.materialLost, 0);
    // Material yo'qolmasa, kompyuter yurishida tugaydi.
    expect(result.steps.length.isEven, isTrue);
  });

  test("material yutqazilmasa, almashinuv tugagan joyda to'xtaydi", () {
    final result = punish(
      'r1bqkbnr/pppp1ppp/2n5/4p3/3PP3/5N2/PPP2PPP/RNBQKB1R w KQkq - 0 1',
      'a3',
      before: line(const Score.cp(60), 'd4e5'),
      after: line(const Score.cp(-40), 'e5d4 f3d4 g8f6 b1c3 c6d4 d1d4'),
    )!;
    // 5-qadamda (Nxd4) ot hali qaytarib olinmagan.
    expect(result.steps.last.san, 'Nf6');
    expect(result.materialLost, 0);
  });

  test("boy berilgan imkoniyatda davomi aytilmaydi", () {
    final result = punish(
      '6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1',
      'h3',
      before: line(const Score.mate(1), 'a1a8'),
      after: line(const Score.cp(500), 'h7h6 a1a8'),
    );
    expect(result, isNull);
  });

  test("boshida kuchlar har jihatdan teng", () {
    final factors = PositionFactors.of(Chess.initial);
    for (final factor in Factor.values) {
      expect(factors.lead(factor, Side.white), 0, reason: factor.name);
    }
    expect(factors.value(Factor.material, Side.white), 39);
    expect(factors.control[Side.white].has(Square.e3), isTrue);
    expect(factors.control[Side.black].has(Square.a7), isTrue);
    expect(factors.value(Factor.center, Side.white), 0);
  });

  test("arzonroq dona bilan urilgan katak o'sha tomonniki", () {
    // e4 ni oq piyoda (d3) va qora farzin, ruxlar uradi.
    final control = BoardControl.of(
      position('4r1k1/4q3/8/8/8/3P4/8/6K1 w - - 0 1'),
    );
    expect(control[Side.white].has(Square.e4), isTrue);
    expect(control[Side.black].has(Square.e5), isTrue);
  });

  test("boy berilgan hudud va eng katta yo'qotish topiladi", () {
    // Qora piyoda b7 dan b6 ga yurib, ruxning a5 katagini oladi.
    final before = PositionFactors.of(
      position('6k1/1p6/8/8/8/8/8/R5K1 w - - 0 1'),
    );
    final after = PositionFactors.of(
      position('6k1/8/1p6/8/8/8/8/R5K1 w - - 0 1'),
    );
    expect(before.control[Side.white].has(Square.a5), isTrue);
    final lost = after.control.lostSince(before.control, Side.white);
    expect(lost.squares, [Square.a5]);

    // Ikkala markaziy piyodaga javob bo'lmasa, qora markazni boy beradi.
    final start = PositionFactors.of(Chess.initial);
    final center = PositionFactors.of(
      position('rnbqkbnr/pppppppp/8/8/3PP3/8/PPP2PPP/RNBQKBNR b KQkq - 0 1'),
    );
    expect(start.biggestLoss(start, Side.black), isNull);
    expect(center.value(Factor.center, Side.white), 4);
    expect(center.biggestLoss(start, Side.black), Factor.center);
  });

  test("endshpilda shoh xavfi sanalmaydi", () {
    final factors = PositionFactors.of(
      position('4k3/8/8/8/8/8/4P3/4K3 w - - 0 1'),
    );
    expect(factors.factors, isNot(contains(Factor.kingDanger)));
    expect(factors.lead(Factor.kingDanger, Side.white), isNull);
  });
}
