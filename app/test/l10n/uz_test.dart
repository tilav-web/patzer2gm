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

  /// To'liq izoh.
  String details(
    String fen,
    String played,
    List<EngineLine> before,
    EngineLine after, {
    MoveGlyph? opponentGlyph,
  }) {
    final position = at(fen);
    final step = GameStep(
      position: position.playUnchecked(move(played)),
      move: move(played),
    );
    final review = reviewMove(
      previous: GameStep(position: position),
      current: step,
      before: before,
      after: [after],
      opponentGlyph: opponentGlyph,
    );
    return coach.fullExplanation(review, position, step);
  }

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

  test("to'liq izoh sababni yozuv bilan aytadi", () {
    final queen = details('4k3/8/4p3/8/8/8/8/3QK3 w - - 0 1', 'd1d5', [
      line(900, 'd1d4 e8e7'),
    ], line(-100, 'e6d5 e1e2 e8e7'));
    expect(queen, contains('raqib exd5 bilan farzinni oladi'));
    expect(queen, contains('9 birlik'));

    final fork = details('4k3/8/8/8/1n6/8/4P3/R3K3 w - - 0 1', 'e2e3', [
      line(300, 'e1d2 e8e7 d2c3'),
    ], line(-300, 'b4c2 e1d2 c2a1 d2c3 e8e7'));
    expect(fork, contains('Raqib Nc2+ bilan vilka qiladi'));
    expect(fork, allOf(contains('ruxni'), contains('shohni')));

    final mate = details('6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1', 'a1a2', const [
      EngineLine(score: Score.mate(1), depth: 20, pv: ['a1a8']),
    ], line(500, 'h7h6 a2a8'));
    expect(mate, contains('Ra8# bilan 1 yurishda mat bor edi'));

    final missed = details(
      Chess.initial.fen,
      'a2a3',
      [line(200, 'e2e4 e7e5')],
      line(20, 'e7e5'),
      opponentGlyph: MoveGlyph.blunder,
    );
    expect(missed, startsWith('Raqibning xatosidan'));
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
}
