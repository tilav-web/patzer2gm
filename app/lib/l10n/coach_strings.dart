import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';

/// Pozitsiyada kim ustun, foydalanuvchi nuqtayi nazaridan.
enum Advantage {
  winning,
  better,
  equal,
  worse,
  losing;

  factory Advantage.of(Score score, Side side) =>
      Advantage.ofPercent(winPercent(score, side));

  /// [percent] foydalanuvchining yutish ehtimoli.
  factory Advantage.ofPercent(double percent) => switch (percent) {
    >= 85 => winning,
    >= 60 => better,
    > 40 => equal,
    > 15 => worse,
    _ => losing,
  };
}

/// Yurishda nima bo'lgani, tildan mustaqil.
class MoveFacts {
  const MoveFacts._({
    required this.san,
    this.piece,
    this.to,
    this.captured,
    this.promotion,
    this.castlesShort,
    required this.isCheck,
    required this.isCheckmate,
  });

  factory MoveFacts.of(Position before, Move played) {
    final move = before.normalizeMove(played);
    final (after, san) = before.makeSanUnchecked(move);
    final from = move is NormalMove ? move.from : null;
    final piece = from == null ? null : before.board.roleAt(from);
    final target = before.board.pieceAt(move.to);
    final castles = target != null && target.color == before.turn;
    return MoveFacts._(
      san: san,
      piece: piece,
      to: move.to,
      captured: castles
          ? null
          : target?.role ??
                // Yo'l-yo'lakay olish: piyoda bo'sh katakka qiyshiq yuradi.
                (piece == Role.pawn && from!.file != move.to.file
                    ? Role.pawn
                    : null),
      promotion: move is NormalMove ? move.promotion : null,
      castlesShort: castles && from != null ? move.to > from : null,
      isCheck: after.isCheck,
      isCheckmate: after.isCheckmate,
    );
  }

  final String san;

  /// Doskaga qo'yilgan donada (crazyhouse) `null`.
  final Role? piece;
  final Square? to;
  final Role? captured;
  final Role? promotion;

  /// Rokirovka bo'lmasa `null`.
  final bool? castlesShort;
  final bool isCheck;
  final bool isCheckmate;
}

/// Vilka nishonlari: bir xil dona ikki marta aytilmasin. Hammasi bir xil
/// bo'lsa (ikkita rux), bittasi qoladi.
List<Role> distinctTargets(List<Role> targets) => targets.toSet().toList();

/// Boshlovchilar uchun oddiy tildagi izohlar. Har til o'z gapini o'zi tuzadi:
/// kelishik va sonlar hamma joyda har xil.
///
/// "Siz" doim ilova foydalanuvchisi, "raqib" uning raqibi. `mine` yurishni
/// foydalanuvchi qilganini bildiradi.
abstract class CoachStrings {
  const CoachStrings();

  String glyphTitle(MoveGlyph glyph);

  /// Belgining ma'nosi, belgilar izohi uchun.
  String glyphMeaning(MoveGlyph glyph);
  String advantage(Advantage advantage);

  /// `Ot f3 ga yurdi, kisht`.
  String move(MoveFacts facts);

  /// Hali qilinmagan yurish, tavsiya sifatida: `Ot f3 ga, kisht`.
  String suggestion(MoveFacts facts);

  /// Mashqda yuradigan dona haqida maslahat.
  String pieceHint(Role role);

  /// Xato turi, statistika uchun: `Himoyasiz qolgan dona`.
  String mistakeKind(ReasonKind kind);

  /// Shu xatoni kamaytirish uchun nima qilish kerak.
  String mistakeAdvice(ReasonKind kind);

  /// Yurish maqsadi.
  ///
  /// [mine] `null` bo'lsa, gap chetdagi tomoshabinga aytiladi.
  String idea(MoveIdea idea, {required bool? mine});

  /// Oddiy izoh: nima bo'lgani.
  ///
  /// [cause] alohida aytiladigan bo'lsa, izoh sababni o'zicha taxmin qilmaydi.
  /// Material o'zgarmagan xatoda umumiy gap o'rniga [insight] aytiladi.
  String explanation(
    MoveReview review,
    GameStep step, {
    required bool mine,
    MoveCause? cause,
    Insight? insight,
    Chain chain = const Chain(),
  });

  /// Xatodan keyin nima ketadi.
  String loss(LineGain gain, {required bool mine});

  /// Eng yaxshi yurish nima yutardi.
  String missedGain(LineGain gain, {required bool mine});

  /// Eng yaxshi yurish xato oqibatini qanday to'xtatardi.
  String help(Help help, {required bool mine});

  /// Foyda qanday yo'l bilan olinadi, miqdorini aytmasdan.
  String route(LineGain gain);

  /// Izoh zanjirining gaplari, bo'sh bo'lishi mumkin. Material miqdori
  /// allaqachon aytilgan bo'lsa ([counted]), u takrorlanmaydi.
  List<String> chainTexts(
    Chain chain, {
    required bool mine,
    bool counted = false,
  }) => [
    if (chain.loss ?? chain.chance case final gain?)
      if (counted && gain.role == null) ...[
        if (gain.path.isNotEmpty) route(gain),
      ] else if (chain.loss == null)
        missedGain(gain, mine: mine)
      else
        loss(gain, mine: mine),
    if (chain.help case final found?) help(found, mine: mine),
  ];

  /// Xatoning odam ustoz aytadigan sababi.
  String insight(Insight insight, {required bool mine});

  /// Xato nega mumkin bo'ldi. [mine] xatoni foydalanuvchi qilganini bildiradi.
  String cause(MoveCause cause, {required bool mine});

  /// Yaxshi yurish nimani yaxshiladi.
  String gainedFactor(FactorGap gap, {required bool mine});

  /// Boshqa yurish nimaga olib kelardi. [other] o'sha yurish.
  String alternative(
    Alternative alternative,
    MoveFacts other, {
    required bool mine,
  });

  /// Ustoz o'z yurishining maqsadini aytadi.
  String myIdea(MoveIdea idea) => this.idea(idea, mine: false);

  /// Ustoz tanbehi: "men" kompyuter, "siz" foydalanuvchi. To'g'ri yurishni
  /// aytib qo'ymaydi, faqat nima bo'lishini aytadi.
  String warning(CoachVerdict verdict);

  /// Xato davomining oxiri: nima boy berildi. Material yo'qolmagan bo'lsa,
  /// [loss] eng ko'p yomonlashgan ko'rsatkich.
  String punishmentResult(Punishment punishment, Factor? loss);

  /// Doskada ko'rsatilgan variantning oxiri. [mine] foydalanuvchi zarar
  /// ko'rganini, [isBetter] ikkinchi tomon oldinda ekanini bildiradi.
  String lineResult(
    Punishment line, {
    required bool mine,
    required bool isBetter,
  });

  String quote(String text) => '"$text"';

  /// `"Ot d5 ga": otingizga hujum qiladi.` O'z ichida ikki nuqtasi bor g'oya
  /// alohida gap bo'ladi.
  String moveWithIdea(Insight insight, {required bool byMe}) {
    final move = quote(suggestMove(insight.at!, insight.move!));
    final text = idea(insight.idea!, mine: byMe);
    return text.contains(':')
        ? '$move. $text'
        : '$move: ${text[0].toLowerCase()}${text.substring(1)}';
  }

  String describeMove(Position before, Move played) =>
      move(MoveFacts.of(before, played));

  String suggestMove(Position before, Move move) =>
      suggestion(MoveFacts.of(before, move));
}
