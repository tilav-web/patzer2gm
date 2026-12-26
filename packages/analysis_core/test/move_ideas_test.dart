import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

void main() {
  List<MoveIdea> ideas(String fen, String uci, {bool recaptures = false}) =>
      findIdeas(
        Position.setupPosition(Rule.chess, Setup.parseFen(fen)),
        Move.parse(uci)!,
        recaptures: recaptures,
      );
  List<String> arrows(MoveIdea idea) => [
    for (final (from, to) in idea.arrows) '${from.name}${to.name}',
  ];

  test('kishtdan keyin ochiladigan hujum tahdidi', () {
    // Farzin f3 da oladi, endi Nf6+ d5 dagi farzinni yutadi.
    final found = ideas(
      'r3kb1r/ppp2ppp/2n5/3qp3/4N3/5b1P/PPPPQPP1/R1B1K2R w KQkq - 0 9',
      'e2f3',
      recaptures: true,
    );
    expect(found.first.kind, IdeaKind.threat);
    expect(found.first.piece, Role.knight);
    expect(found.first.targets, [Role.queen]);
    expect(arrows(found.first), ['e4f6', 'f3d5']);
    expect(found.last.kind, IdeaKind.recapture);
  });

  test('vilka, faqat dona yutib olinmasa', () {
    final fork = ideas('r3k3/8/8/3N4/8/8/8/4K3 w - - 0 20', 'd5c7').single;
    expect(fork.kind, IdeaKind.fork);
    expect(fork.targets, [Role.king, Role.rook]);
    expect(arrows(fork), ['c7e8', 'c7a8']);
    // Farzin otni olib qo'yadi.
    expect(ideas('r2qk3/8/8/3N4/8/8/8/4K3 w - - 0 20', 'd5c7'), isEmpty);
  });

  test('yutib olish, almashuv, himoya va qochish', () {
    expect(
      ideas('4k3/8/8/3n4/8/8/8/3RK3 w - - 0 20', 'd1d5').first.kind,
      IdeaKind.winsPiece,
    );
    final trade = ideas('4k3/8/2p5/3r4/4N3/2N5/8/4K3 w - - 0 20', 'c3d5').first;
    expect((trade.kind, trade.material), (IdeaKind.goodTrade, 2));
    final defend = ideas('3rk3/8/8/8/3N4/8/8/R3K3 w - - 0 20', 'a1d1');
    expect(defend.single.kind, IdeaKind.defend);
    expect(arrows(defend.single), ['d1d4']);
    final escape = ideas('3rk3/8/8/8/3N4/8/8/4K3 w - - 0 20', 'd4f3');
    expect(escape.single.kind, IdeaKind.escape);
  });

  test("vilka qilgan dona teng almashuv bilan yo'qotiladi", () {
    // Qora ot farzin va ruxga hujum qilib turibdi, fil uni oladi.
    final found = ideas('4k3/8/8/8/5p2/4n3/8/2BQ1RK1 w - - 0 20', 'c1e3').first;
    expect(found.kind, IdeaKind.removeAttacker);
    expect(found.targets, [Role.knight, Role.queen, Role.rook]);
  });

  test("ochilgan hujum, bog'lash va mat tahdidi", () {
    final discovered = ideas(
      'k2q4/8/8/8/3N4/8/8/3RK3 w - - 0 20',
      'd4b3',
    ).first;
    expect(discovered.kind, IdeaKind.discovered);
    expect(arrows(discovered), ['d1d8']);
    final pin = ideas('4k3/3n4/8/8/8/8/4B3/4K3 w - - 0 20', 'e2b5').single;
    expect(pin.kind, IdeaKind.pin);
    expect(pin.targets, [Role.knight, Role.king]);
    final mate = ideas(
      'r1bqkbnr/pppp1ppp/2n5/4p3/2B1P3/8/PPPP1PPP/RNBQK1NR w KQkq - 2 3',
      'd1h5',
    ).first;
    expect(mate.kind, IdeaKind.mateThreat);
    expect(mate.threat, Move.parse('h5f7'));
  });

  test('piyoda aylanishi', () {
    final queen = ideas('7k/P7/8/8/8/8/8/4K3 w - - 0 40', 'a7a8q').first;
    expect((queen.kind, queen.piece), (IdeaKind.promotion, Role.queen));
  });

  test('debyut qoidalari va maqsadsiz yurish', () {
    final start = Chess.initial.fen;
    expect(ideas(start, 'e2e4').single.kind, IdeaKind.center);
    expect(ideas(start, 'g1f3').single.kind, IdeaKind.develop);
    expect(ideas(start, 'a2a3'), isEmpty);
    expect(
      ideas('4k3/8/8/8/8/8/8/4K2R w K - 0 20', 'e1g1').single.kind,
      IdeaKind.castle,
    );
  });

  test('sokin yurishlarning maqsadi', () {
    void check(String fen, String uci, IdeaKind kind) =>
        expect(ideas(fen, uci).map((i) => i.kind), [kind], reason: '$fen $uci');
    check('r4rk1/5ppp/8/8/8/8/5PPP/R4RK1 w - - 0 25', 'h2h3', IdeaKind.luft);
    // Shoh oldi ochiq: yo'l allaqachon bor.
    expect(
      ideas('r4rk1/5pp1/7p/8/8/7P/5PP1/R4RK1 w - - 0 25', 'g2g3'),
      isEmpty,
    );
    check('4k3/7p/8/8/P7/8/7P/4K3 w - - 0 40', 'a4a5', IdeaKind.passedPawn);
    // b7 dagi piyoda yo'lni nazorat qiladi.
    expect(ideas('4k3/1p5p/8/8/P7/8/7P/4K3 w - - 0 40', 'a4a5'), isEmpty);
    check('6k1/8/8/8/p7/8/8/1K2B3 b - - 0 40', 'g8f7', IdeaKind.kingActive);
    check(
      '6k1/5pp1/7p/8/8/7P/P4PP1/R5K1 w - - 0 25',
      'a1d1',
      IdeaKind.openFile,
    );
    check(Chess.initial.fen, 'e2e3', IdeaKind.opensBishop);
    check(
      'rnbqkbnr/ppp1pppp/8/3p4/3P4/8/PPP1PPPP/RNBQKBNR w KQkq - 0 2',
      'c2c4',
      IdeaKind.challengeCenter,
    );
    check(
      'rnbqkbnr/ppp1pppp/8/3p4/3P4/8/PPP1PPPP/RNBQKBNR w KQkq - 0 2',
      'e2e3',
      IdeaKind.supportCenter,
    );
  });

  test('teng almashuv faqat oldinda turganda foydali deyiladi', () {
    final equal = ideas(
      '4k3/3r1ppp/8/8/8/7P/5PP1/3R2K1 w - - 0 25',
      'd1d7',
    ).single;
    expect((equal.kind, equal.material), (IdeaKind.trade, 0));
    final ahead = ideas(
      '4k3/3r1ppp/8/8/8/7P/5PP1/2NR2K1 w - - 0 25',
      'd1d7',
    ).single;
    expect((ahead.kind, ahead.material), (IdeaKind.trade, 3));
  });

  test("raqib matini to'xtatish va yagona yurish", () {
    final stops = ideas('4r1k1/5ppp/8/8/8/8/R4PPP/6K1 w - - 0 25', 'h2h3');
    expect(stops.first.kind, IdeaKind.preventsMate);
    expect(stops.first.piece, Role.rook);
    expect(stops.first.threat!.uci, 'e8e1');
    expect(
      ideas('7k/7p/8/8/8/8/1r6/K7 w - - 0 40', 'a1b2').map((i) => i.kind),
      [IdeaKind.onlyMove],
    );
  });

  test("qaytarib olish qochish deb ham aytilmaydi", () {
    final kinds = ideas(
      'r2qk2r/pp3ppp/2nbpn2/3p4/2pPP3/2P2b2/PPBNQPPP/R1B1K2R w KQkq - 0 10',
      'e2f3',
      recaptures: true,
    ).map((i) => i.kind);
    expect(kinds, contains(IdeaKind.recapture));
    expect(kinds, isNot(contains(IdeaKind.escape)));
  });
}
