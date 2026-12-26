import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'engine.dart';
import 'evaluation.dart';
import 'game_analyzer.dart';
import 'game_replay.dart';
import 'move_ideas.dart';
import 'move_review.dart';

/// O'yin nima bilan tugadi.
enum CoachEnd { checkmate, stalemate, repetition, fiftyMoves, bareKings }

/// Foydalanuvchining kompyuter javob berishidan oldin tekshirilgan yurishi.
class CoachVerdict {
  CoachVerdict({
    required this.ply,
    required this.previous,
    required this.current,
    required this.before,
    required this.after,
    this.end,
  });

  /// Yurishning tartib raqami, [CoachGame.steps] bo'yicha.
  final int ply;
  final GameStep previous;
  final GameStep current;

  /// Yurishdan oldingi va keyingi pozitsiyalarning dvijok natijalari.
  final List<EngineLine> before;
  final List<EngineLine> after;

  /// Yurish o'yinni tugatgan bo'lsa.
  final CoachEnd? end;

  late final MoveReview review = reviewMove(
    previous: previous,
    current: current,
    before: before,
    after: after,
    explainAlways: true,
  );

  /// Xavf yo'q, faqat yutuqli yurish ko'rilmadi.
  bool get isChance => switch (review.reason?.kind) {
    _ when end != null => false,
    ReasonKind.mateMissed => true,
    ReasonKind.materialMissed => threats.isEmpty,
    _ => false,
  };

  /// Belgisi. Foiz deyarli o'zgarmasa ham dona yo'qotish xato bo'lib turadi.
  MoveGlyph get glyph =>
      isWarning && !_isError ? MoveGlyph.mistake : review.glyph;

  /// Yutib turib durangga yo'l qo'yildi.
  bool get throwsWin =>
      end != null && end != CoachEnd.checkmate && _isError && _lost >= 10;

  /// Kompyuter yurishdan oldin to'xtatib, ogohlantirishi kerakmi.
  ///
  /// Foizdan tashqari mat va dona yo'qotish ham qaraladi: yutqazayotgan
  /// tomonda foiz deyarli o'zgarmaydi, lekin farzin berib qo'yish baribir xato.
  late final bool isWarning = switch (review.reason) {
    _ when end != null => throwsWin,
    null => false,
    MoveReason(kind: ReasonKind.mateMissed, :final mateIn?) =>
      _isError && (mateIn <= _visibleMate || _lost >= 10),
    MoveReason(kind: ReasonKind.mateAllowed, :final mateIn?) =>
      !before.first.score.isMateFor(_side.opposite) &&
          (_isError || mateIn <= _visibleMate),
    final reason => _isError || _losesPiece(reason),
  };

  /// Xulosa chegaraga yaqin: aytishdan oldin uzoqroq tekshirgan ma'qul.
  late final bool isBorderline =
      isWarning &&
      end == null &&
      review.reason?.kind != ReasonKind.mateAllowed &&
      review.reason?.kind != ReasonKind.mateMissed &&
      (_isError ? _lost < 15 : _centipawnLoss < 400);

  /// Kompyuterning javobi nima qiladi. Sokin maqsadlar tahdid emas.
  late final List<MoveIdea> threats = switch (review.replyMove) {
    final reply? => [
      for (final idea in findIdeas(
        current.position,
        reply,
        recaptures: current.isCaptureAfter(previous),
      ))
        if (!idea.kind.isQuiet) idea,
    ],
    null => const [],
  };

  /// Bundan uzoq matni boshlovchi baribir ko'ra olmaydi.
  static const _visibleMate = 5;

  Side get _side => previous.position.turn;
  double get _lost => review.lostPercent;

  bool get _isError => switch (review.glyph) {
    MoveGlyph.miss || MoveGlyph.mistake || MoveGlyph.blunder => true,
    _ => false,
  };

  int get _centipawnLoss {
    final was = before.first.score.cp, now = after.first.score.cp;
    if (was == null || now == null) return 0;
    return _side == Side.white ? was - now : now - was;
  }

  /// Sababdagi material mutlaq: eng yaxshi yurishda ham ketadigan bo'lishi
  /// mumkin. Baho ham tushganigina haqiqiy yo'qotish.
  bool _losesPiece(MoveReason reason) =>
      switch (reason.kind) {
        ReasonKind.pieceLost ||
        ReasonKind.fork ||
        ReasonKind.materialLost => reason.material >= 3,
        _ => false,
      } &&
      _centipawnLoss >= 200;
}

/// Ustoz bilan o'yin: kompyuter to'liq kuchda o'ynaydi, lekin xatoni
/// jazolashdan oldin aytadi va yurishni qaytarishga ruxsat beradi.
///
/// Faqat qoidalar: dvijokni chaqirish va kutish ekran tomonda.
class CoachGame {
  CoachGame({required this.side, List<GameStep>? start})
    : steps = [
        ...start ?? const [GameStep(position: Chess.initial)],
      ],
      _started = (start?.length ?? 1) - 1;

  /// Foydalanuvchi tomoni.
  final Side side;

  /// Boshlang'ich va har bir yurishdan keyingi pozitsiya.
  final List<GameStep> steps;

  /// O'yin shu pozitsiyadan boshlangan, undan orqaga qaytib bo'lmaydi.
  final int _started;

  /// Ogohlantirilgan yurishlar, qaytarib olinganlari ham.
  final List<CoachVerdict> warnings = [];

  /// Ogohlantirishga qaramay qilingan yurishlar tartib raqami.
  final Set<int> insisted = {};

  /// Foydalanuvchi yuradigan pozitsiyalarda uning yutish ehtimoli.
  final Map<int, double> _chances = {};
  double? _chance;
  bool _declineTold = false;

  /// Shundan pasti "yomonlashdi", yuqorisi "kuchlar teng".
  static const _badChance = 30.0;
  static const _evenChance = 45.0;

  int get ply => steps.length - 1;
  int get startPly => _started;
  Position get position => steps.last.position;
  bool get isMyTurn => position.turn == side && end == null;

  /// Dvijokka beriladigan yurishlar: takrorlashni ham hisobga olsin.
  List<String> get moves => [for (final s in steps.skip(1)) s.move!.uci];
  String get initialFen => steps.first.position.fen;

  late CoachEnd? _end = _endOf(steps);
  CoachEnd? get end => _end;

  /// Mat qilgan tomon, durangda va tugamagan o'yinda `null`.
  Side? get winner => end == CoachEnd.checkmate ? position.turn.opposite : null;

  /// [move] ni hali o'ynamasdan, undan keyingi holat.
  ({GameStep step, CoachEnd? end}) preview(Move move) {
    final step = _step(move);
    return (step: step, end: _endOf([...steps, step]));
  }

  /// Foydalanuvchi yurishini baholaydi. [before] hozirgi pozitsiya natijasi,
  /// [after] yurishdan keyingisi. Yurish o'yinni tugatsa, [after] kerak emas.
  CoachVerdict judge(
    Move move, {
    required List<EngineLine> before,
    List<EngineLine>? after,
  }) {
    final (:step, :end) = preview(move);
    return CoachVerdict(
      ply: steps.length,
      previous: steps.last,
      current: step,
      before: before,
      after:
          finalLines(step.position) ??
          (end != null
              ? const [EngineLine(score: Score.cp(0), depth: 0, pv: [])]
              : after!),
      end: end,
    );
  }

  /// Ogohlantirilgan yurish mashq uchun eslab qolinadi, bir marta.
  void remember(CoachVerdict verdict) {
    final same = warnings.any(
      (w) =>
          w.ply == verdict.ply &&
          w.current.position.fen == verdict.current.position.fen,
    );
    if (!same) warnings.add(verdict);
  }

  /// Foydalanuvchi yurishini qabul qiladi.
  void accept(CoachVerdict verdict) {
    assert(verdict.ply == steps.length, 'Yurish boshqa pozitsiyaniki');
    final before = winPercent(verdict.before.first.score, side);
    _chances[ply] = before;
    if (before >= _evenChance) _declineTold = false;
    _chance = winPercent(verdict.after.first.score, side);
    if (verdict.isWarning) insisted.add(steps.length);
    _add(verdict.current);
  }

  /// Kompyuter yurishi.
  void reply(Move move) => _add(_step(move));

  /// [ply] yurishdan keyingi pozitsiyaga qaytadi.
  void takeBack(int ply) {
    if (ply < _started || ply >= this.ply) return;
    steps.length = ply + 1;
    _chances.removeWhere((p, _) => p >= ply);
    insisted.removeWhere((p) => p > ply);
    _chance = null;
    _end = _endOf(steps);
  }

  /// Foydalanuvchining oxirgi yurishidan oldingi joy. Bo'lmasa `null`.
  int? get lastTurn {
    for (var p = ply - 1; p >= _started; p--) {
      if (steps[p].position.turn == side) return p;
    }
    return null;
  }

  /// Ahvol katta xatosiz, asta yomonlashgan bo'lsa, kuchlar hali teng turgan
  /// joy. Har pasayishda bir marta aytiladi, shuning uchun [tellDecline].
  int? get declinedFrom {
    final chance = _chance;
    if (_declineTold || !isMyTurn || chance == null || chance >= _badChance) {
      return null;
    }
    int? even;
    for (final MapEntry(key: ply, value: chance) in _chances.entries) {
      if (chance >= _evenChance) even = math.max(ply, even ?? 0);
    }
    // Aytilganiga qaramay qilingan xato sekin yomonlashish emas.
    if (even == null || insisted.any((p) => p > even!)) return null;
    return even;
  }

  void tellDecline() => _declineTold = true;

  /// O'yin boshida har safar bir xil yurmasin: deyarli teng variantlardan
  /// bittasi tanlanadi. Keyin doim eng kuchlisi.
  Move? chooseReply(List<EngineLine> lines, math.Random random) {
    final best = lines.first.score.cp;
    final options = [
      for (final line in lines)
        if (line.pv.isNotEmpty)
          if (identical(line, lines.first) ||
              best != null &&
                  line.score.cp != null &&
                  (line.score.cp! - best).abs() <= _openingSpread)
            line,
    ];
    if (options.isEmpty) return null;
    final line = variesNow
        ? options[random.nextInt(options.length)]
        : options.first;
    return Move.parse(line.pv.first);
  }

  /// Hozir bir nechta variant so'rashga arziydimi.
  bool get variesNow => steps.length <= _openingPlies;

  static const _openingPlies = 8;
  static const _openingSpread = 25;

  GameStep _step(Move move) {
    final played = position.normalizeMove(move);
    final (next, san) = position.makeSan(played);
    return GameStep(
      position: next,
      move: played,
      san: san,
      mover: position.turn,
    );
  }

  void _add(GameStep step) {
    steps.add(step);
    _end = _endOf(steps);
  }

  static CoachEnd? _endOf(List<GameStep> steps) {
    final position = steps.last.position;
    if (position.isCheckmate) return CoachEnd.checkmate;
    if (position.isStalemate) return CoachEnd.stalemate;
    if (position.isInsufficientMaterial) return CoachEnd.bareKings;
    if (position.halfmoves >= 100) return CoachEnd.fiftyMoves;
    final key = bookKey(position);
    final seen = steps.where((s) => bookKey(s.position) == key).length;
    return seen >= 3 ? CoachEnd.repetition : null;
  }
}
