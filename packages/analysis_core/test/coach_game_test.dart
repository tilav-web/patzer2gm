import 'dart:convert';
import 'dart:math';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

EngineLine line(int cp, String pv) =>
    EngineLine(score: Score.cp(cp), depth: 20, pv: pv.split(' '));
EngineLine mate(int moves, String pv) =>
    EngineLine(score: Score.mate(moves), depth: 20, pv: pv.split(' '));

CoachGame at(String fen, {Side? side}) {
  final position = Chess.fromSetup(Setup.parseFen(fen));
  return CoachGame(
    side: side ?? position.turn,
    start: [GameStep(position: position)],
  );
}

CoachVerdict judge(
  CoachGame game,
  String san,
  EngineLine before, [
  EngineLine? after,
]) => game.judge(
  game.position.parseSan(san)!,
  before: [before],
  after: after == null ? null : [after],
);

void main() {
  /// Foydalanuvchi va kompyuter yurishi, ikkalasidan keyin baho [cp].
  void round(CoachGame game, String mine, String reply, int was, int now) {
    final verdict = judge(game, mine, line(was, 'a2a3'), line(now, 'a7a6'));
    game
      ..accept(verdict)
      ..reply(game.position.parseSan(reply)!);
  }

  test('yaxshi yurish va mayda noaniqlikda jim turadi', () {
    final game = CoachGame(side: Side.white);
    expect(
      judge(game, 'e4', line(30, 'e2e4'), line(25, 'e7e5')).isWarning,
      false,
    );
    final loose = judge(game, 'a3', line(30, 'e2e4'), line(-60, 'e7e5'));
    expect(loose.review.glyph, MoveGlyph.inaccuracy);
    expect(loose.isWarning, isFalse);
  });

  test('matga yo\'l qo\'yilsa ogohlantiradi', () {
    final game = CoachGame(side: Side.white);
    round(game, 'f3', 'e5', 20, 0);
    final verdict = judge(game, 'g4', line(-10, 'e2e4'), mate(-1, 'd8h4'));
    expect(verdict.isWarning, isTrue);
    expect(verdict.isBorderline, isFalse);
    expect(verdict.review.reason!.kind, ReasonKind.mateAllowed);
    expect(verdict.review.replyMove, Move.parse('d8h4'));
  });

  test('vilka va ochilgan hujum tahdid sifatida topiladi', () {
    // Qora ot c2 ga tushib shoh va ruxga hujum qiladi.
    final fork = at('4k3/8/8/8/1n6/8/7P/R3K3 w - - 0 1');
    final forked = judge(
      fork,
      'h3',
      line(150, 'e1d2 b4a6'),
      line(-400, 'b4c2 e1d2 c2a1 d2c1'),
    );
    expect(forked.isWarning, isTrue);
    expect(forked.review.reason!.kind, ReasonKind.fork);
    expect(forked.threats.first.kind, IdeaKind.fork);

    // Piyoda surilsa, fil farzinga ochiladi.
    final open = at('4k1b1/8/4p3/8/2Q5/8/7P/4K3 w - - 0 1');
    final opened = judge(
      open,
      'h3',
      line(500, 'c4e6'),
      line(-300, 'e6e5 h3h4 g8c4'),
    );
    expect(opened.isWarning, isTrue);
    expect(opened.threats.map((i) => i.kind), contains(IdeaKind.discovered));
  });

  test("yutqazayotgan tomonga ham dona yo'qotishi aytiladi", () {
    // Foiz deyarli o'zgarmaydi, lekin farzin tekinga ketadi.
    final game = at('4k3/8/2p5/8/1r6/q7/3Q3P/4K3 w - - 0 1');
    final verdict = judge(
      game,
      'Qd5',
      line(-1200, 'd2d1 b4b2'),
      line(-2100, 'c6d5 e1f2 a3a2'),
    );
    expect(verdict.review.lostPercent, lessThan(5));
    expect(verdict.isWarning, isTrue);
    expect(verdict.review.reason!.kind, ReasonKind.pieceLost);

    // Baribir ketadigan dona uchun tanbeh berilmaydi.
    final doomed = judge(
      game,
      'Qd5',
      line(-2050, 'd2d1 b4b2'),
      line(-2100, 'c6d5 e1f2 a3a2'),
    );
    expect(doomed.isWarning, isFalse);
  });

  test("uzoq matni o'tkazib yuborish aytilmaydi, yaqini aytiladi", () {
    final game = at('6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1');
    CoachVerdict missed(int mateIn) =>
        judge(game, 'h3', mate(mateIn, 'a1a8'), line(690, 'h7h6'));
    expect(missed(1).isWarning, isTrue);
    expect(missed(1).review.reason!.kind, ReasonKind.mateMissed);
    expect(missed(9).isWarning, isFalse);
  });

  test("shubhali noaniqlik aytilmaydi, shubhali maqtov tekshiriladi", () {
    CoachVerdict at(int was, int now) => judge(
      CoachGame(side: Side.white),
      'a3',
      line(was, 'e2e4'),
      line(now, 'e7e5'),
    );
    // 5,5 punkt: tekshiriladi, lekin ayblanmaydi.
    final doubtful = at(30, -30);
    expect(doubtful.review.glyph, MoveGlyph.inaccuracy);
    expect(doubtful.isBorderline, isTrue);
    expect(doubtful.glyph, MoveGlyph.good);

    expect(at(30, -60).glyph, MoveGlyph.inaccuracy);
    expect(at(30, 20).isBorderline, isFalse);
    expect(at(30, 20).glyph, MoveGlyph.excellent);
    // Noaniqlikka oz qolgan yurish ham.
    expect(at(30, -10).isBorderline, isTrue);
  });

  test("kitobdagi debyut yurishi noaniqlik deyilmaydi", () {
    final game = CoachGame(side: Side.white);
    final e4 = game.preview(game.position.parseSan('e4')!).step.position;
    game.book = {bookKey(e4)};
    final verdict = judge(game, 'e4', line(30, 'd2d4'), line(-60, 'e7e5'));
    expect(verdict.glyph, MoveGlyph.book);
    expect(verdict.isBorderline, isFalse);
  });

  test("yutib turib pat qilish aytiladi, yutqazayotganda durang emas", () {
    final winning = at('7k/8/8/6Q1/8/8/8/K7 w - - 0 1');
    final pat = judge(winning, 'Qg6', line(900, 'g5g7'));
    expect(pat.end, CoachEnd.stalemate);
    expect(pat.throwsWin, isTrue);
    expect(pat.isWarning, isTrue);
    expect(judge(winning, 'Qg6', line(-600, 'g5g7')).isWarning, isFalse);
  });

  test("chegaradagi xato qayta tekshiriladi", () {
    final game = CoachGame(side: Side.white);
    CoachVerdict loses(int cp) =>
        judge(game, 'a3', line(0, 'e2e4'), line(-cp, 'e7e5'));
    expect(loses(130).isBorderline, isTrue);
    expect(loses(500).isWarning, isTrue);
    expect(loses(500).isBorderline, isFalse);
  });

  test('aytganini baribir qilganda ham, qaytarganda ham eslab qoladi', () {
    final game = CoachGame(side: Side.white);
    round(game, 'f3', 'e5', 20, 0);
    final verdict = judge(game, 'g4', line(-10, 'e2e4'), mate(-1, 'd8h4'));
    game
      ..remember(verdict)
      ..remember(verdict);
    expect(game.warnings, hasLength(1));
    expect(game.ply, 2);
    game
      ..accept(verdict)
      ..reply(verdict.review.replyMove!);
    expect(game.end, CoachEnd.checkmate);
    expect(game.winner, Side.black);
    expect(game.insisted, {3});
    game.takeBack(game.lastTurn!);
    expect(game.ply, 2);
    expect(game.end, isNull);
    expect(game.isMyTurn, isTrue);
    expect(game.insisted, isEmpty);
    expect(game.warnings, hasLength(1));
  });

  test("saqlangan o'yin o'sha joydan davom etadi", () {
    final game = CoachGame(side: Side.white);
    round(game, 'e4', 'e5', 30, 30);
    round(game, 'Nf3', 'Nc6', 30, 30);
    game.remember(
      judge(game, 'Nxe5', line(30, 'f1b5'), line(-300, 'c6e5 d2d4')),
    );
    CoachGame reload(CoachGame game) =>
        CoachGame.tryParse(jsonDecode(jsonEncode(game.toJson())))!;
    final back = reload(game);
    expect(back.id, game.id);
    expect(back.side, Side.white);
    expect(back.moves, game.moves);
    expect(back.steps.last.san, 'Nc6');
    expect(back.position.fen, game.position.fen);
    expect(back.warnings.single.playedMove, Move.parse('f3e5'));
    expect(back.warnings.single.review.reason!.kind, ReasonKind.pieceLost);
    expect(back.isMyTurn, isTrue);

    // Tahlil qilingan o'yinning o'rtasidan boshlangani ham.
    final middle = CoachGame(side: Side.black, start: game.steps.sublist(0, 4));
    middle.reply(Move.parse('b8c6')!);
    final again = reload(middle);
    expect(again.startPly, 3);
    expect(again.ply, 4);
    again.takeBack(0);
    expect(again.ply, 4);

    expect(CoachGame.tryParse({...game.toJson(), 'moves': 'e2e5'}), isNull);
    expect(CoachGame.tryParse({...game.toJson(), 'fen': 'x'}), isNull);
    expect(CoachGame.tryParse({...game.toJson(), 'side': 'x'}), isNull);
    expect(CoachGame.tryParse(null), isNull);
  });

  test("tugagan o'yin oddiy o'yindek ochiladi", () {
    final game = CoachGame(side: Side.black);
    for (final san in ['f3', 'e5', 'g4', 'Qh4#']) {
      game.reply(game.position.parseSan(san)!);
    }
    final finished = ChessGame.fromJson(
      jsonDecode(jsonEncode(game.toGame(username: 'Men')))
          as Map<String, dynamic>,
    );
    expect(ChessGame.isCoachId(finished.id), isTrue);
    expect(finished.isFinished, isTrue);
    expect(finished.status, 'mate');
    expect(finished.black.name, 'Men');
    expect(finished.resultFor(finished.sideOf('men')), GameResult.win);
    expect(replayGame(finished).last.position.isCheckmate, isTrue);
  });

  test("bir joydagi ikki xil xatodan bitta mashq chiqadi", () {
    final game = CoachGame(side: Side.white);
    round(game, 'f3', 'e5', 20, 0);
    for (final san in ['g4', 'h4']) {
      game.remember(
        judge(game, san, line(-10, 'e2e4'), line(-600, 'd8h4 g2g3')),
      );
    }
    expect(game.warnings.map((e) => e.ply), [1, 2]);
    expect(game.exercises, hasLength(1));
  });

  test('sekin yomonlashishda eng qimmat yurishga bir marta qaytaradi', () {
    final game = CoachGame(side: Side.white);
    round(game, 'a3', 'e5', 0, -80);
    round(game, 'b3', 'd5', -40, -120);
    expect(game.declinedFrom, isNull);
    round(game, 'c3', 'c5', -120, -190);
    // Eng ko'p 2-pozitsiyadagi yurishda yo'qotilgan: -40 dan -120 ga.
    expect(game.declinedFrom, 2);
    game.tellDecline();
    expect(game.declinedFrom, isNull);
    game
      ..takeBack(2)
      ..forgetDecline();
    expect(game.ply, 2);
    expect(game.position.fullmoves, 2);

    round(game, 'e4', 'd5', -40, -120);
    round(game, 'c3', 'c5', -190, -260);
    expect(game.declinedFrom, 2);
  });

  test("uzoq cho'zilgan pasayishda o'yin boshiga qaytarmaydi", () {
    final game = CoachGame(side: Side.white);
    // Birinchi yurish eng ko'p yo'qotgan, lekin u juda uzoqda qoldi.
    round(game, 'a3', 'e5', 40, -60);
    const quiet = [
      ('Nf3', 'Nc6'),
      ('Nc3', 'Nf6'),
      ('d3', 'd6'),
      ('Bg5', 'Be7'),
      ('e3', 'O-O'),
    ];
    for (final (i, (mine, reply)) in quiet.indexed) {
      round(game, mine, reply, -60 - 5 * i, -65 - 5 * i);
      expect(game.declinedFrom, isNull);
    }
    round(game, 'Be2', 'a6', -85, -170);
    round(game, 'O-O', 'b5', -170, -240);
    expect(game.declinedFrom, 12);
  });

  test("o'zi tan olgan xatodan keyin sekin yomonlashish aytilmaydi", () {
    final game = CoachGame(side: Side.white);
    round(game, 'a3', 'e5', 0, -20);
    round(game, 'b3', 'd5', -20, -400);
    expect(game.insisted, {3});
    expect(game.declinedFrom, isNull);
  });

  test('uch marta takrorlash durang', () {
    final game = CoachGame(side: Side.white);
    for (var i = 0; i < 2; i++) {
      round(game, 'Nf3', 'Nf6', 0, 0);
      round(game, 'Ng1', 'Ng8', 0, 0);
    }
    expect(game.end, CoachEnd.repetition);
    expect(game.isMyTurn, isFalse);
    expect(game.winner, isNull);
  });

  test("debyutda teng variantlardan tanlaydi, keyin eng kuchlisini", () {
    final game = CoachGame(side: Side.black);
    final lines = [line(30, 'e2e4'), line(25, 'd2d4'), line(-60, 'a2a4')];
    final chosen = {
      for (var i = 0; i < 40; i++) game.chooseReply(lines, Random(i))!.uci,
    };
    expect(chosen, {'e2e4', 'd2d4'});
    for (final san in ['e4', 'e5', 'Nf3', 'Nc6', 'Bc4', 'Bc5', 'c3', 'Nf6']) {
      game.reply(game.position.parseSan(san)!);
    }
    expect(game.variesNow, isFalse);
    expect(
      game.chooseReply([line(30, 'd2d4'), line(28, 'd2d3')], Random(1))!.uci,
      'd2d4',
    );
  });
}
