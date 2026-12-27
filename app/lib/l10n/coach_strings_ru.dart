import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';

import 'coach_strings.dart';
import 'strings_ru.dart' show ruCount;

/// Yurish hozirgi zamonda aytiladi ("идёт", "берёт"): o'tgan zamonda fe'l
/// donaning rodiga qarab o'zgarardi.
class RuCoachStrings extends CoachStrings {
  const RuCoachStrings();

  /// Kim? Nima?
  static String _name(Role role) => switch (role) {
    Role.pawn => 'пешка',
    Role.knight => 'конь',
    Role.bishop => 'слон',
    Role.rook => 'ладья',
    Role.queen => 'ферзь',
    Role.king => 'король',
  };

  /// Kimni? Nimani?
  static String _object(Role role) => switch (role) {
    Role.pawn => 'пешку',
    Role.knight => 'коня',
    Role.bishop => 'слона',
    Role.rook => 'ладью',
    Role.queen => 'ферзя',
    Role.king => 'короля',
  };

  @override
  String quote(String text) => '«$text»';

  static bool _feminine(Role role) => role == Role.pawn || role == Role.rook;

  /// `вашего коня` yoki `коня соперника`.
  static String _ownedObject(Role role, {required bool mine}) => mine
      ? '${_feminine(role) ? 'вашу' : 'вашего'} ${_object(role)}'
      : '${_object(role)} соперника';

  /// `своего коня`.
  static String _selfObject(Role role) =>
      '${_feminine(role) ? 'свою' : 'своего'} ${_object(role)}';

  static String _capitalize(String text) =>
      text[0].toUpperCase() + text.substring(1);

  static String _mateIn(int moves) =>
      'мат в ${ruCount(moves, 'ход', 'хода', 'ходов')}';

  /// Material miqdorini tanish dona bilan tushuntiradi: `примерно ладью`.
  static String _materialText(int value) => switch (value) {
    <= 1 => 'одну пешку',
    2 => 'две пешки',
    <= 4 => 'коня или слона',
    <= 7 => 'ладью',
    _ => 'ферзя',
  };

  @override
  String glyphTitle(MoveGlyph glyph) => switch (glyph) {
    MoveGlyph.brilliant => 'Блестящий ход',
    MoveGlyph.great => 'Сильный ход',
    MoveGlyph.best => 'Лучший ход',
    MoveGlyph.excellent => 'Отличный ход',
    MoveGlyph.good => 'Хороший ход',
    MoveGlyph.interesting => 'Интересный ход',
    MoveGlyph.book => 'Книжный ход',
    MoveGlyph.inaccuracy => 'Неточность',
    MoveGlyph.miss => 'Упущенная возможность',
    MoveGlyph.mistake => 'Ошибка',
    MoveGlyph.blunder => 'Грубая ошибка',
  };

  @override
  String glyphMeaning(MoveGlyph glyph) => switch (glyph) {
    MoveGlyph.brilliant => 'Сильнейший ход, найденный с жертвой фигуры',
    MoveGlyph.great => 'Единственный хороший ход в позиции',
    MoveGlyph.best => 'Компьютер сыграл бы так же',
    MoveGlyph.excellent => 'Почти не уступает лучшему',
    MoveGlyph.good => 'Хорошо, но был ход сильнее',
    MoveGlyph.interesting => 'Риск с жертвой фигуры, но не ошибка',
    MoveGlyph.book => 'Известный дебютный ход',
    MoveGlyph.inaccuracy => 'Небольшая ошибка, положение чуть хуже',
    MoveGlyph.miss => 'Не использована ошибка соперника или мат',
    MoveGlyph.mistake => 'Ход, заметно ухудшивший положение',
    MoveGlyph.blunder => 'Ошибка, которая может изменить исход партии',
  };

  @override
  String advantage(Advantage advantage) => switch (advantage) {
    Advantage.winning => 'Вы выигрываете',
    Advantage.better => 'Перевес у вас',
    Advantage.equal => 'Силы равны',
    Advantage.worse => 'Перевес у соперника',
    Advantage.losing => 'Соперник выигрывает',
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
      Advantage.winning => 'Вы выигрывали',
      Advantage.better => 'Перевес был у вас',
      Advantage.equal => 'Силы были равны',
      Advantage.worse => 'Перевес был у соперника',
      Advantage.losing => 'Соперник выигрывал',
    };
    final now = switch (after) {
      Advantage.winning => 'выигрываете вы',
      Advantage.better => 'перевес у вас',
      Advantage.equal => 'силы равны',
      Advantage.worse => 'перевес у соперника',
      Advantage.losing => 'выигрывает соперник',
    };
    return '$was, теперь $now.';
  }

  static const _clearLoss = 10.0;

  static String _pick(GameStep step, List<String> texts) =>
      texts[step.position.fullmoves % texts.length];

  @override
  String pieceHint(Role role) => 'Ходите отмеченной фигурой: ${_name(role)}.';

  static String _ending(String text, MoveFacts facts) {
    if (facts.isCheckmate) return '$text, мат!';
    return facts.isCheck ? '$text, шах' : text;
  }

  @override
  String move(MoveFacts facts) => _ending(switch (facts) {
    MoveFacts(castlesShort: final short?) =>
      short ? 'Короткая рокировка' : 'Длинная рокировка',
    MoveFacts(:final piece?, :final to?) => [
      switch (facts.captured) {
        null => '${_capitalize(_name(piece))} идёт на ${to.name}',
        final captured =>
          '${_capitalize(_name(piece))} берёт ${_object(captured)} на '
              '${to.name}',
      },
      if (facts.promotion case final promotion?)
        'превращается в ${_object(promotion)}',
    ].join(' и '),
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
      _ending('${_capitalize(_name(piece))} на ${to.name}', facts),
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
          ? 'Мат! Вы выиграли партию.'
          : 'Мат. Соперник выиграл партию.';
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
          ? '${mine ? 'Соперник ошибся, но вы этим не воспользовались.' : 'Вы ошиблись, но соперник этим не воспользовался.'} $text'
          : text;
    }
    return switch (review.glyph) {
      MoveGlyph.brilliant =>
        mine
            ? 'Блестящая находка! Вы пожертвовали фигуру, но получили за неё '
                  'больше.'
            : 'Соперник пожертвовал фигуру, но это был его сильнейший ход.',
      MoveGlyph.great =>
        mine
            ? _pick(step, const [
                'Браво! Здесь был только один хороший ход, и вы его нашли.',
                'Сильно! Любой другой ход был бы заметно хуже.',
                'Точно: только этот ход удерживал положение.',
              ])
            : 'Соперник нашёл единственный хороший ход.',
      MoveGlyph.best =>
        mine
            ? _pick(step, const [
                'Отлично! Компьютер сыграл бы так же.',
                'Вы нашли сильнейший ход.',
                'Точная игра: лучше здесь ничего не было.',
                'Браво, это лучший ход в позиции.',
              ])
            : _pick(step, const [
                'Соперник нашёл лучший ход.',
                'Соперник сыграл точно: лучше ничего не было.',
                'Это сильнейший ход соперника.',
              ]),
      MoveGlyph.excellent || MoveGlyph.good when review.winPercent < 8 =>
        'Положение было трудным и до этого хода.',
      MoveGlyph.excellent || MoveGlyph.good when review.winPercent > 92 =>
        '${mine ? 'Вы по-прежнему выигрываете' : 'Соперник по-прежнему выигрывает'}: '
            'этот ход сохраняет победу.',
      MoveGlyph.excellent => _pick(step, const [
        'Очень хороший ход, почти не уступает сильнейшему.',
        'Положение не изменилось: ход почти равен сильнейшему.',
        'Надёжный ход. Разница с сильнейшим совсем мала.',
      ]),
      MoveGlyph.good => _pick(step, const [
        'Положение не испорчено. Был и ход чуть сильнее.',
        'Неплохо: положение сохранено, но был ход полезнее.',
        'Нормальный ход. Можно было найти и сильнее.',
      ]),
      MoveGlyph.interesting =>
        'Атака ценой фигуры. Ход рискованный, но не ошибка.',
      _ => _pick(step, const [
        'Известный дебютный ход: так начинают партию и мастера.',
        'Ход из дебютной теории, проверенный много раз.',
        'Знакомый дебютный ход. Пока всё как в книге.',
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
    String forked() => [
      for (final (i, role) in reason.pieces.indexed)
        i == 0 ? _name(role) : ' и ${_name(role)}',
    ].join();
    final text = switch (reason.kind) {
      ReasonKind.mateAllowed
          when reason.mateIn! > _nearMate && review.lostPercent < 3 =>
        '${mine ? 'Соперник уже почти выиграл' : 'Вы уже почти выиграли'}: этот '
            'ход только приближает мат.',
      ReasonKind.mateAllowed =>
        mine
            ? 'Осторожно: теперь соперник может поставить ${_mateIn(reason.mateIn!)}.'
            : 'Соперник ошибся: теперь вы можете поставить ${_mateIn(reason.mateIn!)}!',
      ReasonKind.mateMissed
          when reason.mateIn! > _nearMate && review.winPercent > _stillWon =>
        'Здесь был долгий, но форсированный мат. Этот ход тоже выигрывает, '
            'только медленнее.',
      ReasonKind.mateMissed when reason.mateIn! > _nearMate =>
        '${mine ? 'Здесь можно было выиграть' : 'Соперник мог выиграть'}, '
            'продолжая атаку: был долгий, но форсированный мат.',
      ReasonKind.mateMissed =>
        mine
            ? 'Здесь вы могли поставить ${_mateIn(reason.mateIn!)}.'
            : 'Соперник мог поставить ${_mateIn(reason.mateIn!)}, но не заметил.',
      ReasonKind.pieceLost when reason.recaptured =>
        mine
            ? 'Соперник берёт в ответ на ${reason.square!.name}, и этот '
                  'размен стоит вам примерно $material.'
            : 'Соперник ошибся: вы берёте в ответ на '
                  '${reason.square!.name} и выигрываете в этом размене '
                  'примерно $material.',
      ReasonKind.pieceLost =>
        mine
            ? _pieceLost(reason, step, material, cause)
            : 'Соперник ошибся: теперь вы можете взять '
                  '${_ownedObject(reason.pieces.first, mine: false)}. Так вы '
                  'выиграете примерно $material.',
      ReasonKind.fork =>
        mine
            ? 'Теперь соперник одним ходом нападает сразу на несколько ваших '
                  'фигур: ${forked()}. Это называется «вилка», спасти всё '
                  'сразу нельзя.'
            : 'Соперник ошибся: теперь вы одним ходом можете напасть сразу на '
                  'несколько его фигур: ${forked()}. Это называется «вилка».',
      // Nima ketishini ko'rsatib bo'lmasa, miqdorini ham aytmaymiz.
      ReasonKind.materialLost
          when fallen.isEmpty && chained.isEmpty && reason.material < 5 =>
        withChange(
          mine ? "Ущерб виден не сразу, он проявится через несколько ходов." : "Соперник ошибся, но ваша выгода проявится через несколько ходов.",
        ),
      ReasonKind.materialLost => withChange(
        mine
            ? _pick(step, [
                'Через несколько ходов вы потеряете примерно $material.'
                    '$fallen',
                'Ущерб виден не сразу: через несколько ходов вы потеряете '
                    'примерно $material.$fallen',
              ])
            : 'Соперник ошибся: за несколько ходов вы можете выиграть '
                  'примерно $material.$fallen',
      ),
      ReasonKind.materialMissed => withChange(
        mine
            ? _pick(step, [
                'Здесь можно было выиграть примерно $material.$how',
                'Возможность упущена: можно было выиграть примерно '
                    '$material.$how',
              ])
            : 'Соперник мог выиграть примерно $material, но не заметил.$how',
      ),
      ReasonKind.slowDevelopment => withChange(
        mine
            ? _pick(step, const [
                'В начале партии важнее вывести фигуры и спрятать короля '
                    'рокировкой.',
                'С этим ходом можно было не спешить: ваши фигуры ещё не '
                    'вступили в игру.',
              ])
            : 'Соперник потерял время вместо того, чтобы вывести фигуры.',
      ),
      ReasonKind.castlingLost => withChange(
        mine
            ? 'Теперь вы не сможете сделать рокировку: ваш король останется в '
                  'центре, где он менее защищён.'
            : 'Соперник больше не может сделать рокировку: его король '
                  'останется в центре.',
      ),
      ReasonKind.badTrade => withChange(
        mine
            ? 'Размен равный, но сопернику он выгоднее.'
            : 'Соперник пошёл на невыгодный для себя размен.',
      ),
      ReasonKind.positional =>
        change ??
            (isBig
                ? '${mine ? 'Вы ничего не потеряли, но ваше' : 'Соперник ничего не потерял, но его'} '
                      'положение стало заметно хуже. Разница проявится через '
                      'несколько ходов.'
                : mine
                ? _pick(step, const [
                    'Вы ничего не потеряли, но ваше положение стало чуть хуже.',
                    'Небольшая неточность: фигуры целы, но был ход сильнее.',
                    'Этот ход немного облегчил игру сопернику.',
                  ])
                : _pick(step, const [
                    'Соперник ничего не потерял, но его положение стало чуть '
                        'хуже.',
                    'Соперник сыграл немного неточно.',
                  ])),
    };
    return switch (reason.kind) {
      ReasonKind.pieceLost ||
      ReasonKind.fork ||
      ReasonKind.mateAllowed => [text, ...chained].join(' '),
      _ => text,
    };
  }

  static const _hardToSave = ' Спасти всё сразу трудно.';

  /// Bundan uzoq matni boshlovchi ko'ra olmaydi.
  static const _nearMate = 5;

  /// Yutish ehtimoli bundan yuqori bo'lsa, o'yin hali ham yutuq.
  static const _stillWon = 90.0;

  /// ` Ваша пешка на d5 теряется.`
  static String _fallen(MoveReason reason, {required bool mine}) =>
      reason.square == null
      ? ''
      : ' ${_capitalize(_nameAt(reason.pieces.first, reason.square!, mine: mine))} '
            'теряется.';

  /// `ваша пешка на d5` yoki `пешка соперника на d5`.
  static String _nameAt(Role role, Square square, {required bool mine}) =>
      '${_ownedName(role, mine: mine)} на ${square.name}';

  /// Nima bilan? `конём`, `пешкой`.
  static String _with(Role role) => switch (role) {
    Role.pawn => 'пешкой',
    Role.king => 'королём',
    _ => _become(role),
  };

  /// `сначала «…», потом «…»` yoki bitta yurishning o'zi.
  String _path(LineGain gain) {
    final moves = [
      for (final (i, step) in gain.path.indexed)
        '${i == 0
                ? ''
                : gain.isAnswer(step)
                ? ', в ответ '
                : ', потом '}'
            '«${suggestMove(step.before, step.move)}»',
    ];
    return switch (moves.length) {
      0 => '',
      1 => ': ${moves.single}',
      _ => ': сначала ${moves.join()}',
    };
  }

  @override
  String route(LineGain gain) => "Это происходит так${_path(gain)}.";

  @override
  String loss(LineGain gain, {required bool mine}) {
    final what = gain.role == null
        ? '${mine ? 'вы теряете' : 'соперник теряет'} примерно '
              '${_materialText(gain.material)}'
        : gain.isLate
        ? '${_nameAt(gain.role!, gain.square, mine: mine)} '
              'теряется через несколько ходов, защитить трудно'
        : gain.isOpen
        ? 'под угрозой ${_nameAt(gain.role!, gain.square, mine: mine)}'
        : 'теряется ${_nameAt(gain.role!, gain.square, mine: mine)}';
    return '${_capitalize(what)}${_path(gain)}.';
  }

  @override
  String missedGain(LineGain gain, {required bool mine}) {
    final what = gain.role == null
        ? 'примерно ${_materialText(gain.material)}'
        : '${_ownedObject(gain.role!, mine: !mine)} на ${gain.square.name}';
    if (gain.role != null && (gain.isLate || gain.isOpen)) {
      return '${mine ? 'Вы могли' : 'Соперник мог'} взять под прицел '
          '$what${_path(gain)}.';
    }
    return '${mine ? 'Вы могли' : 'Соперник мог'} выиграть $what'
        '${_path(gain)}.';
  }

  @override
  String help(Help help, {required bool mine}) {
    final Help(:kind, :at, :square) = help;
    String target() =>
        '${_object(at.board.roleAt(square!)!)} на ${square.name}';
    final how = switch (kind) {
      HelpKind.captures => 'этот ход забирает саму атакующую фигуру',
      HelpKind.escapes => 'этот ход уводит ${target()} от опасности',
      HelpKind.occupies => 'этот ход первым занимает поле ${square!.name}',
      HelpKind.blocks => 'фигура на ${square!.name} перекрывает линию атаки',
      HelpKind.pins =>
        'этот ход связывает атакующую фигуру: если она уйдёт, откроется '
            'король за ней',
      HelpKind.guards =>
        'этот ход берёт под охрану поле ${square!.name}, и пришедшую туда '
            'фигуру можно взять',
      HelpKind.defends => 'этот ход защищает ${target()}',
    };
    return 'Помогает «${suggestMove(at, help.move)}»: $how.';
  }

  @override
  String insight(Insight insight, {required bool mine}) {
    final Insight(:kind, :piece, :square) = insight;
    String play(StoryMove step) => '«${suggestMove(step.before, step.move)}»';
    String later() {
      final second = (before: insight.at!, move: insight.move!);
      return 'сначала ${play(insight.first!)}, потом ${play(second)}. '
          '${idea(insight.idea!, mine: kind == InsightKind.laterHit ? !mine : mine)}';
    }

    final ofKing = mine ? 'вашего короля' : 'короля соперника';
    final ofOther = mine ? 'короля соперника' : 'вашего короля';
    return switch (kind) {
      InsightKind.threatIgnored =>
        '${mine ? 'Угроза соперника была и раньше, но вы её не остановили.' : 'Ваша угроза была и раньше, но соперник её не остановил.'} '
            '${moveWithIdea(insight, byMe: !mine)}${_loose(insight)}',
      InsightKind.allowedHit =>
        'Теперь у ${mine ? 'соперника' : 'вас'} есть сильный ответ. '
            '${moveWithIdea(insight, byMe: !mine)}${_loose(insight)}',
      InsightKind.pinnedHit =>
        '«${suggestMove(insight.at!, insight.move!)}» нападает на '
            '${_ownedObject(piece!, mine: mine)} на ${square!.name}. Эта '
            'фигура связана: если она уйдёт, откроется '
            '${_name(insight.behind!)} за ней.',
      InsightKind.missedIdea =>
        '${mine ? 'Был ход сильнее.' : 'У соперника был ход сильнее.'} '
            '${moveWithIdea(insight, byMe: mine)}',
      InsightKind.laterHit =>
        'Теперь ${mine ? 'соперник может' : 'вы можете'} сыграть так: '
            '${later()}',
      InsightKind.laterChance =>
        '${mine ? 'Был план' : 'У соперника был план'} сильнее: ${later()}',
      InsightKind.wrongRecapture =>
        'На ${square!.name} лучше было взять ${_with(piece!)}.'
            '${insight.first == null ? '' : ' Теперь ${_name(insight.behind!)} там уходит в размен: «${suggestMove(insight.first!.before, insight.first!.move)}».'}',
      InsightKind.doubledPawns when piece != null =>
        'Надо было взять ${_with(piece)}. Теперь две пешки стоят на одной '
            'вертикали и не могут защитить друг друга.',
      InsightKind.doubledPawns =>
        'После ближайшего размена две ${mine ? 'ваши пешки' : 'пешки соперника'} '
            'встанут на одну вертикаль и не смогут защитить друг друга.',
      InsightKind.shelterBroken =>
        'При ближайшем размене пешки перед ${mine ? 'вашим королём' : 'королём соперника'} '
            'разрушаются: атаковать его станет легче.',
      InsightKind.missedShelter =>
        'После «${suggestMove(insight.at!, insight.move!)}» пешки возле '
            '$ofOther были бы разрушены, и атаковать его стало бы легче.',
      InsightKind.kingDragged =>
        'При ближайшем размене ${mine ? 'вашему королю' : 'королю соперника'} '
            'придётся брать самому, и рокировка станет невозможной.',
      InsightKind.kingDriven =>
        '«${suggestMove(insight.at!, insight.move!)}» сгоняет короля с места, и '
            '${mine ? 'вы больше не можете' : 'соперник больше не может'} '
            'рокироваться.',
      InsightKind.castleFirst =>
        'Сначала нужна была рокировка: положение $ofKing ещё небезопасно.',
      InsightKind.squareGivenUp =>
        'Пешка больше не защищает ${square!.name}, и туда приходит '
            '${_ownedName(piece!, mine: !mine)}.',
      InsightKind.blocksPawn =>
        '${_capitalize(_name(piece!))} закрывает дорогу своей пешке на '
            '${square!.name}: фигурам за ней труднее выйти.',
      InsightKind.helpsRecapture =>
        'Этот размен помогает ${mine ? 'сопернику' : 'вам'}: '
            '${_ownedName(piece!, mine: !mine)} берёт на ${square!.name} и '
            'получает активное место.',
      InsightKind.tradesWhenBehind =>
        'У ${mine ? 'соперника' : 'вас'} больше фигур или пешек, поэтому '
            '${mine ? 'вам' : 'сопернику'} невыгодно менять '
            '${_object(piece!)}: чем меньше фигур, тем заметнее разница.',
      InsightKind.movedAgain =>
        '${_capitalize(_name(piece!))} уже в игре. Полезнее было вывести '
            'коней и слонов, которые ещё стоят на месте.',
      InsightKind.passerRuns =>
        '${_capitalize(_nameAt(Role.pawn, square!, mine: !mine))} теперь '
            'приближается к превращению в ферзя: её надо было остановить.',
      InsightKind.passerClose =>
        '${_capitalize(_nameAt(Role.pawn, square!, mine: !mine))} в одном '
            'шаге от превращения в ферзя. '
            '«${suggestMove(insight.at!, insight.move!)}» помогает её '
            'остановить.',
      InsightKind.leftToTrade =>
        '${_capitalize(_nameAt(piece!, square!, mine: mine))} под ударом, '
            'лучше было увести эту фигуру. Теперь '
            '${mine ? 'соперник берёт её' : 'вы берёте её'} '
            '${_with(insight.behind!)}, и она уходит в размен.',
      InsightKind.givenBishop =>
        '${mine ? 'Вы без нужды отдаёте' : 'Соперник без нужды отдаёт'} слона '
            'за коня. У ${mine ? 'соперника' : 'вас'} остаются оба слона, '
            'вместе они держат много полей.',
      InsightKind.centreGiven =>
        'Теперь ${mine ? 'пешка соперника' : 'ваша пешка'} может пойти на '
            '${square!.name} и занять центр. '
            '«${suggestMove(insight.at!, insight.move!)}» борется за это поле.',
      InsightKind.missedCentre =>
        '«${suggestMove(insight.at!, insight.move!)}» захватывает больше места '
            'в центре, там фигурам свободнее.',
      InsightKind.guardLeft =>
        '${_capitalize(_name(piece!))} больше не охраняет ${square!.name}, и '
            '${mine ? 'соперник может' : 'вы можете'} пойти туда: '
            '«${suggestMove(insight.at!, insight.move!)}».',
      InsightKind.lineOpened =>
        '${_capitalize(_name(piece!))} больше не закрывает линию: после ухода '
            'с ${square!.name} открыт путь для '
            '«${suggestMove(insight.at!, insight.move!)}».',
      InsightKind.defenceBlocked =>
        '${mine ? 'Ваша собственная фигура' : 'Собственная фигура соперника'} на '
            '${insight.squares.first.name} закрывает линию: '
            '${_name(piece!)} больше не защищает '
            '${_object(insight.behind!)} на ${square!.name}. Теперь возможно '
            '«${suggestMove(insight.at!, insight.move!)}».',
      InsightKind.kingHunted =>
        'Теперь ${mine ? 'соперник гонит' : 'вы гоните'} '
            '${_ownedObject(Role.king, mine: mine)} шахами один за другим. '
            'Первый из них: «${suggestMove(insight.at!, insight.move!)}».',
      InsightKind.queensOff =>
        'После этого хода ферзи размениваются. '
            '${mine ? 'Вам' : 'Сопернику'} выгоднее было оставить ферзей на '
            'доске.',
      InsightKind.missedQueenTrade =>
        '«${suggestMove(insight.at!, insight.move!)}» ведёт к размену ферзей'
            '${insight.loose ? ': когда сил больше, размен полезен' : ', и это ${mine ? 'вам' : 'сопернику'} выгоднее'}.',
      InsightKind.missedRookTrade =>
        '«${suggestMove(insight.at!, insight.move!)}» ведёт к размену '
            'ладей. Когда сил больше, с каждым разменом выиграть легче.',
      InsightKind.perpetual =>
        'Теперь ${mine ? 'соперник может' : 'вы можете'} давать шах за шахом, '
            'и королю не спрятаться. Выигрыш превращается в ничью.',
      InsightKind.emptyCheck =>
        'Шах ничего не даёт: король просто уходит на ${square!.name}. Шах '
            'полезен, только когда он что-то выигрывает.',
      InsightKind.pawnGrab =>
        'Пешка на ${square!.name} не стоит потерянного времени. '
            '${mine ? 'Соперник использует' : 'Вы можете использовать'} его '
            'так: «${suggestMove(insight.at!, insight.move!)}».',
      InsightKind.bringOut =>
        '${_capitalize(_name(piece!))} на ${square!.name} ещё стоит на месте. '
            'Пора было ввести эту фигуру в игру: '
            '«${suggestMove(insight.at!, insight.move!)}».',
      InsightKind.kingForward =>
        'Когда фигур мало, король становится сильной фигурой. Пора было вести '
            'его вперёд: «${suggestMove(insight.at!, insight.move!)}».',
      InsightKind.pinnedGuard =>
        'На «${suggestMove(insight.at!, insight.move!)}» трудно ответить '
            'взятием: ${_nameAt(piece!, square!, mine: mine)} под связкой, '
            'после хода этой фигурой откроется ${_name(insight.behind!)} за '
            'ней.',
      InsightKind.chased =>
        '${_capitalize(_name(piece!))} на ${square!.name} стоит неудачно: '
            '«${suggestMove(insight.at!, insight.move!)}»» прогоняет эту фигуру. '
            'На новый ход ею уходит время.',
      InsightKind.pressure =>
        '«${suggestMove(insight.at!, insight.move!)}» берёт под прицел '
            '${_ownedObject(piece!, mine: !mine)} на ${square!.name}'
            '${insight.behind == null ? '' : ' вместе с ${_with(insight.behind!)}'}.',
      InsightKind.pressured =>
        'Теперь ${mine ? 'соперник может' : 'вы можете'} сыграть '
            '«${suggestMove(insight.at!, insight.move!)}» и взять под прицел '
            '${_ownedObject(piece!, mine: mine)} на ${square!.name}'
            '${insight.behind == null ? '' : ' вместе с ${_with(insight.behind!)}'}.',
      InsightKind.preparesCentre =>
        'Лучше было сначала «${suggestMove(insight.first!.before, insight.first!.move)}», '
            'а потом «${suggestMove(insight.at!, insight.move!)}»: так '
            'получается сильный центр.',
      InsightKind.protects =>
        '«${suggestMove(insight.at!, insight.move!)}» защищает '
            '${_object(piece!)} на ${square!.name}: туда '
            '${_feminine(insight.behind!) ? 'нацелена' : 'нацелен'} '
            '${_ownedName(insight.behind!, mine: !mine)}.',
      InsightKind.tempoCheck =>
        'Теперь у ${mine ? 'соперника' : 'вас'} есть шах '
            '«${suggestMove(insight.at!, insight.move!)}», и король должен на '
            'него отвечать. После '
            '«${suggestMove(insight.first!.before, insight.first!.move)}» '
            'этот шах не работает.',
      InsightKind.bishopShut =>
        '«${suggestMove(insight.at!, insight.move!)}» закрывает линию '
            '${_ownedObject(Role.bishop, mine: mine)} на ${square!.name}: он '
            'держит гораздо меньше полей.',
      InsightKind.bishopTaken =>
        'Теперь ${mine ? 'соперник может' : 'вы можете'} отдать коня за '
            '${_ownedObject(Role.bishop, mine: mine)} на ${square!.name} и '
            'сохранить обоих слонов. Вместе два слона держат много полей.',
      InsightKind.betterPlan =>
        '${mine ? 'Был ход полезнее.' : 'У соперника был ход полезнее.'} '
            '${moveWithIdea(insight, byMe: mine)}',
      InsightKind.lostPawnEnding =>
        'После ближайшего размена остаются только короли и пешки, и такое '
            'окончание выигрывает ${mine ? 'соперник' : 'ваша сторона'}. '
            'Лучше было не менять фигуры.',
      InsightKind.mateWasNear =>
        'Угроза мата была и до этого хода: она начинается с '
            '«${suggestMove(insight.at!, insight.move!)}». '
            '${mine ? 'Вы её не остановили' : 'Соперник её не остановил'}.',
    };
  }

  static String _loose(Insight insight) => insight.trapped
      ? ' Безопасного поля для отхода нет.'
      : insight.loose
      ? ' Защиты там нет.'
      : '';

  static String _pieceLost(
    MoveReason reason,
    GameStep step,
    String material,
    MoveCause? cause,
  ) {
    final piece = reason.pieces.first;
    if (cause != null) {
      return 'Теперь соперник может взять ${_ownedObject(piece, mine: true)}. '
          'Вы теряете примерно $material.';
    }
    final moved = reason.square == step.move!.to;
    return moved
        ? 'Вы пошли под удар: соперник может взять '
              '${_ownedObject(piece, mine: true)}. Вы теряете примерно '
              '$material.'
        : reason.isDefended
        ? 'Вы оставили под ударом ${_selfObject(piece)}: защиты не хватает, и '
              'соперник может взять. Вы теряете примерно $material.'
        : 'Вы оставили без защиты ${_selfObject(piece)}, и соперник может '
              'этим воспользоваться. Вы теряете примерно $material.';
  }

  /// `ваш конь` yoki `конь соперника`.
  static String _ownedName(Role role, {required bool mine}) =>
      mine ? _yourPiece(role) : '${_name(role)} соперника';

  @override
  String cause(MoveCause cause, {required bool mine}) {
    final at = 'на ${cause.square?.name}';
    final attacker = cause.attacker == null
        ? ''
        : _ownedName(cause.attacker!, mine: !mine);
    String victim() => '${_ownedObject(cause.victim!, mine: mine)} $at';
    return switch (cause.kind) {
      CauseKind.ignoredAttack =>
        mine
            ? 'Последним ходом соперник напал на ${victim()}, а вы на это не '
                  'ответили.'
            : 'Последним ходом вы напали на ${victim()}, а он на это не '
                  'ответил.',
      CauseKind.oldAttack =>
        'Угроза была и до этого хода: $attacker уже '
            '${_feminine(cause.attacker!) ? 'нацелена' : 'нацелен'} на '
            '${victim()}.',
      CauseKind.ignoredMate =>
        '${_capitalize(attacker)} ещё до этого хода '
            '${_feminine(cause.attacker!) ? 'угрожала' : 'угрожал'} матом в '
            'один ход. ${mine ? 'Вы этого не заметили.' : 'Соперник этого не заметил.'}',
      CauseKind.ignoredFork =>
        'Угроза была и до этого хода: $attacker уже '
            '${_feminine(cause.attacker!) ? 'готова' : 'готов'} пойти $at.',
      CauseKind.leftDefence =>
        'Фигура, которая сделала ход, защищала ${victim()}. Она ушла, и '
            'защиты стало не хватать.',
      CauseKind.openedLine =>
        'Фигура, которая сделала ход, закрывала линию. Она ушла, и теперь '
            '$attacker нападает на ${victim()}.',
      CauseKind.steppedIntoAttack =>
        '${_capitalize(attacker)} бьёт поле ${cause.square!.name}. '
            '${cause.defended ? 'Защита есть, но её мало: размен всё равно выгоден ${mine ? 'сопернику' : 'вам'}.' : '${_capitalize(_ownedObject(cause.victim!, mine: mine))} там ничто не защищает.'}',
    };
  }

  static String _squares(num count) =>
      ruCount(count.round(), 'поле', 'поля', 'полей');

  @override
  String gainedFactor(FactorGap gap, {required bool mine}) {
    final FactorGap(:now, :other) = gap;
    final control = mine ? 'вы контролируете' : 'соперник контролирует';
    return switch (gap.factor) {
      Factor.center =>
        'Укрепляет центр: теперь $control $now из четырёх центральных полей '
            '(было $other).',
      Factor.kingDanger =>
        '${mine ? 'Ваш король' : 'Король соперника'} теперь в большей '
            'безопасности: полей под ударом рядом с ним было $other, стало '
            '$now.',
      Factor.activity =>
        '${mine ? 'Ваши фигуры' : 'Фигуры соперника'} стали свободнее: им '
            'доступно ${_squares(now)} (было $other).',
      _ =>
        'Занимает больше пространства: теперь $control ${_squares(now)} (было '
            '$other).',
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
        '${mine ? 'соперник ставил бы' : 'вы ставили бы'} ${_mateIn(moves)}',
      null =>
        'результат был бы хуже примерно на '
            '${_materialText(alternative.material)}',
    };
    return 'При другом ходе, например «${suggestion(other)}», $result.';
  }

  static String _myPiece(Role role) =>
      '${_feminine(role) ? 'моя' : 'мой'} ${_name(role)}';
  static String _yourPiece(Role role) =>
      '${_feminine(role) ? 'ваша' : 'ваш'} ${_name(role)}';
  static String _yours(Role role) => _ownedObject(role, mine: true);

  /// Kimga aylanadi: `ферзём`.
  static String _become(Role role) => switch (role) {
    Role.knight => 'конём',
    Role.bishop => 'слоном',
    Role.rook => 'ладьёй',
    _ => 'ферзём',
  };

  /// `мой конь пойдёт на f7`.
  static String _iPlay(MoveFacts facts) {
    final MoveFacts(:piece, :to, :captured, :promotion) = facts;
    if (facts.castlesShort != null) return 'я сделаю рокировку';
    if (piece == null || to == null) return 'я сыграю ${facts.san}';
    return [
      _myPiece(piece),
      captured == null
          ? 'пойдёт на ${to.name}'
          : 'возьмёт ${_yours(captured)} на ${to.name}',
      if (promotion != null) 'и станет ${_become(promotion)}',
      if (facts.isCheck && !facts.isCheckmate) 'с шахом',
    ].join(' ');
  }

  /// `обе ваши ладьи`, nishonlar bir xil bo'lsa.
  static String? _both(List<Role> targets) =>
      targets.length != 2 || targets.first != targets.last
      ? null
      : switch (targets.first) {
          Role.pawn => 'обе ваши пешки',
          Role.knight => 'обоих ваших коней',
          Role.bishop => 'обоих ваших слонов',
          Role.rook => 'обе ваши ладьи',
          _ => null,
        };

  /// Shu yurish nima beradi: `я нападу сразу на вашего короля и вашу ладью`.
  static String? _then(MoveIdea idea) {
    final MoveIdea(:targets, :piece) = idea;
    return switch (idea.kind) {
      IdeaKind.fork =>
        'я нападу сразу на ${_both(targets) ?? distinctTargets(targets).map(_yours).join(' и ')}',
      IdeaKind.discovered =>
        'за этим ходом откроется ${_myPiece(piece!)} и нападёт на '
            '${_yours(targets.first)}',
      IdeaKind.mateThreat => 'следующим ходом я буду грозить матом',
      IdeaKind.threat => 'потом я с шахом выиграю ${_yours(targets.first)}',
      IdeaKind.pin =>
        '${_yourPiece(targets.first)} окажется в связке: за '
            '${_feminine(targets.first) ? 'ней' : 'ним'} стоит '
            '${_yourPiece(targets.last)}',
      IdeaKind.attack => 'я нападу на ${_yours(targets.first)}',
      _ => null,
    };
  }

  @override
  String myIdea(MoveIdea idea) => switch (idea) {
    MoveIdea(kind: IdeaKind.trade, material: != 0) =>
      'Я впереди, поэтому равный размен мне выгоден.',
    MoveIdea(kind: IdeaKind.seventhRank) =>
      'Моя ладья врывается в ваш лагерь и давит на ваши пешки.',
    MoveIdea(kind: IdeaKind.passedPawn) =>
      'Продвигаю проходную пешку: на её пути нет ваших пешек, и ферзь всё '
          'ближе.',
    _ => super.myIdea(idea),
  };

  @override
  String warning(CoachVerdict verdict) {
    switch (verdict.end) {
      case CoachEnd.stalemate:
        return 'После этого хода мне некуда ходить: это пат, то есть ничья. А '
            'вы ведь выигрываете.';
      case CoachEnd.repetition:
        return 'Позиция повторится в третий раз, и будет ничья. А вы ведь '
            'выигрываете, поищите другой путь.';
      case CoachEnd():
        return 'После этого хода будет ничья. А вы ведь выигрываете.';
      case null:
    }
    final reason = verdict.review.reason;
    final reply = verdict.review.replyMove;
    final material = _materialText(reason?.material ?? 0);
    if (reason?.kind == ReasonKind.mateMissed) {
      return 'Сейчас вы можете поставить ${_mateIn(reason!.mateIn!)}. '
          'Посмотрите внимательно на моего короля.';
    }
    if (verdict.isChance) {
      return 'Сейчас вы можете выиграть примерно $material. Посмотрите '
          'внимательно на мои фигуры.';
    }
    if (reason == null || reply == null) {
      return 'После этого хода ваше положение станет заметно хуже.';
    }
    final facts = MoveFacts.of(verdict.current.position, reply);
    final play = _iPlay(facts);
    if (reason.kind == ReasonKind.mateAllowed) {
      return facts.isCheckmate
          ? 'Сейчас $play, и вам мат.'
          : 'Теперь у меня ${_mateIn(reason.mateIn!)}. Сейчас $play, и '
                'спастись будет трудно.';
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
      if (reason.kind == ReasonKind.castlingLost)
        'Вы больше не сможете сделать рокировку.',
      if (then != null) ...[
        'Если $play, $then.',
        loses
            ? 'Вы потеряете примерно $material.'
            : 'Ваше положение станет заметно хуже.',
      ] else if (reason.kind == ReasonKind.pieceLost)
        'Сейчас $play, и вы потеряете примерно $material.'
      else if (loses)
        'Сейчас $play, и через несколько ходов вы потеряете примерно '
            '$material.'
      else
        'Сейчас $play, и ваше положение станет заметно хуже.',
    ].join(' ');
  }

  @override
  String lineResult(
    Punishment line, {
    required bool mine,
    required bool isBetter,
  }) {
    if (line.isMate) return "Итог: мат, партия на этом закончена.";
    final material = _materialText(line.materialLost);
    return line.materialLost > 0
        ? "Итог: ${mine ? 'вы теряете' : 'вы выигрываете'} примерно $material."
        : !isBetter
        ? "Итог: материал никто не выиграл, положение удержано."
        : "Итог: материал никто не выиграл, но ${mine ? 'у соперника' : 'у вас'} положение лучше.";
  }

  @override
  String punishmentResult(Punishment punishment, Factor? loss) {
    if (punishment.isMate) return 'Итог: мат, партия на этом закончена.';
    if (punishment.materialLost > 0) {
      return 'Итог: вы потеряли примерно '
          '${_materialText(punishment.materialLost)}. Такова цена ошибки.';
    }
    return switch (loss) {
      Factor.territory =>
        'По фигурам вы не проиграли, но территория перешла ко мне: вашим фигурам теснее, а '
            'моим просторнее.',
      Factor.center =>
        'По фигурам вы не проиграли, но центр перешёл ко мне: теперь мои фигуры быстро '
            'попадают в любую часть доски.',
      Factor.activity =>
        'По фигурам вы не проиграли, но они стали пассивнее: безопасных полей для них теперь '
            'меньше.',
      Factor.kingDanger =>
        'По фигурам вы не проиграли, но поля вокруг вашего короля ослабли: мне стало легче '
            'атаковать.',
      _ =>
        'По фигурам вы пока не проиграли, но инициатива перешла ко мне. Вред станет заметен '
            'позже.',
    };
  }

  @override
  String mistakeKind(ReasonKind kind) => switch (kind) {
    ReasonKind.mateAllowed => 'Не замечен мат соперника',
    ReasonKind.mateMissed => 'Не замечен свой мат',
    ReasonKind.pieceLost => 'Фигура без защиты',
    ReasonKind.fork => 'Попадание под вилку',
    ReasonKind.materialLost => 'Потеря фигуры за несколько ходов',
    ReasonKind.materialMissed => 'Не замечен выигрывающий ход',
    ReasonKind.slowDevelopment => 'Поздний вывод фигур',
    ReasonKind.castlingLost => 'Потеря рокировки',
    ReasonKind.badTrade => 'Невыгодный размен',
    ReasonKind.positional => 'Ухудшение положения',
  };

  @override
  String mistakeAdvice(ReasonKind kind) => switch (kind) {
    ReasonKind.mateAllowed =>
      'Перед ходом проверьте, какие шахи есть у соперника: сможет ли ваш '
          'король уйти?',
    ReasonKind.mateMissed =>
      'Если король соперника открыт, сначала просмотрите все ходы с шахом.',
    ReasonKind.pieceLost =>
      'Перед ходом спросите себя: сможет ли соперник после этого взять '
          'что-нибудь даром?',
    ReasonKind.fork =>
      'Следите за прыжками коня соперника: есть ли поле, с которого он '
          'нападёт сразу на две ваши фигуры?',
    ReasonKind.materialLost =>
      'Подумайте о сильнейшем ответе соперника, потом о своём: смотрите хотя '
          'бы на два хода вперёд.',
    ReasonKind.materialMissed =>
      'На каждом ходу сначала ищите незащищённые фигуры соперника: можно ли '
          'их взять или напасть на них?',
    ReasonKind.slowDevelopment =>
      'За первые 10 ходов выведите коней и слонов и сделайте рокировку. Не '
          'ходите одной фигурой дважды без причины.',
    ReasonKind.castlingLost =>
      'В начале партии не трогайте короля и не откладывайте рокировку.',
    ReasonKind.badTrade =>
      'Перед разменом спросите себя: не встанет ли фигура соперника, которой '
          'он возьмёт в ответ, на лучшее место?',
    ReasonKind.positional =>
      'Если нет ясного плана, переведите свою худшую фигуру на лучшее место и '
          'проверьте, в безопасности ли король.',
  };

  @override
  String idea(MoveIdea idea, {required bool? mine}) {
    // Nishon raqib tomonniki, himoyalanadigan dona esa yurgan tomonniki.
    final byMe = mine ?? true;
    String target(Role role) => _ownedObject(role, mine: !byMe);
    String own(Role role) =>
        mine == true ? _ownedObject(role, mine: true) : _selfObject(role);

    String move() => '${_name(idea.piece!)} ${idea.threat!.to.name}';
    final targets = idea.targets;
    return switch (idea.kind) {
      IdeaKind.fork => () {
        // "короля и ладью соперника": egasi bir marta aytiladi.
        final names = byMe
            ? '${targets.map(_object).join(' и ')} соперника'
            : targets.map(target).join(' и ');
        return 'Вилка: нападает сразу на $names.'
            '${idea.escapable ? '' : _hardToSave}';
      }(),
      IdeaKind.promotion => 'Пешка превращается в ${_object(idea.piece!)}.',
      IdeaKind.winsPiece => 'Берёт даром ${target(targets.first)}.',
      IdeaKind.goodTrade =>
        'Выгодный размен: берёт ${target(targets.first)} и выигрывает примерно '
            '${_materialText(idea.material)}.',
      IdeaKind.removeAttacker =>
        'Устраняет нападающего: берёт ${target(targets.first)} и спасает '
            '${targets.skip(1).map(own).join(' и ')}.',
      IdeaKind.discovered =>
        'Линия открылась: теперь ${_name(idea.piece!)} сзади нападает на '
            '${target(targets.first)}.',
      IdeaKind.mateThreat => 'Угроза: мат следующим ходом (${move()}).',
      IdeaKind.threat =>
        'Угроза: следующим ходом ${_name(idea.piece!)} идёт на '
            '${idea.threat!.to.name} с шахом и выигрывает '
            '${target(targets.first)}.',
      // Bir xil donalar ikkita bo'lsa, qaysi biri ekani katagidan bilinadi.
      IdeaKind.attack when idea.arrows.length > 1 =>
        'Нападает сразу на ${target(targets.first)} на '
            '${idea.arrows.first.$2.name} и на ${_object(targets[1])} на '
            '${idea.arrows[1].$2.name}.',
      IdeaKind.attack =>
        'Нападает на ${target(targets.first)}'
            '${idea.arrows.isEmpty ? '' : ' на ${idea.arrows.first.$2.name}'}.',
      IdeaKind.pin =>
        'Связывает ${target(targets.first)}: если эта фигура уйдёт, за ней '
            'откроется ${_name(targets.last)}.',
      IdeaKind.recapture => 'Берёт в ответ ${target(targets.first)}.',
      IdeaKind.escape => 'Уводит из-под удара ${own(targets.first)}.',
      IdeaKind.defend => 'Защищает ${own(targets.first)}.',
      IdeaKind.castle =>
        'Прячет короля в безопасное место и вводит в игру ладью.',
      IdeaKind.evadeCheck => 'Защищается от шаха.',
      IdeaKind.preventsMate =>
        byMe
            ? 'Отражает угрозу мата: иначе соперник поставил бы мат следующим '
                  'ходом (${move()}).'
            : 'Отражает вашу угрозу мата (${move()}).',
      IdeaKind.onlyMove => 'Других ходов здесь не было.',
      IdeaKind.trade => switch ((mine, idea.material)) {
        (_, 0) =>
          'Равный размен: ${_name(idea.piece!)} на ${_object(targets.first)}.',
        (true, _) =>
          'Вы впереди, поэтому равный размен выгоден: чем меньше фигур, тем '
              'легче выиграть.',
        (null, _) =>
          'Равный размен выгоден тому, кто впереди: чем меньше фигур, тем '
              'легче выиграть.',
        (false, _) => 'Соперник впереди, поэтому идёт на равный размен.',
      },
      IdeaKind.passedPawn =>
        'Продвигает проходную пешку: на её пути нет пешек соперника, и ферзь '
            'всё ближе.',
      IdeaKind.blockade =>
        byMe
            ? 'Преграждает путь пешке соперника, которая стремится в ферзи.'
            : 'Преграждает путь вашей пешке, которая стремится в ферзи.',
      IdeaKind.openFile =>
        'Ставит ладью на открытую линию: пешек на ней нет, и ладья бьёт '
            'далеко.',
      IdeaKind.seventhRank =>
        byMe
            ? 'Ладья врывается в лагерь соперника и давит там на пешки и '
                  'короля.'
            : 'Ладья соперника врывается в ваш лагерь и давит на ваши пешки.',
      IdeaKind.outpost =>
        'Ставит ${_object(idea.piece!)} на прочное поле: его защищает пешка, '
            'а ${byMe ? 'пешки соперника' : 'ваши пешки'} туда не достают.',
      IdeaKind.luft =>
        'Открывает королю путь к отступлению: меньше опасность мата на '
            'последней горизонтали.',
      IdeaKind.supportCenter => 'Поддерживает ${own(Role.pawn)} в центре.',
      IdeaKind.challengeCenter => 'Давит на ${target(Role.pawn)} в центре.',
      IdeaKind.opensBishop => 'Открывает дорогу слону.',
      IdeaKind.kingActive =>
        'Ведёт короля к центру: когда фигур мало, король тоже сильная фигура.',
      IdeaKind.activity => () {
        final (was, now) = idea.squares!;
        return 'Делает ${_object(idea.piece!)} активнее: теперь под контролем '
            '${ruCount(now, 'поле', 'поля', 'полей')} вместо $was.';
      }(),
      IdeaKind.develop => 'Вводит в игру ${_object(idea.piece!)}.',
      IdeaKind.center => 'Занимает центр и открывает дорогу фигурам.',
    };
  }
}
