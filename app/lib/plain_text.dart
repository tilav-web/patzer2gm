import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';

/// Boshlovchilar uchun oddiy tildagi izohlar.
///
/// "Siz" doim ilova foydalanuvchisi, "raqib" uning raqibi.

String pieceName(Role role) => switch (role) {
  Role.pawn => 'piyoda',
  Role.knight => 'ot',
  Role.bishop => 'fil',
  Role.rook => 'rux',
  Role.queen => 'farzin',
  Role.king => 'shoh',
};

String _capitalize(String text) => text[0].toUpperCase() + text.substring(1);

/// `otingizni` yoki `raqibning otini`.
String _pieceObject(Role role, {required bool mine}) {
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

/// Yurishni so'z bilan aytadi: `Ot f3 ga yurdi, kisht`.
String describeMove(Position before, Move played) {
  final move = before.normalizeMove(played);
  final after = before.playUnchecked(move);
  final String text;
  if (move is NormalMove) {
    final role = before.board.roleAt(move.from)!;
    final target = before.board.pieceAt(move.to);
    if (target != null && target.color == before.turn) {
      text = move.to > move.from ? 'Qisqa rokirovka' : 'Uzun rokirovka';
    } else {
      final name = _capitalize(pieceName(role));
      final captured =
          target?.role ??
          // Yo'l-yo'lakay olish: piyoda bo'sh katakka qiyshiq yuradi.
          (role == Role.pawn && move.from.file != move.to.file
              ? Role.pawn
              : null);
      final promotion = move.promotion;
      text = [
        captured == null
            ? '$name ${move.to.name} ga yurdi'
            : '$name ${move.to.name} da ${pieceName(captured)}ni oldi',
        if (promotion != null) '${pieceName(promotion)}ga aylandi',
      ].join(' va ');
    }
  } else {
    text = before.makeSan(move).$2;
  }
  if (after.isCheckmate) return '$text, mat!';
  return after.isCheck ? '$text, kisht' : text;
}

/// Material miqdorini tanish dona bilan tushuntiradi.
String _materialText(int value) => switch (value) {
  <= 1 => 'bir piyoda',
  2 => 'ikki piyoda',
  <= 4 => 'bitta ot yoki fil',
  <= 7 => 'bitta rux',
  _ => 'bitta farzin',
};

/// Nima bo'lganini tushuntiradi. [mine] yurishni foydalanuvchi qilganmi.
String plainExplanation(
  MoveReview review,
  GameStep step, {
  required bool mine,
}) {
  if (step.position.isCheckmate) {
    return mine ? "Mat! Siz o'yinni yutdingiz." : "Mat. Raqib o'yinni yutdi.";
  }
  final reason = review.reason;
  if (reason != null) {
    final text = _reasonText(reason, mine: mine);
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
          ? "Barakalla! Bu yerda faqat shu yurish yaxshi edi va siz uni topdingiz."
          : 'Raqib yagona yaxshi yurishni topdi.',
    MoveGlyph.best =>
      mine
          ? 'Zo\'r! Kompyuter ham aynan shunday yurardi.'
          : 'Raqib eng yaxshi yurishni topdi.',
    MoveGlyph.excellent =>
      'Juda yaxshi yurish, eng kuchlisidan deyarli qolishmaydi.',
    MoveGlyph.good => 'Yaxshi yurish. Biroz kuchliroq yurish ham bor edi.',
    MoveGlyph.interesting =>
      'Dona evaziga hujum. Tavakkal yurish, lekin xato emas.',
    _ => "Bu ma'lum debyut yurishi: ustalar ham o'yinni shunday boshlaydi.",
  };
}

String _reasonText(MoveReason reason, {required bool mine}) {
  final material = _materialText(reason.material);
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
          ? 'Endi raqib ${_pieceObject(reason.pieces.first, mine: true)} '
                'olishi mumkin. Siz taxminan $material yo\'qotasiz.'
          : 'Raqib xato qildi: endi siz '
                '${_pieceObject(reason.pieces.first, mine: false)} olishingiz '
                'mumkin. Bu taxminan $material foyda.',
    ReasonKind.fork =>
      mine
          ? 'Endi raqib bitta yurish bilan bir nechta donangizga hujum qiladi: '
                '${reason.pieces.map(pieceName).join(' va ')}. Bu "vilka" '
                'deyiladi, hammasini birdan qutqarib bo\'lmaydi.'
          : 'Raqib xato qildi: endi siz bitta yurish bilan uning bir nechta '
                'donasiga hujum qila olasiz: '
                '${reason.pieces.map(pieceName).join(' va ')}. Bu "vilka" '
                'deyiladi.',
    ReasonKind.materialLost =>
      mine
          ? 'Bir necha yurishdan keyin siz taxminan $material yo\'qotasiz.'
          : 'Raqib xato qildi: bir necha yurishda taxminan $material '
                'yutishingiz mumkin.',
    ReasonKind.materialMissed =>
      mine
          ? 'Bu yerda taxminan $material yutish imkoni bor edi.'
          : 'Raqib taxminan $material yuta olardi, lekin ko\'rmadi.',
    ReasonKind.positional =>
      mine
          ? "Dona yo'qotmadingiz, lekin ahvolingiz yomonlashdi."
          : "Raqib dona yo'qotmadi, lekin ahvoli yomonlashdi.",
  };
}

/// Yurish maqsadini aytadi. [mine] yurishni foydalanuvchi qilganmi.
String ideaText(MoveIdea idea, {required bool mine}) {
  // Nishon raqib tomonniki, himoyalanadigan dona esa yurgan tomonniki.
  String target(Role role) => _pieceObject(role, mine: !mine);
  String own(Role role) => mine
      ? _pieceObject(role, mine: true)
      : _pieceObject(role, mine: false).replaceFirst('raqibning', "o'z");
  String toward(Role role) {
    final object = target(role);
    return '${object.substring(0, object.length - 2)}ga';
  }

  String move() => '${pieceName(idea.piece!)} ${idea.threat!.to.name}';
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
    IdeaKind.promotion => 'Piyoda ${pieceName(idea.piece!)}ga aylanadi.',
    IdeaKind.winsPiece => _capitalize(
      '${target(targets.first)} tekinga oladi.',
    ),
    IdeaKind.goodTrade =>
      'Foydali almashuv: ${target(targets.first)} oladi, foyda taxminan '
          '${_materialText(idea.material)}.',
    IdeaKind.removeAttacker => () {
      final saved = [
        own(targets[1]),
        for (final role in targets.skip(2)) own(role).replaceFirst("o'z ", ''),
      ].join(' va ');
      return "Hujumchini yo'qotadi: ${target(targets.first)} olib, $saved "
          'qutqaradi.';
    }(),
    IdeaKind.discovered =>
      "Yo'l ochildi: endi orqadagi ${pieceName(idea.piece!)} "
          '${toward(targets.first)} hujum qiladi.',
    IdeaKind.mateThreat => 'Tahdid: keyingi yurishda mat (${move()}).',
    IdeaKind.threat =>
      "Tahdid: keyingi yurishda ${move()} ga o'tib kisht beradi va "
          '${target(targets.first)} yutadi.',
    IdeaKind.attack => _capitalize('${toward(targets.first)} hujum qiladi.'),
    IdeaKind.pin =>
      "${_capitalize(target(targets.first))} bog'laydi: u yursa, orqasidagi "
          '${pieceName(targets.last)} ochilib qoladi.',
    IdeaKind.recapture =>
      'Zarbaga javob qaytaradi: ${target(targets.first)} oladi.',
    IdeaKind.escape => 'Zarba ostidagi ${own(targets.first)} qutqaradi.',
    IdeaKind.defend => _capitalize('${own(targets.first)} himoya qiladi.'),
    IdeaKind.castle =>
      "Shohni xavfsizroq joyga oladi va ruxni o'yinga kiritadi.",
    IdeaKind.evadeCheck => 'Kishtdan himoyalanadi.',
    IdeaKind.develop =>
      "${_capitalize(pieceName(idea.piece!))}ni o'yinga kiritadi.",
    IdeaKind.center => "Markazni egallaydi va donalarga yo'l ochadi.",
  };
}

/// Pozitsiyada kim ustun, [side] nuqtayi nazaridan.
String advantageText(Score score, Side side) {
  final win = winPercent(score, side);
  if (win >= 85) return 'Siz yutyapsiz';
  if (win >= 60) return 'Ustunlik sizda';
  if (win > 40) return 'Kuchlar teng';
  if (win > 15) return 'Ustunlik raqibda';
  return 'Raqib yutyapti';
}
