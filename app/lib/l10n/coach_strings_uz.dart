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
  String explanation(MoveReview review, GameStep step, {required bool mine}) {
    if (step.position.isCheckmate) {
      return mine ? "Mat! Siz o'yinni yutdingiz." : "Mat. Raqib o'yinni yutdi.";
    }
    final reason = review.reason;
    if (reason != null) {
      final text = _reasonText(review, reason, step, mine: mine);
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
        "A'lo yurish: ahvol o'zgarmadi.",
        'Ishonchli yurish. Eng kuchlisi bilan farqi juda kichik.',
      ]),
      MoveGlyph.good => _pick(step, const [
        'Yaxshi yurish. Biroz kuchliroq yurish ham bor edi.',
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
            ? _pieceLost(reason, step, material)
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

  static String _pieceLost(MoveReason reason, GameStep step, String material) {
    final piece = _pieceObject(reason.pieces.first, mine: true);
    final moved = reason.square == step.move!.to;
    return moved
        ? 'Donani zarba ostiga qo\'ydingiz: raqib $piece olishi mumkin. Siz '
              'taxminan $material yo\'qotasiz.'
        : '${_capitalize(piece)} himoyasiz qoldirdingiz: endi raqib uni olishi '
              'mumkin. Siz taxminan $material yo\'qotasiz.';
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

  @override
  String details(
    MoveReview review,
    GameStep step, {
    required String? bestSan,
    required String? replySan,
  }) {
    if (step.position.isCheckmate) return "Mat! O'yin shu yurish bilan tugadi.";
    final reason = review.reason;
    if (reason != null) {
      final text = _errorDetails(
        reason,
        step,
        bestSan: bestSan,
        replySan: replySan,
        lost: review.lostPercent,
      );
      return review.glyph == MoveGlyph.miss &&
              reason.kind != ReasonKind.mateMissed
          ? 'Raqibning xatosidan foydalanilmadi. $text'
          : text;
    }
    return switch (review.glyph) {
      MoveGlyph.brilliant =>
        "Material qurbon qilinadi, lekin bu pozitsiyadagi eng kuchli yurish: "
            "raqib qurbonni olsa ham ustunlikka erisha olmaydi.",
      MoveGlyph.great =>
        "Pozitsiyani ushlab turgan yagona yaxshi yurish. Keyingi eng yaxshi "
            "variantda yutish ehtimoli ${review.leadPercent.round()} "
            "foiz punktiga kamroq bo'lardi.",
      MoveGlyph.interesting =>
        "Material evaziga faol o'yin. Eng aniq yurish emas, lekin pozitsiya "
            "buzilmaydi va raqibga qiyin masala qo'yiladi.",
      MoveGlyph.book => "Debyut nazariyasida ma'lum yurish.",
      MoveGlyph.best => 'Dvijok tavsiya qilgan eng yaxshi yurish.',
      MoveGlyph.excellent => 'Eng yaxshi yurishdan deyarli farq qilmaydi.',
      _ => 'Yaxshi yurish, lekin biroz kuchliroq variant bor edi.',
    };
  }

  static String _errorDetails(
    MoveReason reason,
    GameStep step, {
    required String? bestSan,
    required String? replySan,
    required double lost,
  }) {
    final percent = 'Yutish ehtimoli ${lost.round()} foiz punktiga tushdi.';
    String loss(String text) =>
        '$text Natijada taxminan ${reason.material} birlik material '
        "yo'qotiladi (piyoda = 1). $percent";
    String names() =>
        reason.pieces.map((role) => '${_pieceName(role)}ni').join(' va ');

    return switch (reason.kind) {
      ReasonKind.mateAllowed =>
        'Endi raqib ${reason.mateIn} yurishda mat qiladi'
            '${replySan == null ? '' : ', $replySan dan boshlab'}.',
      ReasonKind.mateMissed =>
        "Majburiy mat qo'ldan chiqdi: $bestSan bilan "
            '${reason.mateIn} yurishda mat bor edi.',
      ReasonKind.pieceLost => loss(
        reason.square == step.move!.to
            ? 'Hozir yurgan donangiz zarba ostida qoldi: '
                  'raqib $replySan bilan ${names()} oladi.'
            : 'Raqib $replySan bilan ${reason.square?.name} dagi '
                  '${names()} oladi.',
      ),
      ReasonKind.fork => loss(
        'Raqib $replySan bilan vilka qiladi: bir yurishda '
        '${names()} nishonga oladi.',
      ),
      ReasonKind.materialLost => loss(
        replySan == null
            ? 'Raqib material yutadi.'
            : 'Raqib $replySan bilan kuchli tahdid yaratadi.',
      ),
      ReasonKind.materialMissed => switch (reason.available) {
        null =>
          "$bestSan yaxshiroq edi: material bo'yicha taxminan "
              '${reason.material} birlik foydaliroq (piyoda = 1). $percent',
        final available =>
          'Material yutish imkoni boy berildi: $bestSan taxminan '
              '$available birlik ustunlik berardi (piyoda = 1). $percent',
      },
      ReasonKind.slowDevelopment =>
        "Rivojlanishda orqada qolinadi: ${bestSan ?? 'dona chiqarish'} "
            'kuchliroq edi. $percent',
      ReasonKind.castlingLost =>
        "Rokirovka huquqi yo'qoldi, shoh markazda qoladi. $percent",
      ReasonKind.badTrade =>
        'Material teng, lekin almashuvdan keyin raqib pozitsiyasi yaxshilandi'
            '${replySan == null ? '' : ' ($replySan)'}. $percent',
      ReasonKind.positional =>
        "Material darhol yo'qolmaydi, lekin pozitsiya yomonlashadi"
            '${replySan == null ? '' : ": raqibning eng kuchli javobi $replySan"}. '
            '$percent',
    };
  }
}
