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
  }) {
    if (step.position.isCheckmate) {
      return mine ? "Mat! Siz o'yinni yutdingiz." : "Mat. Raqib o'yinni yutdi.";
    }
    final reason = review.reason;
    if (reason != null) {
      final text = _reasonText(review, reason, step, mine: mine, cause: cause);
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
  }) {
    final material = _materialText(reason.material);
    final change = _change(review, mine: mine);
    String withChange(String text) => change == null ? text : '$text $change';
    return switch (reason.kind) {
      ReasonKind.mateAllowed =>
        mine
            ? 'Ehtiyot bo\'ling: endi raqib ${reason.mateIn} yurishda mat qila oladi.'
            : 'Raqib xato qildi: endi siz ${reason.mateIn} yurishda mat qila olasiz!',
      ReasonKind.mateMissed =>
        mine
            ? "Bu yerda ${reason.mateIn} yurishda mat qilishingiz mumkin edi."
            : 'Raqib ${reason.mateIn} yurishda mat qila olardi, lekin ko\'rmadi.',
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
      ReasonKind.materialLost =>
        mine
            ? _pick(step, [
                'Bir necha yurishdan keyin siz taxminan $material yo\'qotasiz.',
                "Zarar darhol ko'rinmaydi: bir necha yurishdan keyin taxminan "
                    "$material ketadi.",
              ])
            : 'Raqib xato qildi: bir necha yurishda taxminan $material '
                  'yutishingiz mumkin.',
      ReasonKind.materialMissed =>
        mine
            ? _pick(step, [
                'Bu yerda taxminan $material yutish imkoni bor edi.',
                'Imkoniyat o\'tib ketdi: taxminan $material yutsa bo\'lardi.',
              ])
            : 'Raqib taxminan $material yuta olardi, lekin ko\'rmadi.',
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
            (mine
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
  }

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
  String missedFactor(FactorGap gap, {required bool mine}) {
    final FactorGap(:now, :other) = gap;
    final who = mine ? 'siz' : 'raqib';
    return switch (gap.factor) {
      Factor.center =>
        "Yaxshiroq yurishda $who markazdagi to'rt katakdan $other tasini "
            'nazorat qilar${mine ? 'dingiz' : 'di'}, hozir esa $now tasini.',
      Factor.kingDanger =>
        "${mine ? 'Shohingiz' : 'Raqib shohi'} atrofida hujum ostidagi "
            "kataklar $now ta bo'ldi, yaxshiroq yurishda $other ta bo'lardi.",
      Factor.activity =>
        "Yaxshiroq yurishda ${mine ? 'donalaringiz' : 'raqib donalari'} "
            '$other ta xavfsiz katakka yura olardi, hozir esa $now ta.',
      _ =>
        'Yaxshiroq yurishda $who $other ta katakni nazorat '
            'qilar${mine ? 'dingiz' : 'di'}, hozir esa $now ta.',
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
    String toward(Role role) {
      final object = target(role);
      return '${object.substring(0, object.length - 2)}ga';
    }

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
        return "Vilka: birdaniga $names hujum qiladi. Hammasini birdan "
            'qutqarish qiyin.';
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
      IdeaKind.attack => _capitalize('${toward(targets.first)} hujum qiladi.'),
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
