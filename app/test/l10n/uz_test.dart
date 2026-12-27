import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patzer2gm/l10n/strings.dart';

void main() {
  const strings = Strings();
  final coach = strings.coach;
  Position at(String fen) => Chess.fromSetup(Setup.parseFen(fen));
  Move move(String uci) => Move.parse(uci)!;
  EngineLine line(int cp, String pv) =>
      EngineLine(score: Score.cp(cp), depth: 20, pv: pv.split(' '));

  test('kun va oy nomi', () {
    final now = DateTime(2026, 3, 1, 0, 30);
    expect(strings.day(DateTime(2026, 3, 1, 0, 5), now: now), 'Bugun 00:05');
    expect(strings.day(DateTime(2026, 2, 28, 23, 59), now: now), 'Kecha 23:59');
    expect(
      strings.day(DateTime(2026, 2, 27, 9, 5), now: now),
      '27-fevral 09:05',
    );
    expect(strings.month(DateTime(2025, 12, 31)), 'Dekabr 2025');
  });

  test("o'yin xulosasi nol sonni aytmaydi", () {
    String say(int blunders, int good) =>
        strings.gameSummary(blunders: blunders, mistakes: 0, good: good);
    expect(say(1, 0), startsWith("Bu o'yinda 1 ta qo'pol xato bor"));
    expect(say(1, 3), startsWith('Siz 3 ta aniq yurish topdingiz.'));
    expect(say(0, 3), endsWith('va 3 ta aniq yurish topdingiz.'));
    expect(say(0, 0), "Zo'r o'yin! Katta xato qilmadingiz.");
  });

  test("yurish so'z bilan aytiladi", () {
    String say(String fen, String uci) =>
        coach.describeMove(at(fen), move(uci));
    expect(say(Chess.initial.fen, 'g1f3'), 'Ot f3 ga yurdi');
    expect(say('4k3/8/8/8/8/8/8/4K2R w K - 0 1', 'e1g1'), 'Qisqa rokirovka');
    expect(
      say('4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1', 'e5d6'),
      'Piyoda d6 da piyodani oldi',
    );
    expect(
      say('1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1', 'a7b8q'),
      'Piyoda b8 da otni oldi va farzinga aylandi, kisht',
    );
    expect(
      say('6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1', 'a1a8'),
      'Rux a8 ga yurdi, mat!',
    );
  });

  test("yurish g'oyasi kimning yurishi ekaniga qarab aytiladi", () {
    final idea = findIdeas(
      at('r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1'),
      move('b5c7'),
    ).first;
    expect(idea.kind, IdeaKind.fork);
    expect(
      coach.idea(idea, mine: true),
      startsWith('Vilka: birdaniga raqibning shohiga va ruxiga hujum qiladi.'),
    );
    expect(
      coach.idea(idea, mine: false),
      startsWith('Vilka: birdaniga shohingizga va ruxingizga hujum qiladi.'),
    );
  });

  test('tavsiya hali qilinmagan yurishdek aytiladi', () {
    String say(String fen, String uci) => coach.suggestMove(at(fen), move(uci));
    expect(say(Chess.initial.fen, 'g1f3'), 'Ot f3 ga');
    expect(say('4k3/8/8/8/8/8/8/4K2R w K - 0 1', 'e1g1'), 'Qisqa rokirovka');
    expect(
      say('4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1', 'e5d6'),
      'Piyoda d6 dagi piyodani oladi',
    );
    expect(
      say('1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1', 'a7b8q'),
      'Piyoda b8 dagi otni oladi va farzinga aylanadi, kisht',
    );
    expect(
      say('4k3/P7/8/8/8/8/8/4K3 w - - 0 1', 'a7a8n'),
      'Piyoda a8 ga yurib, otga aylanadi',
    );
    expect(say('6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1', 'a1a8'), 'Rux a8 ga, mat!');
  });

  test('har bir maqsad va sababning matni bor', () {
    for (final kind in IdeaKind.values) {
      final idea = MoveIdea(
        kind,
        piece: Role.knight,
        targets: const [Role.rook, Role.queen],
        threat: move('e2e4') as NormalMove,
        squares: (2, 8),
      );
      for (final mine in [true, false]) {
        expect(coach.idea(idea, mine: mine), endsWith('.'), reason: '$kind');
      }
    }
    for (final kind in ReasonKind.values) {
      expect(coach.mistakeKind(kind), isNotEmpty);
      expect(coach.mistakeAdvice(kind), isNotEmpty);
    }
  });

  test("ahvol o'zgarishi kim yurganiga qarab aytiladi", () {
    String say({required bool mine}) {
      final start = at(
        'r1bqkbnr/pppp1ppp/2n5/4p3/4P3/5N2/PPPP1PPP/RNBQKB1R w KQkq - 2 3',
      );
      final step = GameStep(
        position: start.playUnchecked(move('a2a3')),
        move: move('a2a3'),
      );
      final review = reviewMove(
        previous: GameStep(position: start),
        current: step,
        before: [line(0, 'f1c4 g8f6')],
        after: [line(-250, 'g8f6 f1c4')],
      );
      return coach.explanation(review, step, mine: mine);
    }

    expect(say(mine: true), contains('Kuchlar teng edi, endi'));
    expect(say(mine: true), contains('raqib'));
    expect(
      say(mine: false),
      allOf(startsWith('Raqib donalarini'), contains('endi ustunlik sizda')),
    );
  });

  test("xato sababi kimniki ekaniga qarab aytiladi", () {
    const attack = MoveCause(
      CauseKind.ignoredAttack,
      victim: Role.knight,
      square: Square.e5,
      attacker: Role.bishop,
    );
    expect(
      coach.cause(attack, mine: true),
      'Raqib oxirgi yurishi bilan e5 dagi otingizga hujum qilgan edi, siz esa '
      'bunga javob bermadingiz.',
    );
    expect(
      coach.cause(attack, mine: false),
      'Siz oxirgi yurishingiz bilan raqibning e5 dagi otiga hujum qilgan '
      'edingiz, u esa bunga javob bermadi.',
    );
    const old = MoveCause(
      CauseKind.oldAttack,
      victim: Role.pawn,
      square: Square.c5,
      attacker: Role.queen,
    );
    expect(
      coach.cause(old, mine: true),
      'Bu xavf oldin ham bor edi: raqibning farzini c5 dagi piyodangizni '
      'nishonga olib turgan edi.',
    );
  });
}
