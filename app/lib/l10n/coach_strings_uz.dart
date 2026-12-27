import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';

import 'coach_strings.dart';

class UzCoachStrings extends CoachStrings {
  const UzCoachStrings();

  static String _pieceName(Role role) => switch (role) {
    Role.pawn => 'piyoda',
    Role.knight => 'ot',
    Role.bishop => 'fil',
    Role.rook => 'rux',
    Role.queen => 'farzin',
    Role.king => 'shoh',
  };

  static String _capitalize(String text) =>
      text[0].toUpperCase() + text.substring(1);

  /// `otingizni` yoki `raqibning otini`.
  static String _pieceObject(Role role, {required bool mine}) {
    final own = switch (role) {
      Role.pawn => 'piyodangizni',
      Role.knight => 'otingizni',
      Role.bishop => 'filingizni',
      Role.rook => 'ruxingizni',
      Role.queen => 'farziningizni',
      Role.king => 'shohingizni',
    };
    final opponent = switch (role) {
      Role.pawn => 'piyodasini',
      Role.knight => 'otini',
      Role.bishop => 'filini',
      Role.rook => 'ruxini',
      Role.queen => 'farzinini',
      Role.king => 'shohini',
    };
    return mine ? own : 'raqibning $opponent';
  }

  /// Material miqdorini tanish dona bilan tushuntiradi.
  static String _materialText(int value) => switch (value) {
    <= 1 => 'bir piyoda',
    2 => 'ikki piyoda',
    <= 4 => 'bitta ot yoki fil',
    <= 7 => 'bitta rux',
    _ => 'bitta farzin',
  };

  @override
  String glyphTitle(MoveGlyph glyph) => switch (glyph) {
    MoveGlyph.brilliant => 'Ajoyib yurish',
    MoveGlyph.great => 'Kuchli yurish',
    MoveGlyph.best => 'Eng yaxshi yurish',
    MoveGlyph.excellent => "A'lo yurish",
    MoveGlyph.good => 'Yaxshi yurish',
    MoveGlyph.interesting => 'Qiziqarli yurish',
    MoveGlyph.book => 'Kitobiy yurish',
    MoveGlyph.inaccuracy => 'Noaniqlik',
    MoveGlyph.miss => 'Boy berilgan imkoniyat',
    MoveGlyph.mistake => 'Xato',
    MoveGlyph.blunder => "Qo'pol xato",
  };

  @override
  String glyphMeaning(MoveGlyph glyph) => switch (glyph) {
    MoveGlyph.brilliant => 'Dona qurbon qilib topilgan eng kuchli yurish',
    MoveGlyph.great => 'Pozitsiyadagi yagona yaxshi yurish',
    MoveGlyph.best => 'Kompyuter ham shunday yurardi',
    MoveGlyph.excellent => 'Eng yaxshisidan deyarli qolishmaydi',
    MoveGlyph.good => 'Yaxshi, lekin kuchliroq yurish bor edi',
    MoveGlyph.interesting => 'Dona evaziga tavakkal, lekin xato emas',
    MoveGlyph.book => "Ko'pchilik biladigan debyut yurishi",
    MoveGlyph.inaccuracy => 'Kichik xato, ahvol biroz yomonlashdi',
    MoveGlyph.miss => 'Raqib xatosidan yoki matdan foydalanilmadi',
    MoveGlyph.mistake => 'Ahvolni sezilarli yomonlashtirgan yurish',
    MoveGlyph.blunder => "O'yin natijasini o'zgartirishi mumkin bo'lgan xato",
  };

  @override
  String advantage(Advantage advantage) => switch (advantage) {
    Advantage.winning => 'Siz yutyapsiz',
    Advantage.better => 'Ustunlik sizda',
    Advantage.equal => 'Kuchlar teng',
    Advantage.worse => 'Ustunlik raqibda',
    Advantage.losing => 'Raqib yutyapti',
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
      Advantage.winning => 'Siz yutayotgan edingiz',
      Advantage.better => 'Ustunlik sizda edi',
      Advantage.equal => 'Kuchlar teng edi',
      Advantage.worse => 'Ustunlik raqibda edi',
      Advantage.losing => 'Raqib yutayotgan edi',
    };
    final now = switch (after) {
      Advantage.winning => 'siz yutyapsiz',
      Advantage.better => 'ustunlik sizda',
      Advantage.equal => 'kuchlar teng',
      Advantage.worse => 'ustunlik raqibda',
      Advantage.losing => 'raqib yutyapti',
    };
    return '$was, endi $now.';
  }

  /// Bundan kichik farqda ahvol o'zgardi deyish oshirib aytish bo'ladi.
  static const _clearLoss = 10.0;

  /// Bir xil gap ketma-ket takrorlanmaydi, lekin shu yurishga qaytilganda
  /// o'zgarmaydi.
  static String _pick(GameStep step, List<String> texts) =>
      texts[step.position.fullmoves % texts.length];

  @override
  String pieceHint(Role role) =>
      'Belgilangan donani yuring: ${_pieceName(role)}.';

  @override
  String move(MoveFacts facts) {
    final text = switch (facts) {
      MoveFacts(castlesShort: final short?) =>
        short ? 'Qisqa rokirovka' : 'Uzun rokirovka',
      MoveFacts(:final piece?, :final to?) => [
        switch (facts.captured) {
          null => '${_capitalize(_pieceName(piece))} ${to.name} ga yurdi',
          final captured =>
            '${_capitalize(_pieceName(piece))} ${to.name} da '
                '${_pieceName(captured)}ni oldi',
        },
        if (facts.promotion case final promotion?)
          '${_pieceName(promotion)}ga aylandi',
      ].join(' va '),
      _ => facts.san,
    };
    if (facts.isCheckmate) return '$text, mat!';
    return facts.isCheck ? '$text, kisht' : text;
  }

  @override
  String suggestion(MoveFacts facts) {
    final promotion = switch (facts.promotion) {
      final role? => '${_pieceName(role)}ga aylanadi',
      null => null,
    };
    final text = switch (facts) {
      MoveFacts(castlesShort: final short?) =>
        short ? 'Qisqa rokirovka' : 'Uzun rokirovka',
      MoveFacts(:final piece?, :final to?, :final captured?) => [
        '${_capitalize(_pieceName(piece))} ${to.name} dagi '
            '${_pieceName(captured)}ni oladi',
        ?promotion,
      ].join(' va '),
      MoveFacts(:final piece?, :final to?) =>
        promotion == null
            ? '${_capitalize(_pieceName(piece))} ${to.name} ga'
            : '${_capitalize(_pieceName(piece))} ${to.name} ga yurib, '
                  '$promotion',
      _ => facts.san,
    };
    if (facts.isCheckmate) return '$text, mat!';
    return facts.isCheck ? '$text, kisht' : text;
  }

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
      return mine ? "Mat! Siz o'yinni yutdingiz." : "Mat. Raqib o'yinni yutdi.";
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
          ? '${mine ? 'Raqib xato qilgan edi, lekin siz bundan foydalanmadingiz.' : 'Siz xato qilgan edingiz, lekin raqib bundan foydalanmadi.'} $text'
          : text;
    }
    return switch (review.glyph) {
      MoveGlyph.brilliant =>
        mine
            ? "Ajoyib topilma! Siz dona qurbon qildingiz, lekin evaziga undan "
                  "ko'proq foyda oldingiz."
            : 'Raqib dona qurbon qildi, lekin bu uning eng kuchli yurishi edi.',
      MoveGlyph.great =>
        mine
            ? _pick(step, const [
                "Barakalla! Bu yerda faqat shu yurish yaxshi edi va siz uni "
                    'topdingiz.',
                "Kuchli! Boshqa har qanday yurish ancha yomonroq bo'lardi.",
                "Aniq topdingiz: ahvolni faqat shu yurish ushlab turardi.",
              ])
            : 'Raqib yagona yaxshi yurishni topdi.',
      MoveGlyph.best =>
        mine
            ? _pick(step, const [
                "Zo'r! Kompyuter ham aynan shunday yurardi.",
                'Eng kuchli yurishni topdingiz.',
                "Aniq o'yin: bundan yaxshisi yo'q edi.",
                'Barakalla, bu yerdagi eng yaxshi yurish shu.',
              ])
            : _pick(step, const [
                'Raqib eng yaxshi yurishni topdi.',
                "Raqib aniq o'ynadi: bundan yaxshisi yo'q edi.",
                "Bu raqibning eng kuchli yurishi.",
              ]),
      MoveGlyph.excellent || MoveGlyph.good when review.winPercent < 8 =>
        "Ahvol bu yurishdan oldin ham og'ir edi.",
      MoveGlyph.excellent || MoveGlyph.good when review.winPercent > 92 =>
        "${mine ? 'Siz' : 'Raqib'} baribir yutyap${mine ? 'siz' : 'ti'}: bu yurish yutuqni saqlaydi.",
      MoveGlyph.excellent => _pick(step, const [
        'Juda yaxshi yurish, eng kuchlisidan deyarli qolishmaydi.',
        "Ahvol o'zgarmadi: bu yurish eng kuchlisi bilan deyarli teng.",
        'Ishonchli yurish. Eng kuchlisi bilan farqi juda kichik.',
      ]),
      MoveGlyph.good => _pick(step, const [
        'Ahvol buzilmadi. Biroz kuchliroq yurish ham bor edi.',
        "Yomon emas: ahvol saqlandi, lekin bundan foydaliroq yurish bor edi.",
        "Bo'ladigan yurish. Kuchlirog'i ham topilardi.",
      ]),
      MoveGlyph.interesting =>
        'Dona evaziga hujum. Tavakkal yurish, lekin xato emas.',
      _ => _pick(step, const [
        "Bu ma'lum debyut yurishi: ustalar ham o'yinni shunday boshlaydi.",
        "Debyut nazariyasidagi yurish, ko'p marta sinalgan.",
        "Tanish debyut yurishi. Hozircha hammasi kitobdagidek.",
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
    final text = switch (reason.kind) {
      ReasonKind.mateAllowed
          when reason.mateIn! > _nearMate && review.lostPercent < 3 =>
        '${mine ? 'Raqib' : 'Siz'} allaqachon deyarli yutgan '
            '${mine ? 'edi' : 'edingiz'}: bu yurish matni faqat '
            'yaqinlashtiradi.',
      ReasonKind.mateAllowed =>
        mine
            ? 'Ehtiyot bo\'ling: endi raqib ${reason.mateIn} yurishda mat qila oladi.'
            : 'Raqib xato qildi: endi siz ${reason.mateIn} yurishda mat qila olasiz!',
      ReasonKind.mateMissed
          when reason.mateIn! > _nearMate && review.winPercent > _stillWon =>
        "Bu yerda uzoq, lekin majburiy mat bor edi. Bu yurish ham yutadi, "
            'faqat sekinroq.',
      ReasonKind.mateMissed when reason.mateIn! > _nearMate =>
        '${mine ? "Bu yerda hujumni davom ettirib yutsa bo'lardi" : "Raqib hujumni davom ettirib yuta olardi"}: '
            'uzoq, lekin majburiy mat bor edi.',
      ReasonKind.mateMissed =>
        mine
            ? "Bu yerda ${reason.mateIn} yurishda mat qilishingiz mumkin edi."
            : 'Raqib ${reason.mateIn} yurishda mat qila olardi, lekin ko\'rmadi.',
      ReasonKind.pieceLost when reason.recaptured =>
        mine
            ? 'Raqib ${reason.square!.name} da qaytarib oladi, bu almashuvda '
                  "siz taxminan $material yo'qotasiz."
            : 'Raqib adashdi: siz ${reason.square!.name} da qaytarib olasiz, '
                  'bu almashuvda taxminan $material yutasiz.',
      ReasonKind.pieceLost =>
        mine
            ? _pieceLost(reason, step, material, cause)
            : 'Raqib xato qildi: endi siz '
                  '${_pieceObject(reason.pieces.first, mine: false)} olishingiz '
                  'mumkin. Bu taxminan $material foyda.',
      ReasonKind.fork =>
        mine
            ? 'Endi raqib bitta yurish bilan bir nechta donangizga hujum qiladi: '
                  '${reason.pieces.map(_pieceName).join(' va ')}. Bu "vilka" '
                  'deyiladi, hammasini birdan qutqarib bo\'lmaydi.'
            : 'Raqib xato qildi: endi siz bitta yurish bilan uning bir nechta '
                  'donasiga hujum qila olasiz: '
                  '${reason.pieces.map(_pieceName).join(' va ')}. Bu "vilka" '
                  'deyiladi.',
      // Nima ketishini ko'rsatib bo'lmasa, miqdorini ham aytmaymiz.
      ReasonKind.materialLost
          when fallen.isEmpty && chained.isEmpty && reason.material < 5 =>
        withChange(
          mine
              ? "Zarar darhol ko'rinmaydi, u bir necha yurishdan keyin bilinadi."
              : "Raqib xato qildi, lekin uning foydasi sizga bir necha yurishdan keyin bilinadi.",
        ),
      ReasonKind.materialLost => withChange(
        mine
            ? _pick(step, [
                'Bir necha yurishdan keyin siz taxminan $material '
                    "yo'qotasiz.$fallen",
                "Zarar darhol ko'rinmaydi: bir necha yurishdan keyin taxminan "
                    '$material ketadi.$fallen',
              ])
            : 'Raqib xato qildi: bir necha yurishda taxminan $material '
                  'yutishingiz mumkin.$fallen',
      ),
      ReasonKind.materialMissed => withChange(
        mine
            ? _pick(step, [
                'Bu yerda taxminan $material yutish imkoni bor edi.$how',
                'Imkoniyat o\'tib ketdi: taxminan $material yutsa bo\'lardi.$how',
              ])
            : 'Raqib taxminan $material yuta olardi, lekin ko\'rmadi.$how',
      ),
      ReasonKind.slowDevelopment => withChange(
        mine
            ? _pick(step, const [
                "O'yin boshida avval donalarni chiqarish va shohni rokirovka "
                    'bilan yashirish muhimroq.',
                "Bu yurish shoshilinch emas edi: donalaringiz hali o'yinga "
                    'chiqib ulgurmagan.',
              ])
            : "Raqib donalarini chiqarish o'rniga vaqt yo'qotdi.",
      ),
      ReasonKind.castlingLost => withChange(
        mine
            ? "Endi rokirovka qila olmaysiz: shohingiz markazda, ochiqroq "
                  'joyda qoladi.'
            : 'Raqib endi rokirovka qila olmaydi: uning shohi markazda qoladi.',
      ),
      ReasonKind.badTrade => withChange(
        mine
            ? "Donalar teng almashdi, lekin bu almashuv raqibga foydaliroq "
                  "bo'ldi."
            : "Raqib o'ziga foydasiz almashuv qildi.",
      ),
      ReasonKind.positional =>
        change ??
            (isBig
                ? "${mine ? "Dona yo'qotmadingiz, lekin ahvolingiz" : "Raqib dona yo'qotmadi, lekin ahvoli"} ancha yomonlashdi. Farqi bir necha yurishdan keyin bilinadi."
                : mine
                ? _pick(step, const [
                    "Dona yo'qotmadingiz, lekin ahvolingiz biroz yomonlashdi.",
                    'Kichik noaniqlik: dona ketmadi, lekin kuchliroq yurish '
                        'bor edi.',
                    "Bu yurish raqibga biroz yengillik berdi.",
                  ])
                : _pick(step, const [
                    "Raqib dona yo'qotmadi, lekin ahvoli biroz yomonlashdi.",
                    'Raqib biroz noaniq yurdi.',
                  ])),
    };
    return switch (reason.kind) {
      ReasonKind.pieceLost ||
      ReasonKind.fork ||
      ReasonKind.mateAllowed => [text, ...chained].join(' '),
      _ => text,
    };
  }

  static const _hardToSave = ' Hammasini birdan qutqarish qiyin.';

  /// Bundan uzoq matni boshlovchi ko'ra olmaydi.
  static const _nearMate = 5;

  /// Yutish ehtimoli bundan yuqori bo'lsa, o'yin hali ham yutuq.
  static const _stillWon = 90.0;

  /// ` d5 dagi piyodangiz ketadi.`
  static String _fallen(MoveReason reason, {required bool mine}) =>
      reason.square == null
      ? ''
      : ' ${_capitalize(_at(reason.pieces.first, reason.square!, mine: mine))} '
            'ketadi.';

  /// `d5 dagi piyodangiz` yoki `raqibning d5 dagi piyodasi`.
  static String _at(
    Role role,
    Square square, {
    required bool mine,
    String suffix = '',
  }) {
    final text = _whose(role, mine: mine, suffix: suffix);
    return mine
        ? '${square.name} dagi $text'
        : text.replaceFirst(' ', ' ${square.name} dagi ');
  }

  /// `avval "...", keyin "..."` yoki bitta yurishning o'zi.
  String _path(LineGain gain) {
    final moves = [
      for (final (i, step) in gain.path.indexed)
        '${i == 0
                ? ''
                : gain.isAnswer(step)
                ? ', javobiga '
                : ', keyin '}'
            '"${suggestMove(step.before, step.move)}"',
    ];
    return switch (moves.length) {
      0 => '',
      1 => ': ${moves.single}',
      _ => ': avval ${moves.join()}',
    };
  }

  @override
  String route(LineGain gain) => "Bu shunday bo'ladi${_path(gain)}.";

  @override
  String loss(LineGain gain, {required bool mine}) {
    final what = gain.role == null
        ? '${mine ? 'siz' : 'raqib'} taxminan ${_materialText(gain.material)} '
              "${mine ? "yo'qotasiz" : "yo'qotadi"}"
        : '${_at(gain.role!, gain.square, mine: mine)} '
              '${gain.isLate
                  ? "qiyin ahvolga tushadi va bir necha yurishdan keyin ketadi"
                  : gain.isOpen
                  ? 'xavf ostida'
                  : 'ketadi'}';
    return '${_capitalize(what)}${_path(gain)}.';
  }

  @override
  String missedGain(LineGain gain, {required bool mine}) {
    final what = gain.role == null
        ? 'taxminan ${_materialText(gain.material)}'
        : _at(gain.role!, gain.square, mine: !mine, suffix: 'ni');
    if (gain.role != null && (gain.isLate || gain.isOpen)) {
      return "${mine ? 'Siz' : 'Raqib'} $what nishonga "
          "${mine ? 'olishingiz' : 'olishi'} mumkin edi${_path(gain)}.";
    }
    return "${mine ? 'Siz' : 'Raqib'} $what yutib "
        "${mine ? 'olishingiz' : 'olishi'} mumkin edi${_path(gain)}.";
  }

  @override
  String help(Help help, {required bool mine}) {
    final Help(:kind, :at, :square) = help;
    String target() =>
        '${square!.name} dagi '
        '${_pieceName(at.board.roleAt(square)!)}ni';
    final how = switch (kind) {
      HelpKind.captures => 'hujum qiladigan donaning o\'zini olib tashlardi',
      HelpKind.escapes => '${target()} xavfdan olib chiqardi',
      HelpKind.occupies => '${square!.name} katagini oldinroq egallardi',
      HelpKind.blocks => "hujum yo'lini ${square!.name} da to'sardi",
      HelpKind.pins =>
        "hujum qiladigan donani bog'lab qo'yardi: u yursa, orqasidagi shoh "
            'ochilib qolardi',
      HelpKind.guards =>
        "${square!.name} katagini qo'riqlardi, u yerga borgan dona olinardi",
      HelpKind.defends => '${target()} himoya qilardi',
    };
    return '"${suggestMove(at, help.move)}" buning oldini olardi: $how.';
  }

  @override
  String insight(Insight insight, {required bool mine}) {
    final Insight(:kind, :piece, :square) = insight;
    String play(StoryMove step) => '"${suggestMove(step.before, step.move)}"';
    String later() {
      final second = (before: insight.at!, move: insight.move!);
      return 'avval ${play(insight.first!)}, keyin ${play(second)}. '
          '${idea(insight.idea!, mine: kind == InsightKind.laterHit ? !mine : mine)}';
    }

    final king = mine ? 'shohingiz' : 'raqib shohi';
    return switch (kind) {
      InsightKind.threatIgnored =>
        '${mine ? "Raqibning tahdidi oldin ham bor edi, siz uni to'xtatmadingiz." : "Tahdidingiz oldin ham bor edi, raqib uni to'xtatmadi."} '
            '${moveWithIdea(insight, byMe: !mine)}${_loose(insight)}',
      InsightKind.allowedHit =>
        'Endi ${mine ? 'raqibda' : 'sizda'} kuchli javob bor. '
            '${moveWithIdea(insight, byMe: !mine)}${_loose(insight)}',
      InsightKind.pinnedHit =>
        '"${suggestMove(insight.at!, insight.move!)}" '
            "${_at(piece!, square!, mine: mine, suffix: 'ga')} hujum qiladi. "
            "U bog'langan: qochsa, orqasidagi ${_pieceName(insight.behind!)} "
            'ochilib qoladi.',
      InsightKind.missedIdea =>
        '${mine ? 'Kuchliroq yurish bor edi.' : 'Raqibda kuchliroq yurish bor edi.'} '
            '${moveWithIdea(insight, byMe: mine)}',
      InsightKind.laterHit =>
        '${mine ? 'Raqib endi' : 'Endi siz'} shunday '
            "${mine ? "o'ynay oladi" : "o'ynay olasiz"}: ${later()}",
      InsightKind.laterChance =>
        '${mine ? 'Kuchliroq reja' : 'Raqibda kuchliroq reja'} bor edi: '
            '${later()}',
      InsightKind.wrongRecapture =>
        '${_capitalize(_pieceName(piece!))} bilan olish yaxshiroq edi '
            '(${square!.name} da).'
            '${insight.first == null ? '' : ' Endi ${_pieceName(insight.behind!)} shu yerda almashib ketadi: "${suggestMove(insight.first!.before, insight.first!.move)}".'}',
      InsightKind.doubledPawns when piece != null =>
        '${_capitalize(_pieceName(piece))} bilan olish kerak edi. Endi ikki '
            "piyoda bir ustunda qoldi: ular bir-birini himoya qila olmaydi.",
      InsightKind.doubledPawns =>
        'Keyingi almashuvda ${mine ? 'ikki piyodangiz' : 'raqibning ikki piyodasi'} '
            'bir ustunda qoladi: ular bir-birini himoya qila olmaydi.',
      InsightKind.shelterBroken =>
        '${_capitalize(king)} oldidagi piyodalar keyingi almashuvda buziladi: '
            'shohga hujum qilish osonlashadi.',
      InsightKind.missedShelter =>
        '"${suggestMove(insight.at!, insight.move!)}" '
            '${mine ? 'raqib shohi' : 'shohingiz'} oldidagi piyodalarni '
            'buzardi: unga hujum qilish osonlashardi.',
      InsightKind.kingDragged =>
        'Keyingi almashuvda ${mine ? 'shohingizning' : 'raqib shohining'} '
            "o'zi olishga majbur bo'ladi, shundan keyin rokirovka qilib "
            "bo'lmaydi.",
      InsightKind.kingDriven =>
        '"${suggestMove(insight.at!, insight.move!)}" shohni joyidan '
            "qo'zg'atadi, endi ${mine ? 'siz' : 'raqib'} rokirovka "
            "${mine ? 'qila olmaysiz' : 'qila olmaydi'}.",
      InsightKind.castleFirst =>
        'Avval rokirovka qilish kerak edi: $king hali xavfsiz joyda emas.',
      InsightKind.squareGivenUp =>
        'Piyoda ketgach, ${square!.name} himoyasiz qoldi: endi '
            '${_whose(piece!, mine: !mine)} shu yerga chiqadi.',
      InsightKind.blocksPawn =>
        '${_capitalize(_pieceName(piece!))} ${square!.name} dagi '
            "${mine ? "o'z piyodangizning" : "o'z piyodasining"} yo'lini "
            "to'sdi: orqadagi donalarning chiqishi qiyinlashadi.",
      InsightKind.helpsRecapture =>
        'Bu almashuv ${mine ? 'raqibga' : 'sizga'} yordam beradi: '
            '${_whose(piece!, mine: !mine)} ${square!.name} da olib, faol '
            'joyga chiqadi.',
      InsightKind.tradesWhenBehind =>
        "${mine ? 'Raqibda' : 'Sizda'} kuch ko'proq, shuning uchun "
            '${mine ? 'sizga' : 'raqibga'} ${_pieceName(piece!)} almashtirish '
            "foydasiz: donalar kamaygan sari farq ko'proq seziladi.",
      InsightKind.movedAgain =>
        "Bu ${_pieceName(piece!)} allaqachon o'yinda edi. Avval hali joyida "
            'turgan ot va fillarni chiqarish foydaliroq.',
      InsightKind.passerRuns =>
        "${mine ? 'Raqibning' : 'Sizning'} ${square!.name} dagi "
            '${mine ? 'piyodasi' : 'piyodangiz'} endi farzinga aylanishga '
            "yaqinlashadi: uni to'xtatish kerak edi.",
      InsightKind.passerClose =>
        '${_capitalize(_at(Role.pawn, square!, mine: !mine))} farzinga '
            'aylanishiga bir qadam qoldi. '
            '"${suggestMove(insight.at!, insight.move!)}" uni to\'xtatishga '
            'yordam berardi.',
      InsightKind.leftToTrade =>
        '${_capitalize(_at(piece!, square!, mine: mine))} hujum ostida edi, '
            "uni olib qochish yaxshiroq edi. Endi "
            "${_whose(insight.behind!, mine: !mine)} uni olib, almashib "
            'yuboradi.',
      InsightKind.givenBishop =>
        "${mine ? 'Siz filni otga bekorga almashtirdingiz' : 'Raqib filni otga bekorga almashtirdi'}. "
            "${mine ? 'Raqibda' : 'Sizda'} ikkala fil qoldi, ular birga "
            "ko'p katakni nazorat qiladi.",
      InsightKind.centreGiven =>
        'Endi ${mine ? 'raqib piyodasi' : 'sizning piyodangiz'} '
            '${square!.name} ga chiqib, markazni egallay oladi. '
            '"${suggestMove(insight.at!, insight.move!)}" shu katak uchun '
            'kurashardi.',
      InsightKind.missedCentre =>
        '"${suggestMove(insight.at!, insight.move!)}" markazdan '
            "ko'proq joy olardi, u yerda donalar erkinroq yuradi.",
      InsightKind.guardLeft =>
        "Ketgan ${_pieceName(piece!)} ${square!.name} ni qo'riqlab turgan "
            'edi. Endi ${mine ? "raqib u yerga bora oladi" : "siz u yerga bora olasiz"}: '
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.lineOpened =>
        "${_capitalize(_pieceName(piece!))} yo'lni to'sib turgan edi. U "
            "${square!.name} dan ketgach, "
            '"${suggestMove(insight.at!, insight.move!)}" uchun yo\'l ochildi.',
      InsightKind.defenceBlocked =>
        '${mine ? "O'z donangiz" : "Raqibning o'z donasi"} '
            '${insight.squares.first.name} da ${_pieceName(piece!)}ning '
            "yo'lini to'sib qo'ydi: u endi ${square!.name} dagi "
            "${_pieceName(insight.behind!)}ni himoya qila olmaydi. "
            '"${suggestMove(insight.at!, insight.move!)}" mumkin bo\'ldi.',
      InsightKind.kingHunted =>
        'Endi ${mine ? 'raqib' : 'siz'} ketma-ket kisht berib, '
            '${mine ? 'shohingizni' : 'raqib shohini'} '
            "${mine ? 'quvadi' : 'quvasiz'}. Birinchisi: "
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.queensOff =>
        'Bu yurishdan keyin farzinlar almashadi. '
            "${mine ? 'Sizga' : 'Raqibga'} farzinlarni doskada qoldirish "
            'foydaliroq edi.',
      InsightKind.missedQueenTrade =>
        '"${suggestMove(insight.at!, insight.move!)}" farzinlarni '
            "almashtirishga olib borardi${insight.loose ? ": kuch ko'proq bo'lganda almashuv foydali" : ', bu ${mine ? 'sizga' : 'raqibga'} foydaliroq edi'}.",
      InsightKind.missedRookTrade =>
        '"${suggestMove(insight.at!, insight.move!)}" ruxlarni '
            "almashtirishga olib borardi. Kuch ko'proq bo'lganda donalar "
            'kamaysa, yutish osonlashadi.',
      InsightKind.perpetual =>
        'Endi ${mine ? 'raqib' : 'siz'} ketma-ket kisht '
            "${mine ? 'bera oladi' : 'bera olasiz'}, shoh yashirina olmaydi. "
            'Yutuq durangga aylanadi.',
      InsightKind.emptyCheck =>
        'Kisht hech narsa bermadi: shoh shunchaki ${square!.name} ga '
            "o'tadi. Kisht faqat biror narsa yutsa foydali.",
      InsightKind.pawnGrab =>
        '${_capitalize(square!.name)} dagi piyoda ketgan vaqtga arzimasdi. '
            "${mine ? 'Raqib bu vaqtdan foydalanadi' : 'Siz bu vaqtdan foydalanishingiz mumkin'}: "
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.bringOut =>
        '${_capitalize(square!.name)} dagi ${_pieceName(piece!)} hali '
            "joyida turibdi. Uni o'yinga chiqarish vaqti edi: "
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.kingForward =>
        'Dona kam qolganda shoh kuchli donaga aylanadi. Uni oldinga '
            'yurgizish kerak edi: '
            '"${suggestMove(insight.at!, insight.move!)}".',
      InsightKind.pinnedGuard =>
        '"${suggestMove(insight.at!, insight.move!)}"dan keyin qaytarib olish qiyin: '
            "${_at(piece!, square!, mine: mine)} bog'langan, u yursa, "
            'orqasidagi ${_pieceName(insight.behind!)} ochilib qoladi.',
      InsightKind.chased =>
        '${_capitalize(_pieceName(piece!))} ${square!.name} da yaxshi '
            'turmaydi: uni "${suggestMove(insight.at!, insight.move!)}" haydab '
            "yuboradi. Qayta yurishga vaqt ketadi.",
      InsightKind.pressure =>
        '"${suggestMove(insight.at!, insight.move!)}" '
            "${_at(piece!, square!, mine: !mine, suffix: 'ni')} "
            "${insight.behind == null ? '' : '${_pieceName(insight.behind!)} bilan birga '}"
            'nishonga olardi.',
      InsightKind.pressured =>
        'Endi ${mine ? 'raqib' : 'siz'} '
            '"${suggestMove(insight.at!, insight.move!)}" bilan '
            "${_at(piece!, square!, mine: mine, suffix: 'ni')} "
            "${insight.behind == null ? '' : '${_pieceName(insight.behind!)} bilan birga '}"
            'nishonga ${mine ? 'ola oladi' : 'ola olasiz'}.',
      InsightKind.preparesCentre =>
        'Avval "${suggestMove(insight.first!.before, insight.first!.move)}", keyin '
            '"${suggestMove(insight.at!, insight.move!)}" yaxshiroq edi: shunda '
            'markaz kuchli bo\'lardi.',
      InsightKind.protects =>
        '"${suggestMove(insight.at!, insight.move!)}" ${square!.name} dagi '
            '${_pieceName(piece!)}ni himoya qilardi: uni '
            '${_whose(insight.behind!, mine: !mine)} nishonga olib turibdi.',
      InsightKind.tempoCheck =>
        'Endi ${mine ? 'raqibda' : 'sizda'} kisht bor: '
            '"${suggestMove(insight.at!, insight.move!)}". Shoh bunga javob '
            'berishga majbur. "${suggestMove(insight.first!.before, insight.first!.move)}" '
            "yurilsa, bu kisht ish bermasdi.",
      InsightKind.bishopShut =>
        '"${suggestMove(insight.at!, insight.move!)}" ${square!.name} dagi '
            "${mine ? 'filingizning' : 'raqib filining'} yo'lini to'sadi: u "
            'ancha kam katakni nazorat qiladi.',
      InsightKind.bishopTaken =>
        'Endi ${mine ? 'raqib otini' : 'siz otingizni'} ${square!.name} dagi '
            '${mine ? 'filingizga almashtirib' : 'raqib filiga almashtirib'}, '
            "ikkala filini ${mine ? 'saqlab qoladi' : 'saqlab qolasiz'}. Ikki "
            "fil birga ko'p katakni nazorat qiladi.",
      InsightKind.betterPlan =>
        '${mine ? 'Foydaliroq yurish bor edi.' : 'Raqibda foydaliroq yurish bor edi.'} '
            '${moveWithIdea(insight, byMe: mine)}',
      InsightKind.lostPawnEnding =>
        'Keyingi almashuvdan keyin doskada faqat shohlar va piyodalar qoladi, '
            "bunda ${mine ? 'raqib yutadi' : 'siz yutasiz'}. Donalarni "
            'almashtirmaslik kerak edi.',
      InsightKind.mateWasNear =>
        'Mat xavfi bu yurishdan oldin ham bor edi: u '
            '"${suggestMove(insight.at!, insight.move!)}" bilan boshlanadi. '
            "${mine ? "Siz uni to'xtatmadingiz" : "Raqib uni to'xtatmadi"}.",
    };
  }

  static String _loose(Insight insight) => insight.trapped
      ? ' Uning qochadigan xavfsiz joyi yo\'q.'
      : insight.loose
      ? ' Uni hech narsa himoya qilmayapti.'
      : '';

  static String _pieceLost(
    MoveReason reason,
    GameStep step,
    String material,
    MoveCause? cause,
  ) {
    final piece = _pieceObject(reason.pieces.first, mine: true);
    if (cause != null) {
      return 'Endi raqib $piece olishi mumkin. Siz taxminan $material '
          "yo'qotasiz.";
    }
    final moved = reason.square == step.move!.to;
    return moved
        ? 'Donani zarba ostiga qo\'ydingiz: raqib $piece olishi mumkin. Siz '
              'taxminan $material yo\'qotasiz.'
        : reason.isDefended
        ? '${_capitalize(piece)} hujum ostida qoldirdingiz: himoyasi yetarli '
              'emas, raqib uni olishi mumkin. Siz taxminan $material '
              "yo'qotasiz."
        : '${_capitalize(piece)} himoyasiz qoldirdingiz: endi raqib uni olishi '
              'mumkin. Siz taxminan $material yo\'qotasiz.';
  }

  /// `raqibning oti` yoki `otingiz`, qo'shimcha bilan `raqibning otiga`.
  static String _whose(Role role, {required bool mine, String suffix = ''}) {
    final object = _pieceObject(role, mine: mine);
    return '${object.substring(0, object.length - 2)}$suffix';
  }

  @override
  String cause(MoveCause cause, {required bool mine}) {
    final at = '${cause.square?.name} dagi';
    String victim([String suffix = '']) {
      final text = _whose(cause.victim!, mine: mine, suffix: suffix);
      return mine ? '$at $text' : text.replaceFirst(' ', ' $at ');
    }

    final attacker = cause.attacker == null
        ? ''
        : _whose(cause.attacker!, mine: !mine);
    return switch (cause.kind) {
      CauseKind.ignoredAttack =>
        mine
            ? 'Raqib oxirgi yurishi bilan ${victim('ga')} hujum qilgan edi, '
                  'siz esa bunga javob bermadingiz.'
            : 'Siz oxirgi yurishingiz bilan ${victim('ga')} hujum qilgan '
                  'edingiz, u esa bunga javob bermadi.',
      CauseKind.oldAttack =>
        'Bu xavf oldin ham bor edi: $attacker ${victim('ni')} nishonga olib '
            'turgan edi.',
      CauseKind.ignoredMate =>
        '${_capitalize(attacker)} bir yurishda mat qilish bilan tahdid qilib '
            '${mine ? "turgan edi, siz buni ko'rmadingiz." : "turgan edi, raqib buni ko'rmadi."}',
      CauseKind.ignoredFork =>
        'Bu xavf oldin ham bor edi: $attacker ${cause.square!.name} ga '
            'yurishga tayyor turgan edi.',
      CauseKind.leftDefence =>
        '${mine ? 'Yurgan donangiz' : 'Yurgan dona'} ${victim('ni')} himoya '
            'qilib turgan edi. U ketgach, himoya yetmay qoldi.',
      CauseKind.openedLine =>
        "${mine ? 'Yurgan donangiz' : 'Yurgan dona'} yo'lni to'sib turgan edi. "
            "U ketgach, $attacker uchun ${victim('ga')} yo'l ochildi.",
      CauseKind.steppedIntoAttack =>
        '${_capitalize(attacker)} ${cause.square!.name} katagini nazorat '
            'qiladi. ${cause.defended ? "Himoya bor, lekin yetarli emas: almashuvda baribir ${mine ? 'raqib yutadi' : 'siz yutasiz'}." : "U yerdagi ${_whose(cause.victim!, mine: mine, suffix: 'ni')} esa hech narsa himoya qilmaydi."}',
    };
  }

  @override
  String gainedFactor(FactorGap gap, {required bool mine}) {
    final FactorGap(:now, :other) = gap;
    final who = mine ? 'siz' : 'raqib';
    return switch (gap.factor) {
      Factor.center =>
        "Markazni kuchaytiradi: endi to'rt markaziy katakdan $now tasini $who "
            'nazorat ${mine ? 'qilasiz' : 'qiladi'} (oldin $other ta edi).',
      Factor.kingDanger =>
        "${mine ? 'Shohingiz' : 'Raqib shohi'} xavfsizroq bo'ldi: atrofida "
            'hujum ostidagi kataklar $other tadan $now taga kamaydi.',
      Factor.activity =>
        '${mine ? 'Donalaringiz' : 'Raqib donalari'} erkinroq: endi ular $now '
            'ta xavfsiz katakka yura oladi (oldin $other ta edi).',
      _ =>
        "Ko'proq joy egallaydi: endi $who $now ta katakni nazorat "
            '${mine ? 'qilasiz' : 'qiladi'} (oldin $other ta edi).',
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
        mine
            ? 'raqib $moves yurishda mat qilardi'
            : 'siz $moves yurishda mat qilardingiz',
      null => 'taxminan ${_materialText(alternative.material)} boy berilardi',
    };
    return 'Agar "${suggestion(other)}" yurilsa, $result.';
  }

  static String _myPiece(Role role) => switch (role) {
    Role.pawn => 'piyodam',
    Role.knight => 'otim',
    Role.bishop => 'filim',
    Role.rook => 'ruxim',
    Role.queen => 'farzinim',
    Role.king => 'shohim',
  };

  /// `otingiz` va unga qo'shimcha: `otingizga`.
  static String _yours(Role role, [String suffix = '']) {
    final object = _pieceObject(role, mine: true);
    return '${object.substring(0, object.length - 2)}$suffix';
  }

  /// `otim f7 ga yursa`.
  static String _ifIPlay(MoveFacts facts) {
    final MoveFacts(:piece, :to, :captured, :promotion) = facts;
    if (facts.castlesShort != null || piece == null || to == null) {
      return facts.castlesShort != null
          ? 'rokirovka qilsam'
          : '${facts.san} yursam';
    }
    final me = _myPiece(piece);
    final check = facts.isCheck && !facts.isCheckmate;
    if (promotion != null) {
      final taken = captured == null ? '' : ' ${_yours(captured, 'ni')} olib,';
      return '$me$taken ${to.name} da ${_pieceName(promotion)}ga aylansa';
    }
    if (captured != null) {
      final taken = '$me ${to.name} dagi ${_yours(captured, 'ni')}';
      return check ? '$taken kisht bilan olsa' : '$taken olsa';
    }
    return '$me ${to.name} ga ${check ? 'kisht bilan ' : ''}yursa';
  }

  /// `ikkala ruxingizga`, nishonlar bir xil bo'lsa.
  static String? _both(List<Role> targets) =>
      targets.length == 2 && targets.first == targets.last
      ? 'ikkala ${_yours(targets.first, 'ga')}'
      : null;

  /// Shu yurish nima beradi: `birdaniga shohingizga va ruxingizga hujum qiladi`.
  static String? _then(MoveIdea idea) {
    final MoveIdea(:targets, :piece) = idea;
    return switch (idea.kind) {
      IdeaKind.fork =>
        'birdaniga ${_both(targets) ?? [for (final role in distinctTargets(targets)) _yours(role, 'ga')].join(' va ')} '
            'hujum qiladi',
      IdeaKind.discovered =>
        "orqasidagi ${_myPiece(piece!)}ning yo'li ochilib, "
            '${_yours(targets.first, 'ga')} hujum qiladi',
      IdeaKind.mateThreat => 'keyingi yurishda mat qilmoqchi bo\'laman',
      IdeaKind.threat =>
        'keyin kisht berib, ${_yours(targets.first, 'ni')} yutaman',
      IdeaKind.pin =>
        "${_yours(targets.first)} bog'lanib qoladi: u yursa, orqasidagi "
            '${_yours(targets.last)} ochiladi',
      IdeaKind.attack => '${_yours(targets.first, 'ga')} hujum qiladi',
      _ => null,
    };
  }

  @override
  String myIdea(MoveIdea idea) => switch (idea) {
    MoveIdea(kind: IdeaKind.trade, material: != 0) =>
      'Men oldindaman, shuning uchun teng almashuv menga foydali.',
    MoveIdea(kind: IdeaKind.seventhRank) =>
      'Ruxim qarorgohingizga kiradi va piyodalaringizga bosim qiladi.',
    MoveIdea(kind: IdeaKind.passedPawn) =>
      "O'tgan piyodamni suraman: yo'lida piyodangiz yo'q, u farzinga "
          'aylanishga yaqinlashdi.',
    _ => super.myIdea(idea),
  };

  @override
  String warning(CoachVerdict verdict) {
    switch (verdict.end) {
      case CoachEnd.stalemate:
        return "Bu yurishdan keyin menda yurish qolmaydi: bu pat, ya'ni "
            'durang. Siz esa yutib turibsiz.';
      case CoachEnd.repetition:
        return "Bu holat uchinchi marta takrorlanadi va o'yin durang bo'ladi. "
            "Siz esa yutib turibsiz, boshqa yo'l qidiring.";
      case CoachEnd():
        return "Bu yurishdan keyin o'yin durang bo'ladi. Siz esa yutib "
            'turibsiz.';
      case null:
    }
    final reason = verdict.review.reason;
    final reply = verdict.review.replyMove;
    final material = _materialText(reason?.material ?? 0);
    if (reason?.kind == ReasonKind.mateMissed) {
      return 'Hozir sizda ${reason!.mateIn} yurishda mat qilish imkoni bor. '
          "Shohimga yaxshilab qarang.";
    }
    if (verdict.isChance) {
      return 'Hozir sizda taxminan $material yutish imkoni bor. Donalarimga '
          'yaxshilab qarang.';
    }
    if (reason == null || reply == null) {
      return 'Bu yurishdan keyin ahvolingiz ancha yomonlashadi.';
    }
    final facts = MoveFacts.of(verdict.current.position, reply);
    final play = _ifIPlay(facts);
    if (reason.kind == ReasonKind.mateAllowed) {
      return facts.isCheckmate
          ? "Hozir $play, mat bo'lasiz."
          : 'Endi sizni ${reason.mateIn} yurishda mat qila olaman. Hozir '
                '$play, qutulish qiyin.';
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
        'Endi rokirovka qila olmaysiz.',
      if (then != null) ...[
        'Hozir $play, $then.',
        loses
            ? "Siz taxminan $material yo'qotasiz."
            : 'Ahvolingiz ancha yomonlashadi.',
      ] else if (reason.kind == ReasonKind.pieceLost)
        "Hozir $play, siz taxminan $material yo'qotasiz."
      else if (loses)
        "Hozir $play, bir necha yurishdan keyin taxminan $material "
            "yo'qotasiz."
      else
        'Hozir $play, ahvolingiz ancha yomonlashadi.',
    ].join(' ');
  }

  @override
  String lineResult(
    Punishment line, {
    required bool mine,
    required bool isBetter,
  }) {
    if (line.isMate) return "Natija: mat, o'yin shu yerda tugaydi.";
    final material = _materialText(line.materialLost);
    return line.materialLost > 0
        ? "Natija: ${mine ? "siz taxminan $material yo'qotasiz" : 'siz taxminan $material yutasiz'}."
        : !isBetter
        ? "Natija: donalar soni bo'yicha hech kim yutmadi, ahvol saqlanib qoldi."
        : "Natija: donalar soni bo'yicha hech kim yutmadi, lekin ${mine ? 'raqibning ahvoli' : 'sizning ahvolingiz'} yaxshiroq.";
  }

  @override
  String punishmentResult(Punishment punishment, Factor? loss) {
    if (punishment.isMate) return "Natija: mat, o'yin shu yerda tugaydi.";
    if (punishment.materialLost > 0) {
      return "Natija: siz taxminan ${_materialText(punishment.materialLost)} "
          "yo'qotdingiz. Xatoning badali shu.";
    }
    return switch (loss) {
      Factor.territory =>
        "Donalar hisobida yutqazmadingiz, lekin hudud menga o'tdi: donalaringizga joy "
            'torayib, menikiga kengayadi.',
      Factor.center =>
        "Donalar hisobida yutqazmadingiz, lekin markaz menga o'tdi: endi donalarim istalgan "
            'tomonga tez yetadi.',
      Factor.activity =>
        "Donalar hisobida yutqazmadingiz, lekin donalaringiz sustlashdi: ular bora oladigan "
            'xavfsiz kataklar kamaydi.',
      Factor.kingDanger =>
        "Donalar hisobida yutqazmadingiz, lekin shohingizning atrofi zaiflashdi: hujum qilishim "
            'osonlashdi.',
      _ =>
        "Donalar hisobida hozircha yutqazmadingiz, lekin tashabbus menga o'tdi. Zarari keyinroq "
            'seziladi.',
    };
  }

  @override
  String mistakeKind(ReasonKind kind) => switch (kind) {
    ReasonKind.mateAllowed => "Raqib matini ko'rmaslik",
    ReasonKind.mateMissed => "O'z matini ko'rmaslik",
    ReasonKind.pieceLost => 'Himoyasiz qolgan dona',
    ReasonKind.fork => 'Vilkaga tushish',
    ReasonKind.materialLost => "Bir necha yurishda dona yo'qotish",
    ReasonKind.materialMissed => "Yutuqli yurishni ko'rmaslik",
    ReasonKind.slowDevelopment => 'Donalarni kech chiqarish',
    ReasonKind.castlingLost => "Rokirovkani yo'qotish",
    ReasonKind.badTrade => 'Foydasiz almashuv',
    ReasonKind.positional => 'Ahvolni yomonlashtirish',
  };

  @override
  String mistakeAdvice(ReasonKind kind) => switch (kind) {
    ReasonKind.mateAllowed =>
      'Yurishdan oldin raqibning kisht beradigan yurishlarini qarang: '
          "shohingizning qochadigan joyi bormi?",
    ReasonKind.mateMissed =>
      "Raqib shohi ochiq qolsa, avval barcha kisht beradigan yurishlarni "
          "ko'rib chiqing.",
    ReasonKind.pieceLost =>
      "Yurishdan oldin o'zingizdan so'rang: shundan keyin raqib biror "
          'donamni tekinga oladimi?',
    ReasonKind.fork =>
      'Raqib otining keyingi sakrashlarini kuzating: bir yurishda ikki '
          'donangizga hujum qila oladigan katak bormi?',
    ReasonKind.materialLost =>
      "Raqibning eng kuchli javobini, keyin o'zingiznikini o'ylang: kamida "
          "ikki yurish oldinga qarang.",
    ReasonKind.materialMissed =>
      'Har yurishda avval raqibning himoyasiz donalarini qidiring: ularni '
          'olish yoki ularga hujum qilish mumkinmi?',
    ReasonKind.slowDevelopment =>
      "Birinchi 10 yurishda ot va fillarni chiqaring, rokirovka qiling. Bir "
          'donani sababsiz ikki marta yurmang.',
    ReasonKind.castlingLost =>
      "O'yin boshida shohni qo'zg'atmang va rokirovkani kechiktirmang.",
    ReasonKind.badTrade =>
      "Almashishdan oldin so'rang: qaytarib olgan dona raqibda yaxshiroq "
          'joyga chiqib qolmaydimi?',
    ReasonKind.positional =>
      "Aniq reja topilmasa, eng yomon turgan donangizni yaxshiroq joyga "
          "o'tkazing va shohingiz xavfsizligini tekshiring.",
  };

  @override
  String idea(MoveIdea idea, {required bool? mine}) {
    // Tomoshabin uchun ham nishon "raqibniki", himoyalanadigan dona "o'ziniki".
    final byMe = mine ?? true;
    // Nishon raqib tomonniki, himoyalanadigan dona esa yurgan tomonniki.
    String target(Role role) => _pieceObject(role, mine: !byMe);
    String own(Role role) => mine == true
        ? _pieceObject(role, mine: true)
        : _pieceObject(role, mine: false).replaceFirst('raqibning', "o'z");
    String toward(Role role) => _whose(role, mine: !byMe, suffix: 'ga');

    String move() => '${_pieceName(idea.piece!)} ${idea.threat!.to.name}';
    final targets = idea.targets;
    return switch (idea.kind) {
      IdeaKind.fork => () {
        // "raqibning shohiga va ruxiga": egasi bir marta aytiladi.
        final names = [
          toward(targets.first),
          for (final role in targets.skip(1))
            toward(role).replaceFirst('raqibning ', ''),
        ].join(' va ');
        return "Vilka: birdaniga $names hujum qiladi."
            '${idea.escapable ? '' : _hardToSave}';
      }(),
      IdeaKind.promotion => 'Piyoda ${_pieceName(idea.piece!)}ga aylanadi.',
      IdeaKind.winsPiece => _capitalize(
        '${target(targets.first)} tekinga oladi.',
      ),
      IdeaKind.goodTrade =>
        'Foydali almashuv: ${target(targets.first)} oladi, foyda taxminan '
            '${_materialText(idea.material)}.',
      IdeaKind.removeAttacker => () {
        final saved = [
          own(targets[1]),
          for (final role in targets.skip(2))
            own(role).replaceFirst("o'z ", ''),
        ].join(' va ');
        return "Hujumchini yo'qotadi: ${target(targets.first)} olib, $saved "
            'qutqaradi.';
      }(),
      IdeaKind.discovered =>
        "Yo'l ochildi: endi orqadagi ${_pieceName(idea.piece!)} "
            '${toward(targets.first)} hujum qiladi.',
      IdeaKind.mateThreat => 'Tahdid: keyingi yurishda mat (${move()}).',
      IdeaKind.threat =>
        "Tahdid: keyingi yurishda ${move()} ga o'tib kisht beradi va "
            '${target(targets.first)} yutadi.',
      // Bir xil donalar ikkita bo'lsa, qaysi biri ekani katagidan bilinadi.
      IdeaKind.attack when idea.arrows.length > 1 => _capitalize(
        '${_at(targets.first, idea.arrows.first.$2, mine: !byMe, suffix: 'ga')} '
        'va ${idea.arrows[1].$2.name} dagi ${_pieceName(targets[1])}ga '
        'birdan hujum qiladi.',
      ),
      IdeaKind.attack => _capitalize(
        '${idea.arrows.isEmpty ? toward(targets.first) : _at(targets.first, idea.arrows.first.$2, mine: !byMe, suffix: 'ga')} hujum qiladi.',
      ),
      IdeaKind.pin =>
        "${_capitalize(target(targets.first))} bog'laydi: u yursa, orqasidagi "
            '${_pieceName(targets.last)} ochilib qoladi.',
      IdeaKind.recapture =>
        'Zarbaga javob qaytaradi: ${target(targets.first)} oladi.',
      IdeaKind.escape => 'Zarba ostidagi ${own(targets.first)} qutqaradi.',
      IdeaKind.defend => _capitalize('${own(targets.first)} himoya qiladi.'),
      IdeaKind.castle =>
        "Shohni xavfsizroq joyga oladi va ruxni o'yinga kiritadi.",
      IdeaKind.evadeCheck => 'Kishtdan himoyalanadi.',
      IdeaKind.preventsMate =>
        byMe
            ? "Mat tahdidini to'xtatadi: aks holda raqib keyingi yurishda mat "
                  'qilardi (${move()}).'
            : "Sizning mat tahdidingizni to'xtatadi (${move()}).",
      IdeaKind.onlyMove => "Bu yerda boshqa yurish yo'q edi.",
      IdeaKind.trade => switch ((mine, idea.material)) {
        (_, 0) =>
          targets.first == idea.piece
              ? 'Teng almashuv: ${_pieceName(targets.first)}lar almashadi.'
              : 'Teng almashuv: ${_pieceName(idea.piece!)} va '
                    '${_pieceName(targets.first)} almashadi.',
        (true, _) =>
          'Siz oldindasiz, shuning uchun teng almashuv foydali: donalar '
              'kamaysa, yutish osonlashadi.',
        (null, _) =>
          "Oldinda turgan tomon uchun teng almashuv foydali: donalar kamaysa, "
              'yutish osonlashadi.',
        (false, _) => "Raqib oldinda, shuning uchun teng almashuvga boryapti.",
      },
      IdeaKind.passedPawn =>
        "O'tgan piyodani suradi: yo'lida raqib piyodasi yo'q, u farzinga "
            'aylanishga yaqinlashdi.',
      IdeaKind.blockade =>
        byMe
            ? "Raqibning farzinga intilayotgan piyodasi yo'lini to'sadi."
            : "Farzinga intilayotgan piyodangiz yo'lini to'sadi.",
      IdeaKind.openFile =>
        "Ruxni ochiq yo'lga qo'yadi: bu vertikalda piyoda yo'q, rux uzoqqa "
            'uradi.',
      IdeaKind.seventhRank =>
        byMe
            ? 'Rux raqib qarorgohiga kiradi: u yerda piyodalarga va shohga '
                  'bosim qiladi.'
            : "Raqib ruxi qarorgohingizga kiradi va piyodalaringizga bosim "
                  'qiladi.',
      IdeaKind.outpost =>
        '${_capitalize(_pieceName(idea.piece!))}ni mustahkam katakka qo\'yadi: '
            "piyoda himoya qiladi, ${byMe ? 'raqib' : 'sizning'} piyodalari"
            "${byMe ? '' : 'ngiz'} uni hayday olmaydi.",
      IdeaKind.luft =>
        "Shohga qochish yo'li ochadi: oxirgi qatorda mat bo'lish xavfi "
            'kamayadi.',
      IdeaKind.supportCenter =>
        "Markazdagi ${mine == true ? 'piyodangizni' : 'piyodasini'} qo'llab-quvvatlaydi.",
      IdeaKind.challengeCenter =>
        '${byMe ? 'Raqibning markazdagi piyodasiga' : 'Markazdagi piyodangizga'}'
            ' bosim qiladi.',
      IdeaKind.opensBishop => "Filga yo'l ochadi.",
      IdeaKind.kingActive =>
        "Shohni markazga yaqinlashtiradi: donalar kam qolganda shoh ham kuchli "
            'dona.',
      IdeaKind.activity => () {
        final (was, now) = idea.squares!;
        return '${_capitalize(_pieceName(idea.piece!))}ni faolroq qiladi: endi '
            '$was emas, $now katakni nazorat qiladi.';
      }(),
      IdeaKind.develop =>
        "${_capitalize(_pieceName(idea.piece!))}ni o'yinga kiritadi.",
      IdeaKind.center => "Markazni egallaydi va donalarga yo'l ochadi.",
    };
  }
}
