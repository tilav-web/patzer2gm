import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';

import 'coach_strings.dart';

class EnCoachStrings extends CoachStrings {
  const EnCoachStrings();

  static String _name(Role role) => switch (role) {
    Role.pawn => 'pawn',
    Role.knight => 'knight',
    Role.bishop => 'bishop',
    Role.rook => 'rook',
    Role.queen => 'queen',
    Role.king => 'king',
  };

  /// `your knight` yoki `the opponent's knight`.
  static String _owned(Role role, {required bool mine}) =>
      "${mine ? 'your' : "the opponent's"} ${_name(role)}";

  static String _capitalize(String text) =>
      text[0].toUpperCase() + text.substring(1);

  /// Material miqdorini tanish dona bilan tushuntiradi.
  static String _materialText(int value) => switch (value) {
    <= 1 => 'a pawn',
    2 => 'two pawns',
    <= 4 => 'a knight or bishop',
    <= 7 => 'a rook',
    _ => 'a queen',
  };

  @override
  String glyphTitle(MoveGlyph glyph) => switch (glyph) {
    MoveGlyph.brilliant => 'Brilliant move',
    MoveGlyph.great => 'Great move',
    MoveGlyph.best => 'Best move',
    MoveGlyph.excellent => 'Excellent move',
    MoveGlyph.good => 'Good move',
    MoveGlyph.interesting => 'Interesting move',
    MoveGlyph.book => 'Book move',
    MoveGlyph.inaccuracy => 'Inaccuracy',
    MoveGlyph.miss => 'Missed chance',
    MoveGlyph.mistake => 'Mistake',
    MoveGlyph.blunder => 'Blunder',
  };

  @override
  String glyphMeaning(MoveGlyph glyph) => switch (glyph) {
    MoveGlyph.brilliant => 'The strongest move, found with a sacrifice',
    MoveGlyph.great => 'The only good move in the position',
    MoveGlyph.best => 'The computer would play it too',
    MoveGlyph.excellent => 'Almost as good as the best',
    MoveGlyph.good => 'Fine, but there was a stronger move',
    MoveGlyph.interesting => 'A risky sacrifice, but not a mistake',
    MoveGlyph.book => 'A well-known opening move',
    MoveGlyph.inaccuracy => 'A small mistake, things got slightly worse',
    MoveGlyph.miss => "The opponent's mistake or a mate was not used",
    MoveGlyph.mistake => 'A move that made things clearly worse',
    MoveGlyph.blunder => 'A mistake that can change the result',
  };

  @override
  String advantage(Advantage advantage) => switch (advantage) {
    Advantage.winning => 'You are winning',
    Advantage.better => 'You are better',
    Advantage.equal => 'The game is even',
    Advantage.worse => 'Your opponent is better',
    Advantage.losing => 'Your opponent is winning',
  };

  /// Xatodan oldingi va keyingi ahvol, foydalanuvchi nuqtayi nazaridan.
  static String? _change(MoveReview review, {required bool mine}) {
    double mineOf(double percent) => mine ? percent : 100 - percent;
    final before = Advantage.ofPercent(
      mineOf(review.winPercent + review.lostPercent),
    );
    final after = Advantage.ofPercent(mineOf(review.winPercent));
    if (before == after || review.lostPercent < _clearLoss) return null;
    final was = switch (before) {
      Advantage.winning => 'You were winning',
      Advantage.better => 'You were better',
      Advantage.equal => 'The game was even',
      Advantage.worse => 'Your opponent was better',
      Advantage.losing => 'Your opponent was winning',
    };
    final now = switch (after) {
      Advantage.winning => 'you are winning',
      Advantage.better => 'you are better',
      Advantage.equal => 'it is even',
      Advantage.worse => 'your opponent is better',
      Advantage.losing => 'your opponent is winning',
    };
    return '$was, now $now.';
  }

  static const _clearLoss = 10.0;

  static String _pick(GameStep step, List<String> texts) =>
      texts[step.position.fullmoves % texts.length];

  @override
  String pieceHint(Role role) => 'Move the marked piece: the ${_name(role)}.';

  static String _ending(String text, MoveFacts facts) {
    if (facts.isCheckmate) return '$text, checkmate!';
    return facts.isCheck ? '$text, check' : text;
  }

  @override
  String move(MoveFacts facts) => _ending(switch (facts) {
    MoveFacts(castlesShort: final short?) =>
      short ? 'Castles kingside' : 'Castles queenside',
    MoveFacts(:final piece?, :final to?) => [
      switch (facts.captured) {
        null => '${_capitalize(_name(piece))} moves to ${to.name}',
        final captured =>
          '${_capitalize(_name(piece))} takes the ${_name(captured)} on '
              '${to.name}',
      },
      if (facts.promotion case final promotion?)
        'becomes a ${_name(promotion)}',
    ].join(' and '),
    _ => facts.san,
  }, facts);

  @override
  String suggestion(MoveFacts facts) => switch (facts) {
    MoveFacts(
      castlesShort: null,
      :final piece?,
      :final to?,
      captured: null,
      promotion: null,
    ) =>
      _ending('${_capitalize(_name(piece))} to ${to.name}', facts),
    _ => move(facts),
  };

  @override
  String explanation(
    MoveReview review,
    GameStep step, {
    required bool mine,
    MoveCause? cause,
    Insight? insight,
    Chain chain = const Chain(),
  }) {
    if (step.position.isCheckmate) {
      return mine
          ? 'Checkmate! You won the game.'
          : 'Checkmate. Your opponent won the game.';
    }
    final reason = review.reason;
    if (reason != null) {
      final chained = chainTexts(
        chain,
        mine: mine,
        counted:
            reason.kind == ReasonKind.materialLost ||
            reason.kind == ReasonKind.materialMissed,
      );
      final text = _reasonText(
        review,
        reason,
        step,
        mine: mine,
        cause: cause,
        how: insight?.kind == InsightKind.missedIdea
            ? ' ${moveWithIdea(insight!, byMe: mine)}'
            : '',
        reasonOf: insight == null ? null : this.insight(insight, mine: mine),
        chained: chained,
      );
      return review.glyph == MoveGlyph.miss &&
              reason.kind != ReasonKind.mateMissed
          ? '${mine ? 'Your opponent went wrong, but you did not use it.' : 'You went wrong, but your opponent did not use it.'} $text'
          : text;
    }
    return switch (review.glyph) {
      MoveGlyph.brilliant =>
        mine
            ? 'A brilliant find! You gave up a piece but got more in return.'
            : 'Your opponent gave up a piece, but it was their strongest move.',
      MoveGlyph.great =>
        mine
            ? _pick(step, const [
                'Well done! There was only one good move here and you found it.',
                'Strong! Any other move would have been much worse.',
                'Precise: only this move kept things together.',
              ])
            : 'Your opponent found the only good move.',
      MoveGlyph.best =>
        mine
            ? _pick(step, const [
                'Great! The computer would play exactly this.',
                'You found the strongest move.',
                'Precise play: there was nothing better.',
                'Well done, this is the best move here.',
              ])
            : _pick(step, const [
                'Your opponent found the best move.',
                'Your opponent played precisely: there was nothing better.',
                "This is your opponent's strongest move.",
              ]),
      MoveGlyph.excellent || MoveGlyph.good when review.winPercent < 8 =>
        'The position was already difficult before this move.',
      MoveGlyph.excellent || MoveGlyph.good when review.winPercent > 92 =>
        '${mine ? 'You are' : 'Your opponent is'} still winning: this move '
            'keeps the win.',
      MoveGlyph.excellent => _pick(step, const [
        'A very good move, almost as strong as the best one.',
        'Nothing changed: this move is nearly equal to the strongest.',
        'A solid move. The difference to the strongest is tiny.',
      ]),
      MoveGlyph.good => _pick(step, const [
        'No harm done. There was a slightly stronger move.',
        'Not bad: the position holds, but there was a more useful move.',
        'A playable move. A stronger one could be found.',
      ]),
      MoveGlyph.interesting =>
        'An attack at the cost of a piece. Risky, but not a mistake.',
      _ => _pick(step, const [
        'A well-known opening move: masters start the game this way too.',
        'A move from opening theory, tested many times.',
        'A familiar opening move. So far it all goes by the book.',
      ]),
    };
  }

  static String _reasonText(
    MoveReview review,
    MoveReason reason,
    GameStep step, {
    required bool mine,
    required MoveCause? cause,
    required String how,
    required String? reasonOf,
    required List<String> chained,
  }) {
    final material = _materialText(reason.material);
    final change = _change(review, mine: mine);
    String withChange(String text) => [text, ...chained, ?change].join(' ');
    final isQuiet = switch (reason.kind) {
      ReasonKind.slowDevelopment ||
      ReasonKind.badTrade ||
      ReasonKind.positional => true,
      _ => false,
    };
    final fallen = chained.isEmpty ? _fallen(reason, mine: mine) : '';
    if (isQuiet && (reasonOf != null || chained.isNotEmpty)) {
      return [?reasonOf, ...chained, ?change].join(' ');
    }
    final isBig =
        review.glyph == MoveGlyph.mistake || review.glyph == MoveGlyph.blunder;
    String forked() => reason.pieces.map(_name).join(' and ');
    final text = switch (reason.kind) {
      ReasonKind.mateAllowed
          when reason.mateIn! > _nearMate && review.lostPercent < 3 =>
        '${mine ? 'Your opponent' : 'You'} had already practically won: this '
            'move only brings mate closer.',
      ReasonKind.mateAllowed =>
        mine
            ? 'Careful: now your opponent has mate in ${reason.mateIn}.'
            : 'Your opponent went wrong: now you have mate in ${reason.mateIn}!',
      ReasonKind.mateMissed
          when reason.mateIn! > _nearMate && review.winPercent > _stillWon =>
        'There was a long but forced mate here. This move still wins, only '
            'more slowly.',
      ReasonKind.mateMissed when reason.mateIn! > _nearMate =>
        '${mine ? 'You could have won' : 'Your opponent could have won'} by '
            'keeping up the attack: there was a long but forced mate.',
      ReasonKind.mateMissed =>
        mine
            ? 'You had mate in ${reason.mateIn} here.'
            : 'Your opponent had mate in ${reason.mateIn} but missed it.',
      ReasonKind.pieceLost when reason.recaptured =>
        mine
            ? 'Your opponent takes back on ${reason.square!.name}, and this '
                  'exchange costs you about $material.'
            : 'Your opponent went wrong: you take back on '
                  '${reason.square!.name}, and this exchange wins you about '
                  '$material.',
      ReasonKind.pieceLost =>
        mine
            ? _pieceLost(reason, step, material, cause)
            : 'Your opponent went wrong: now you can take '
                  '${_owned(reason.pieces.first, mine: false)}. That wins '
                  'about $material.',
      ReasonKind.fork =>
        mine
            ? 'Now your opponent can attack several of your pieces with one '
                  'move: ${forked()}. This is called a "fork", and you cannot '
                  'save them all.'
            : 'Your opponent went wrong: now you can attack several of their '
                  'pieces with one move: ${forked()}. This is called a "fork".',
      // Nima ketishini ko'rsatib bo'lmasa, miqdorini ham aytmaymiz.
      ReasonKind.materialLost
          when fallen.isEmpty && chained.isEmpty && reason.material < 5 =>
        withChange(
          mine
              ? "The damage is not visible at once: it shows a few moves later."
              : "Your opponent went wrong, but your gain shows only a few moves later.",
        ),
      ReasonKind.materialLost => withChange(
        mine
            ? _pick(step, [
                'In a few moves you will lose about $material.'
                    '$fallen',
                'The damage is not visible at once: in a few moves you lose '
                    'about $material.$fallen',
              ])
            : 'Your opponent went wrong: in a few moves you can win about '
                  '$material.$fallen',
      ),
      ReasonKind.materialMissed => withChange(
        mine
            ? _pick(step, [
                'There was a chance to win about $material here.$how',
                'A missed chance: you could have won about $material.$how',
              ])
            : 'Your opponent could have won about $material but missed '
                  'it.$how',
      ),
      ReasonKind.slowDevelopment => withChange(
        mine
            ? _pick(step, const [
                'Early in the game it is more important to bring out your '
                    'pieces and castle to safety.',
                'There was no hurry with this move: your pieces are not in '
                    'play yet.',
              ])
            : 'Your opponent lost time instead of bringing out their pieces.',
      ),
      ReasonKind.castlingLost => withChange(
        mine
            ? 'You can no longer castle: your king stays in the centre, where '
                  'it is more exposed.'
            : 'Your opponent can no longer castle: their king stays in the '
                  'centre.',
      ),
      ReasonKind.badTrade => withChange(
        mine
            ? 'An even trade, but it helped your opponent more.'
            : 'Your opponent made a trade that does not help them.',
      ),
      ReasonKind.positional =>
        change ??
            (isBig
                ? '${mine ? 'You lost no material, but your' : 'Your opponent lost no material, but their'} '
                      'position got much worse. The difference shows a few '
                      'moves later.'
                : mine
                ? _pick(step, const [
                    'You lost no material, but your position got a bit worse.',
                    'A small inaccuracy: nothing was lost, but there was a '
                        'stronger move.',
                    'This move made things a little easier for your opponent.',
                  ])
                : _pick(step, const [
                    'Your opponent lost no material, but their position got a '
                        'bit worse.',
                    'Your opponent played slightly inaccurately.',
                  ])),
    };
    return switch (reason.kind) {
      ReasonKind.pieceLost ||
      ReasonKind.fork ||
      ReasonKind.mateAllowed => [text, ...chained].join(' '),
      _ => text,
    };
  }

  static const _hardToSave = ' It is hard to save them all.';

  /// Bundan uzoq matni boshlovchi ko'ra olmaydi.
  static const _nearMate = 5;

  /// Yutish ehtimoli bundan yuqori bo'lsa, o'yin hali ham yutuq.
  static const _stillWon = 90.0;

  /// ` Your pawn on d5 falls.`
  static String _fallen(MoveReason reason, {required bool mine}) =>
      reason.square == null
      ? ''
      : ' ${_capitalize(_owned(reason.pieces.first, mine: mine))} on '
            '${reason.square!.name} falls.';

  /// `first "...", then "..."` yoki bitta yurishning o'zi.
  String _path(LineGain gain) {
    final moves = [
      for (final (i, step) in gain.path.indexed)
        '${i == 0
                ? ''
                : gain.isAnswer(step)
                ? ', in reply '
                : ', then '}'
            '"${suggestMove(step.before, step.move)}"',
    ];
    return switch (moves.length) {
      0 => '',
      1 => ': ${moves.single}',
      _ => ': first ${moves.join()}',
    };
  }

  @override
  String route(LineGain gain) => "It goes like this${_path(gain)}.";

  @override
  String loss(LineGain gain, {required bool mine}) {
    final what = gain.role == null
        ? '${mine ? 'you lose' : 'your opponent loses'} about '
              '${_materialText(gain.material)}'
        : '${_owned(gain.role!, mine: mine)} on ${gain.square.name} '
              '${gain.isLate
                  ? 'becomes hard to hold and falls in a few moves'
                  : gain.isOpen
                  ? 'is in danger'
                  : 'is lost'}';
    return '${_capitalize(what)}${_path(gain)}.';
  }

  @override
  String missedGain(LineGain gain, {required bool mine}) {
    final what = gain.role == null
        ? 'about ${_materialText(gain.material)}'
        : '${_owned(gain.role!, mine: !mine)} on ${gain.square.name}';
    if (gain.role != null && (gain.isLate || gain.isOpen)) {
      return '${mine ? 'You' : 'Your opponent'} could have gone after '
          '$what${_path(gain)}.';
    }
    return '${mine ? 'You' : 'Your opponent'} could have won $what'
        '${_path(gain)}.';
  }

  @override
  String help(Help help, {required bool mine}) {
    final Help(:kind, :at, :square) = help;
    String target() =>
        'the ${_name(at.board.roleAt(square!)!)} on ${square.name}';
    final how = switch (kind) {
      HelpKind.captures => 'it takes the attacking piece itself',
      HelpKind.escapes => 'it moves ${target()} out of danger',
      HelpKind.occupies => 'it takes the ${square!.name} square first',
      HelpKind.blocks =>
        'standing on ${square!.name}, it blocks the line of attack',
      HelpKind.pins =>
        'it pins the attacking piece: if that moves, the king behind it is '
            'exposed',
      HelpKind.guards =>
        'it guards ${square!.name}, so a piece landing there can be taken',
      HelpKind.defends => 'it protects ${target()}',
    };
    return '"${suggestMove(at, help.move)}" would have prevented this: $how.';
  }

  @override
  String insight(Insight insight, {required bool mine}) {
    final Insight(:kind, :piece, :square) = insight;
    String play(StoryMove step) => '"${suggestMove(step.before, step.move)}"';
    String later() {
      final second = (before: insight.at!, move: insight.move!);
      return 'first ${play(insight.first!)}, then ${play(second)}. '
          '${idea(insight.idea!, mine: kind == InsightKind.laterHit ? !mine : mine)}';
    }

    final whose = mine ? 'your' : "the opponent's";
    final other = mine ? "the opponent's" : 'your';
    return switch (kind) {
      InsightKind.threatIgnored =>
        '${mine ? 'Your opponent was already threatening something, and you did not stop it.' : 'You were already threatening something, and your opponent did not stop it.'} '
            '${moveWithIdea(insight, byMe: !mine)}${_loose(insight)}',
      InsightKind.allowedHit =>
        'Now ${mine ? 'your opponent has' : 'you have'} a strong reply. '
            '${moveWithIdea(insight, byMe: !mine)}${_loose(insight)}',
      InsightKind.pinnedHit =>
        '"${suggestMove(insight.at!, insight.move!)}" attacks '
            '${_owned(piece!, mine: mine)} on ${square!.name}. It is pinned: '
            'if it moves, the ${_name(insight.behind!)} behind it is exposed.',
      InsightKind.missedIdea =>
        '${mine ? 'There was a stronger move.' : 'Your opponent had a stronger move.'} '
            '${moveWithIdea(insight, byMe: mine)}',
      InsightKind.laterHit =>
        'Now ${mine ? 'your opponent' : 'you'} can play like this: ${later()}',
      InsightKind.laterChance =>
        '${mine ? 'There was' : 'Your opponent had'} a stronger plan: '
            '${later()}',
      InsightKind.wrongRecapture =>
        'It was better to take on ${square!.name} with the ${_name(piece!)}.'
            '${insight.first == null ? '' : ' Now the ${_name(insight.behind!)} gets traded off there: "${suggestMove(insight.first!.before, insight.first!.move)}".'}',
      InsightKind.doubledPawns when piece != null =>
        'It was right to take with the ${_name(piece)}. Now two pawns stand '
            'on one file and cannot protect each other.',
      InsightKind.doubledPawns =>
        'After the coming trade two of $whose pawns stand on one file and '
            'cannot protect each other.',
      InsightKind.shelterBroken =>
        'The pawns in front of $whose king get broken in the coming trade, so '
            'the king is easier to attack.',
      InsightKind.missedShelter =>
        '"${suggestMove(insight.at!, insight.move!)}" would have broken the '
            'pawns in front of $other king and made it easier to attack.',
      InsightKind.kingDragged =>
        'In the coming trade $whose king has to take back itself, and after '
            'that castling is impossible.',
      InsightKind.kingDriven =>
        '"${suggestMove(insight.at!, insight.move!)}" forces $whose king to move, '
            'and after that castling is impossible.',
      InsightKind.castleFirst =>
        'It was time to castle first: $whose king is not safe yet.',
      InsightKind.squareGivenUp =>
        'The pawn no longer guards ${square!.name}, so '
            '${_owned(piece!, mine: !mine)} can settle there.',
      InsightKind.blocksPawn =>
        'The ${_name(piece!)} blocks ${mine ? 'your' : 'their'} own pawn on '
            '${square!.name}, so the pieces behind it are harder to bring out.',
      InsightKind.helpsRecapture =>
        'This trade helps ${mine ? 'your opponent' : 'you'}: '
            '${_owned(piece!, mine: !mine)} takes back on ${square!.name} and '
            'reaches an active square.',
      InsightKind.tradesWhenBehind =>
        '${mine ? 'Your opponent has' : 'You have'} more material, so trading '
            '${_name(piece!)}s does not help ${mine ? 'you' : 'them'}: with '
            'fewer pieces the difference matters more.',
      InsightKind.movedAgain =>
        'This ${_name(piece!)} was already in play. It was more useful to '
            'bring out the knights and bishops that are still at home.',
      InsightKind.passerRuns =>
        '${_capitalize(other)} pawn on ${square!.name} now runs towards '
            'becoming a queen: it had to be stopped.',
      InsightKind.passerClose =>
        '${_capitalize(other)} pawn on ${square!.name} is one step from '
            'becoming a queen. "${suggestMove(insight.at!, insight.move!)}" '
            'would have helped to stop it.',
      InsightKind.leftToTrade =>
        '${_capitalize(_owned(piece!, mine: mine))} on ${square!.name} was '
            'under attack and it was better to move it away. Now '
            '${_owned(insight.behind!, mine: !mine)} takes it and it is traded '
            'off.',
      InsightKind.givenBishop =>
        '${mine ? 'You' : 'Your opponent'} gave up a bishop for a knight '
            'without need. ${mine ? 'Your opponent still has' : 'You still have'} '
            'both bishops, and together they control many squares.',
      InsightKind.centreGiven =>
        'Now ${mine ? "the opponent's" : 'your'} pawn can go to '
            '${square!.name} and take the centre. '
            '"${suggestMove(insight.at!, insight.move!)}" would have fought '
            'for that square.',
      InsightKind.missedCentre =>
        '"${suggestMove(insight.at!, insight.move!)}" would have taken more of '
            'the centre, and pieces have more freedom there.',
      InsightKind.guardLeft =>
        'The ${_name(piece!)} was guarding ${square!.name}. Now it has left, '
            'and ${mine ? 'your opponent' : 'you'} can go there: '
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.lineOpened =>
        'The ${_name(piece!)} was blocking a line. When it left '
            '${square!.name}, the way opened for '
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.defenceBlocked =>
        '${mine ? 'Your' : "The opponent's"} own piece on '
            '${insight.squares.first.name} gets in the way: the '
            '${_name(piece!)} no longer protects the '
            '${_name(insight.behind!)} on ${square!.name}. That allows '
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.kingHunted =>
        'Now ${mine ? 'your opponent chases your' : "you chase the opponent's"} '
            'king with one check after another. The first one is '
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.queensOff =>
        'After this move the queens get traded. It was better for '
            '${mine ? 'you' : 'your opponent'} to keep them on the board.',
      InsightKind.missedQueenTrade =>
        '"${suggestMove(insight.at!, insight.move!)}" would have led to a '
            'queen trade'
            '${insight.loose ? ': trading helps the side with more material' : ', which was better for ${mine ? 'you' : 'your opponent'}'}.',
      InsightKind.missedRookTrade =>
        '"${suggestMove(insight.at!, insight.move!)}" would have led to a '
            'rook trade. With more material, every trade makes winning '
            'easier.',
      InsightKind.perpetual =>
        'Now ${mine ? 'your opponent' : 'you'} can give check after check, and '
            'the king cannot hide. The win turns into a draw.',
      InsightKind.emptyCheck =>
        'The check gained nothing: the king simply steps to ${square!.name}. '
            'A check is useful only when it wins something.',
      InsightKind.pawnGrab =>
        'The pawn on ${square!.name} was not worth the time. '
            '${mine ? 'Your opponent uses' : 'You can use'} that move for '
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.bringOut =>
        'The ${_name(piece!)} on ${square!.name} is still at home. It was time '
            'to bring it into play: '
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.kingForward =>
        'With few pieces left the king becomes a strong piece. It was time to '
            'move it forward: "${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.pinnedGuard =>
        '"${suggestMove(insight.at!, insight.move!)}" cannot simply be answered by taking back: $whose '
            '${_name(piece!)} on ${square!.name} is pinned, and the '
            '${_name(insight.behind!)} behind it would be exposed.',
      InsightKind.chased =>
        'The ${_name(piece!)} does not stand well on ${square!.name}: it can '
            'be driven away by "${suggestMove(insight.at!, insight.move!)}". Moving it again costs time.',
      InsightKind.pressure =>
        '"${suggestMove(insight.at!, insight.move!)}" would have put pressure on '
            '${_owned(piece!, mine: !mine)} on ${square!.name}'
            '${insight.behind == null ? '' : ', together with the ${_name(insight.behind!)}'}.',
      InsightKind.pressured =>
        'Now ${mine ? 'your opponent' : 'you'} can play '
            '"${suggestMove(insight.at!, insight.move!)}" and put pressure on '
            '${_owned(piece!, mine: mine)} on ${square!.name}'
            '${insight.behind == null ? '' : ', together with the ${_name(insight.behind!)}'}.',
      InsightKind.preparesCentre =>
        'It was better to play "${suggestMove(insight.first!.before, insight.first!.move)}" first and then '
            '"${suggestMove(insight.at!, insight.move!)}": that builds a strong centre.',
      InsightKind.protects =>
        '"${suggestMove(insight.at!, insight.move!)}" would have protected the ${_name(piece!)} on '
            '${square!.name}: ${_owned(insight.behind!, mine: !mine)} is '
            'aiming at it.',
      InsightKind.tempoCheck =>
        'Now ${mine ? 'your opponent has' : 'you have'} the check '
            '"${suggestMove(insight.at!, insight.move!)}", and the king has to respond. After '
            '"${suggestMove(insight.first!.before, insight.first!.move)}" that check would not work.',
      InsightKind.bishopShut =>
        '"${suggestMove(insight.at!, insight.move!)}" shuts the line of $whose bishop on '
            '${square!.name}: it controls far fewer squares.',
      InsightKind.bishopTaken =>
        'Now ${mine ? 'your opponent' : 'you'} can trade a knight for $whose '
            'bishop on ${square!.name} and keep both bishops. Two bishops '
            'control many squares together.',
      InsightKind.betterPlan =>
        '${mine ? 'There was a more useful move.' : 'Your opponent had a more useful move.'} '
            '${moveWithIdea(insight, byMe: mine)}',
      InsightKind.lostPawnEnding =>
        'After the coming trade only kings and pawns are left, and that '
            'endgame is winning for ${mine ? 'your opponent' : 'you'}. It was '
            'better to keep the pieces on the board.',
      InsightKind.mateWasNear =>
        'The mate threat was there before this move: it starts with '
            '"${suggestMove(insight.at!, insight.move!)}". ${mine ? 'You' : 'Your opponent'} did not stop it.',
    };
  }

  /// Bir xil donalar ikkita bo'lsa, qaysi biri ekani katagidan bilinadi.
  static String _spot(MoveIdea idea) =>
      idea.arrows.isEmpty ? '' : ' on ${idea.arrows.first.$2.name}';

  static String _loose(Insight insight) => insight.trapped
      ? ' It has no safe square to go to.'
      : insight.loose
      ? ' Nothing defends it.'
      : '';

  static String _pieceLost(
    MoveReason reason,
    GameStep step,
    String material,
    MoveCause? cause,
  ) {
    final piece = _owned(reason.pieces.first, mine: true);
    if (cause != null) {
      return 'Now your opponent can take $piece. You lose about $material.';
    }
    final moved = reason.square == step.move!.to;
    return moved
        ? 'You moved into an attack: your opponent can take $piece. You lose '
              'about $material.'
        : reason.isDefended
        ? 'You left $piece under attack: the defence is not enough and your '
              'opponent can take it. You lose about $material.'
        : 'You left $piece undefended, and now your opponent can take it. You '
              'lose about $material.';
  }

  static String _squares(num count) =>
      count == 1 ? '1 square' : '$count squares';

  @override
  String cause(MoveCause cause, {required bool mine}) {
    final at = 'on ${cause.square?.name}';
    final attacker = cause.attacker == null
        ? ''
        : _owned(cause.attacker!, mine: !mine);
    String victim() => '${_owned(cause.victim!, mine: mine)} $at';
    return switch (cause.kind) {
      CauseKind.ignoredAttack =>
        mine
            ? "Your opponent's last move attacked ${victim()}, and you did not "
                  'respond to it.'
            : 'Your last move attacked ${victim()}, and they did not respond '
                  'to it.',
      CauseKind.oldAttack =>
        'The danger was there before this move: $attacker was already aiming '
            'at ${victim()}.',
      CauseKind.ignoredMate =>
        '${_capitalize(attacker)} was already threatening mate in one. '
            '${mine ? 'You did not notice it.' : 'Your opponent did not notice it.'}',
      CauseKind.ignoredFork =>
        'The danger was there before this move: $attacker was ready to go to '
            '${cause.square!.name}.',
      CauseKind.leftDefence =>
        'The piece that moved was defending ${victim()}. Without it there is '
            'not enough protection.',
      CauseKind.openedLine =>
        'The piece that moved was blocking a line. Now $attacker attacks '
            '${victim()}.',
      CauseKind.steppedIntoAttack =>
        '${_capitalize(attacker)} controls ${cause.square!.name}. '
            '${cause.defended ? 'There is a defender, but it is not enough: the trade still favours ${mine ? 'your opponent' : 'you'}.' : 'Nothing defends ${_owned(cause.victim!, mine: mine)} there.'}',
    };
  }

  @override
  String gainedFactor(FactorGap gap, {required bool mine}) {
    final FactorGap(:now, :other) = gap;
    final control = mine ? 'you control' : 'your opponent controls';
    return switch (gap.factor) {
      Factor.center =>
        'Strengthens the centre: $control $now of the four central squares '
            '(it was $other).',
      Factor.kingDanger =>
        "${mine ? 'Your' : "The opponent's"} king is safer: the attacked "
            'squares around it went from $other to $now.',
      Factor.activity =>
        "${mine ? 'Your' : "The opponent's"} pieces are freer: they have "
            '${_squares(now)} to go to (it was $other).',
      _ => 'Takes more space: $control ${_squares(now)} (it was $other).',
    };
  }

  @override
  String alternative(
    Alternative alternative,
    MoveFacts other, {
    required bool mine,
  }) {
    final result = switch (alternative.mateIn) {
      final moves? =>
        '${mine ? 'your opponent' : 'you'} would have mate in $moves',
      null =>
        'the result would be worse by about '
            '${_materialText(alternative.material)}',
    };
    return 'After another move, for example "${suggestion(other)}", $result.';
  }

  /// `my knight goes to f7`.
  static String _iPlay(MoveFacts facts) {
    final MoveFacts(:piece, :to, :captured, :promotion) = facts;
    if (facts.castlesShort != null) return 'I castle';
    if (piece == null || to == null) return 'I play ${facts.san}';
    return [
      'my ${_name(piece)}',
      captured == null
          ? 'goes to ${to.name}'
          : 'takes your ${_name(captured)} on ${to.name}',
      if (promotion != null) 'and becomes a ${_name(promotion)}',
      if (facts.isCheck && !facts.isCheckmate) 'with check',
    ].join(' ');
  }

  /// Shu yurish nima beradi: `I attack your king and rook at once`.
  static String? _then(MoveIdea idea) {
    final MoveIdea(:targets, :piece) = idea;
    return switch (idea.kind) {
      IdeaKind.fork =>
        targets.length == 2 && targets.first == targets.last
            ? 'I attack both your ${_name(targets.first)}s at once'
            : 'I attack your '
                  '${distinctTargets(targets).map(_name).join(' and ')} at once',
      IdeaKind.discovered =>
        'it opens my ${_name(piece!)} behind it, which attacks your '
            '${_name(targets.first)}',
      IdeaKind.mateThreat => 'I threaten checkmate on the next move',
      IdeaKind.threat => 'I then win your ${_name(targets.first)} with check',
      IdeaKind.pin =>
        'your ${_name(targets.first)} is pinned: your '
            '${_name(targets.last)} stands behind it',
      IdeaKind.attack => 'I attack your ${_name(targets.first)}',
      _ => null,
    };
  }

  @override
  String myIdea(MoveIdea idea) => switch (idea) {
    MoveIdea(kind: IdeaKind.trade, material: != 0) =>
      'I am ahead, so an even trade helps me.',
    MoveIdea(kind: IdeaKind.seventhRank) =>
      'My rook enters your camp and presses on your pawns.',
    MoveIdea(kind: IdeaKind.passedPawn) =>
      'I push my passed pawn: none of your pawns are in its way, and it gets '
          'closer to becoming a queen.',
    _ => super.myIdea(idea).replaceAll('their ', 'my '),
  };

  @override
  String warning(CoachVerdict verdict) {
    switch (verdict.end) {
      case CoachEnd.stalemate:
        return 'After this move I have no legal moves: that is stalemate, a '
            'draw. And you are winning.';
      case CoachEnd.repetition:
        return 'The position repeats for the third time and the game is a '
            'draw. You are winning, so look for another way.';
      case CoachEnd():
        return 'After this move the game is a draw. And you are winning.';
      case null:
    }
    final reason = verdict.review.reason;
    final reply = verdict.review.replyMove;
    final material = _materialText(reason?.material ?? 0);
    if (reason?.kind == ReasonKind.mateMissed) {
      return 'You can checkmate me in ${reason!.mateIn} right now. Look '
          'closely at my king.';
    }
    if (verdict.isChance) {
      return 'You can win about $material right now. Look closely at my '
          'pieces.';
    }
    if (reason == null || reply == null) {
      return 'After this move your position gets much worse.';
    }
    final facts = MoveFacts.of(verdict.current.position, reply);
    final play = _iPlay(facts);
    if (reason.kind == ReasonKind.mateAllowed) {
      return facts.isCheckmate
          ? 'Now $play and it is checkmate.'
          : 'I can now checkmate you in ${reason.mateIn}. First $play, and it '
                'is hard to escape.';
    }
    final loses = switch (reason.kind) {
      ReasonKind.pieceLost ||
      ReasonKind.fork ||
      ReasonKind.materialLost => true,
      _ => false,
    };
    final then = reason.kind == ReasonKind.fork
        ? _then(MoveIdea(IdeaKind.fork, targets: reason.pieces))
        : verdict.threats.map(_then).nonNulls.firstOrNull;
    return [
      if (reason.kind == ReasonKind.castlingLost) 'You can no longer castle.',
      if (then != null) ...[
        'If $play, $then.',
        loses ? 'You lose about $material.' : 'Your position gets much worse.',
      ] else if (reason.kind == ReasonKind.pieceLost)
        'Now $play and you lose about $material.'
      else if (loses)
        'Now $play, and in a few moves you lose about $material.'
      else
        'Now $play, and your position gets much worse.',
    ].join(' ');
  }

  @override
  String lineResult(
    Punishment line, {
    required bool mine,
    required bool isBetter,
  }) {
    if (line.isMate) return "Result: checkmate, the game ends here.";
    final material = _materialText(line.materialLost);
    return line.materialLost > 0
        ? "Result: you ${mine ? 'lose' : 'win'} about $material."
        : !isBetter
        ? "Result: nobody won material and the position holds."
        : "Result: nobody won material, but ${mine ? "your opponent's" : 'your'} position is better.";
  }

  @override
  String punishmentResult(Punishment punishment, Factor? loss) {
    if (punishment.isMate) return 'Result: checkmate, the game ends here.';
    if (punishment.materialLost > 0) {
      return 'Result: you lost about ${_materialText(punishment.materialLost)}. '
          'That is the price of the mistake.';
    }
    return switch (loss) {
      Factor.territory =>
        'You lost no material, but the territory is mine now: your pieces have '
            'less room and mine have more.',
      Factor.center =>
        'You lost no material, but the center is mine now: my pieces can quickly '
            'reach any part of the board.',
      Factor.activity =>
        'You lost no material, but your pieces became passive: they have fewer safe '
            'squares to go to.',
      Factor.kingDanger =>
        'You lost no material, but the squares around your king got weaker: it is '
            'easier for me to attack.',
      _ =>
        'You have lost no material yet, but the initiative is mine now. The harm '
            'will show later.',
    };
  }

  @override
  String mistakeKind(ReasonKind kind) => switch (kind) {
    ReasonKind.mateAllowed => "Missing the opponent's mate",
    ReasonKind.mateMissed => 'Missing your own mate',
    ReasonKind.pieceLost => 'Undefended piece',
    ReasonKind.fork => 'Walking into a fork',
    ReasonKind.materialLost => 'Losing a piece in a few moves',
    ReasonKind.materialMissed => 'Missing a winning move',
    ReasonKind.slowDevelopment => 'Bringing pieces out late',
    ReasonKind.castlingLost => 'Losing the right to castle',
    ReasonKind.badTrade => 'Bad trade',
    ReasonKind.positional => 'Making the position worse',
  };

  @override
  String mistakeAdvice(ReasonKind kind) => switch (kind) {
    ReasonKind.mateAllowed =>
      'Before you move, look at the checks your opponent has: does your king '
          'have somewhere to go?',
    ReasonKind.mateMissed =>
      "When the opponent's king is open, look at every checking move first.",
    ReasonKind.pieceLost =>
      'Before you move, ask yourself: can my opponent take something for free '
          'after this?',
    ReasonKind.fork =>
      "Watch where the opponent's knight can jump: is there a square from "
          'which it attacks two of your pieces?',
    ReasonKind.materialLost =>
      "Think of your opponent's strongest reply and then of yours: look at "
          'least two moves ahead.',
    ReasonKind.materialMissed =>
      "On every move, look for the opponent's undefended pieces first: can "
          'you take or attack them?',
    ReasonKind.slowDevelopment =>
      'In the first 10 moves bring out your knights and bishops and castle. '
          'Do not move the same piece twice without a reason.',
    ReasonKind.castlingLost =>
      'Early in the game leave the king alone and do not delay castling.',
    ReasonKind.badTrade =>
      'Before trading, ask: will the piece my opponent takes back with end up '
          'on a better square?',
    ReasonKind.positional =>
      'With no clear plan, move your worst piece to a better square and check '
          'that your king is safe.',
  };

  @override
  String idea(MoveIdea idea, {required bool? mine}) {
    // Nishon raqib tomonniki, himoyalanadigan dona esa yurgan tomonniki.
    final byMe = mine ?? true;
    String target(Role role) => _owned(role, mine: !byMe);
    String own(Role role) =>
        '${mine == true ? 'your' : 'their'} ${_name(role)}';

    String move() => '${_name(idea.piece!)} to ${idea.threat!.to.name}';
    final targets = idea.targets;
    // "your king and rook": egasi bir marta aytiladi.
    String all(String Function(Role) owned, Iterable<Role> roles) =>
        [owned(roles.first), ...roles.skip(1).map(_name)].join(' and ');
    return switch (idea.kind) {
      IdeaKind.fork =>
        'Fork: attacks ${all(target, targets)} at once.'
            '${idea.escapable ? '' : _hardToSave}',
      IdeaKind.promotion => 'The pawn becomes a ${_name(idea.piece!)}.',
      IdeaKind.winsPiece => 'Takes ${target(targets.first)} for free.',
      IdeaKind.goodTrade =>
        'A good trade: takes ${target(targets.first)} and wins about '
            '${_materialText(idea.material)}.',
      IdeaKind.removeAttacker =>
        'Removes the attacker: takes ${target(targets.first)} and saves '
            '${all(own, targets.skip(1))}.',
      IdeaKind.discovered =>
        'Opens a line: now the ${_name(idea.piece!)} behind attacks '
            '${target(targets.first)}.',
      IdeaKind.mateThreat => 'Threat: mate next move (${move()}).',
      IdeaKind.threat =>
        'Threat: next move the ${move()} gives check and wins '
            '${target(targets.first)}.',
      IdeaKind.attack when idea.arrows.length > 1 =>
        'Attacks ${target(targets.first)}${_spot(idea)} and the '
            '${_name(targets[1])} on ${idea.arrows[1].$2.name} at once.',
      IdeaKind.attack => 'Attacks ${target(targets.first)}${_spot(idea)}.',
      IdeaKind.pin =>
        'Pins ${target(targets.first)}: if it moves, the '
            '${_name(targets.last)} behind it is exposed.',
      IdeaKind.recapture => 'Takes back ${target(targets.first)}.',
      IdeaKind.escape => 'Saves ${own(targets.first)} from attack.',
      IdeaKind.defend => 'Defends ${own(targets.first)}.',
      IdeaKind.castle =>
        'Takes the king to safety and brings the rook into play.',
      IdeaKind.evadeCheck => 'Gets out of check.',
      IdeaKind.preventsMate =>
        byMe
            ? 'Stops the mate threat: otherwise the opponent would mate next '
                  'move (${move()}).'
            : 'Stops your mate threat (${move()}).',
      IdeaKind.onlyMove => 'There was no other move here.',
      IdeaKind.trade => switch ((mine, idea.material)) {
        (_, 0) =>
          'An even trade: ${_name(idea.piece!)} for ${_name(targets.first)}.',
        (true, _) =>
          'You are ahead, so an even trade helps you: fewer pieces make it '
              'easier to win.',
        (null, _) =>
          'An even trade helps the side that is ahead: fewer pieces make it '
              'easier to win.',
        (false, _) =>
          'Your opponent is ahead, so they are happy with an even trade.',
      },
      IdeaKind.passedPawn =>
        'Pushes the passed pawn: no enemy pawn is in its way, and it gets '
            'closer to becoming a queen.',
      IdeaKind.blockade =>
        byMe
            ? "Blocks the opponent's pawn on its way to becoming a queen."
            : 'Blocks your pawn on its way to becoming a queen.',
      IdeaKind.openFile =>
        'Puts the rook on an open file: no pawns are on it, so the rook '
            'reaches far.',
      IdeaKind.seventhRank =>
        byMe
            ? "The rook enters the opponent's camp and presses on the pawns "
                  'and the king there.'
            : "The opponent's rook enters your camp and presses on your pawns.",
      IdeaKind.outpost =>
        'Puts the ${_name(idea.piece!)} on a strong square: a pawn protects '
            "it and ${byMe ? "the opponent's" : 'your'} pawns cannot drive it "
            'away.',
      IdeaKind.luft =>
        'Gives the king a way out: less danger of a back-rank mate.',
      IdeaKind.supportCenter => 'Supports ${own(Role.pawn)} in the centre.',
      IdeaKind.challengeCenter =>
        'Puts pressure on ${target(Role.pawn)} in the centre.',
      IdeaKind.opensBishop => 'Opens the way for the bishop.',
      IdeaKind.kingActive =>
        'Brings the king closer to the centre: with few pieces left, the king '
            'is strong too.',
      IdeaKind.activity => () {
        final (was, now) = idea.squares!;
        return 'Makes the ${_name(idea.piece!)} more active: it now controls '
            '$now squares instead of $was.';
      }(),
      IdeaKind.develop => 'Brings the ${_name(idea.piece!)} into play.',
      IdeaKind.center => 'Takes the centre and opens the way for the pieces.',
    };
  }
}
