import 'dart:ui' show Locale;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patzer2gm/l10n/coach_strings.dart';
import 'package:patzer2gm/l10n/language.dart';
import 'package:patzer2gm/l10n/strings_ru.dart';

void main() {
  final ru = AppLanguage.ru.strings, en = AppLanguage.en.strings;
  Position at(String fen) => Chess.fromSetup(Setup.parseFen(fen));
  Move move(String uci) => Move.parse(uci)!;

  test('qurilma tili tanlanadi, notanish til o\'rniga o\'zbekcha', () {
    expect(AppLanguage.of(const Locale('ru', 'RU')), AppLanguage.ru);
    expect(AppLanguage.of(const Locale('en')), AppLanguage.en);
    expect(AppLanguage.of(const Locale('uz')), AppLanguage.uz);
    expect(AppLanguage.of(const Locale('de')), AppLanguage.uz);
  });

  test("ruscha so'z songa moslashadi", () {
    String say(int n) => ruCount(n, 'ошибка', 'ошибки', 'ошибок');
    expect([0, 1, 2, 4, 5].map(say), [
      '0 ошибок',
      '1 ошибка',
      '2 ошибки',
      '4 ошибки',
      '5 ошибок',
    ]);
    expect([11, 12, 14, 21, 22, 111, 121].map(say), [
      '11 ошибок',
      '12 ошибок',
      '14 ошибок',
      '21 ошибка',
      '22 ошибки',
      '111 ошибок',
      '121 ошибка',
    ]);
  });

  test("kun, vaqt va hajm har tilning o'zida yoziladi", () {
    final now = DateTime(2026, 3, 1), date = DateTime(2026, 2, 27, 9, 5);
    expect(ru.day(date, now: now), '27 февраля 09:05');
    expect(en.day(date, now: now), '27 February 09:05');
    expect(ru.aboutTime(const Duration(minutes: 3)), '~3 минуты');
    expect(en.aboutTime(const Duration(minutes: 1)), '~1 minute');
    const size = 5 * 1024 * 1024 * 1024 + 512 * 1024 * 1024;
    expect(
      [for (final l in AppLanguage.values) l.strings.bytes(size)],
      ['5,5 GB', '5,5 ГБ', '5.5 GB'],
    );
  });

  test("yurish ruscha va inglizcha aytiladi", () {
    (String, String) say(String fen, String uci) => (
      ru.coach.describeMove(at(fen), move(uci)),
      en.coach.describeMove(at(fen), move(uci)),
    );
    expect(say(Chess.initial.fen, 'g1f3'), (
      'Конь идёт на f3',
      'Knight moves to f3',
    ));
    expect(say('1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1', 'a7b8q'), (
      'Пешка берёт коня на b8 и превращается в ферзя, шах',
      'Pawn takes the knight on b8 and becomes a queen, check',
    ));
    expect(ru.coach.suggestMove(Chess.initial, move('g1f3')), 'Конь на f3');
  });

  test('vilka kimning donalariga ekani aytiladi', () {
    final idea = findIdeas(
      at('r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1'),
      move('b5c7'),
    ).first;
    expect(
      ru.coach.idea(idea, mine: true),
      startsWith('Вилка: нападает сразу на короля и ладью соперника.'),
    );
    expect(
      ru.coach.idea(idea, mine: false),
      startsWith('Вилка: нападает сразу на вашего короля и вашу ладью.'),
    );
    expect(
      en.coach.idea(idea, mine: false),
      startsWith('Fork: attacks your king and rook at once.'),
    );
  });

  test('har bir maqsad va sababning uchala tilda matni bor', () {
    final step = GameStep(
      position: Chess.initial.playUnchecked(move('e2e4')),
      move: move('e2e4'),
    );
    for (final language in AppLanguage.values) {
      final coach = language.strings.coach;
      for (final mine in [true, false]) {
        for (final kind in IdeaKind.values) {
          final idea = MoveIdea(
            kind,
            piece: Role.knight,
            targets: const [Role.rook, Role.queen],
            threat: move('e2e4') as NormalMove,
            squares: (2, 8),
          );
          expect(coach.idea(idea, mine: mine), endsWith('.'));
        }
        for (final kind in ReasonKind.values) {
          final review = MoveReview(
            glyph: MoveGlyph.mistake,
            isBest: false,
            lostPercent: 20,
            reason: MoveReason(
              kind,
              mateIn: 2,
              material: 3,
              pieces: const [Role.rook, Role.queen],
              square: Square.e4,
            ),
          );
          expect(
            coach.explanation(review, step, mine: mine),
            matches(RegExp(r'[.!]$')),
            reason: '$language $kind',
          );
        }
      }
    }
  });

  test('sabab, farq va boshqa yurish har tilda gapga aylanadi', () {
    const move = NormalMove(from: Square.g1, to: Square.f3);
    LineGain gain(Role? role, int length) => LineGain(
      path: [
        for (var i = 0; i < length; i++) (before: Chess.initial, move: move),
      ],
      square: Square.e4,
      material: 3,
      role: role,
    );
    final facts = MoveFacts.of(Chess.initial, move);
    for (final language in AppLanguage.values) {
      final coach = language.strings.coach;
      for (final mine in [true, false]) {
        final texts = [
          for (final kind in CauseKind.values)
            for (final role in Role.values)
              coach.cause(
                MoveCause(
                  kind,
                  victim: role,
                  square: Square.e4,
                  attacker: role,
                  defended: role == Role.rook,
                ),
                mine: mine,
              ),
          for (final kind in InsightKind.values)
            for (final role in Role.values)
              coach.insight(
                Insight(
                  kind,
                  at: Chess.initial,
                  move: move,
                  first: (before: Chess.initial, move: move),
                  idea: MoveIdea(
                    role == Role.rook ? IdeaKind.fork : IdeaKind.attack,
                    piece: Role.knight,
                    targets: [role, Role.queen],
                  ),
                  piece: role,
                  behind: Role.king,
                  square: Square.e4,
                  loose: role == Role.bishop,
                  trapped: role == Role.knight,
                  squares: const [Square.f2],
                ),
                mine: mine,
              ),
          for (final role in [null, ...Role.values])
            for (final length in [0, 1, 3]) ...[
              for (final counted in [true, false])
                for (final isLoss in [true, false])
                  ...coach.chainTexts(
                    Chain(
                      loss: isLoss ? gain(role, length) : null,
                      chance: isLoss ? null : gain(role, length),
                    ),
                    mine: mine,
                    counted: counted,
                  ),
            ],
          for (final isBetter in [true, false])
            coach.lineResult(
              Punishment.follow(
                previous: GameStep(position: Chess.initial),
                current: GameStep(
                  position: Chess.initial.playUnchecked(move),
                  move: move,
                  san: 'Nf3',
                  mover: Side.white,
                ),
                pv: ['d7d5', 'd2d4'],
                loser: Side.white,
              )!,
              mine: mine,
              isBetter: isBetter,
            ),
          for (final kind in HelpKind.values)
            coach.help(
              Help(
                kind,
                at: Chess.initial,
                move: move,
                reply: move,
                square: Square.e2,
              ),
              mine: mine,
            ),
          for (final factor in Factor.values.skip(1)) ...[
            coach.gainedFactor((factor: factor, now: 5, other: 1), mine: mine),
          ],
          coach.alternative(Alternative(move, mateIn: 2), facts, mine: mine),
          coach.alternative(Alternative(move, material: 5), facts, mine: mine),
        ];
        for (final text in texts) {
          expect(text, isNot(contains('null')));
          expect(text, isNot(contains('  ')));
          expect(text, endsWith('.'));
          expect(text[0], text[0].toUpperCase(), reason: '$language $text');
          expect(text, isNot(contains('..')));
        }
      }
    }
  });
}
