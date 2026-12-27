import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'chain.dart';
import 'engine.dart';
import 'evaluation.dart';
import 'game_replay.dart';
import 'insights.dart';
import 'material.dart';
import 'move_ideas.dart';
import 'move_review.dart';
import 'position_factors.dart';

/// Xato nega mumkin bo'ldi: doskadan ko'rinadigan aniq sabab.
enum CauseKind {
  /// Raqib oxirgi yurishi bilan hujum qilgan edi, javob berilmadi.
  ignoredAttack,

  /// Hujum ancha oldin ham bor edi.
  oldAttack,

  /// Raqib mat bilan tahdid qilib turgan edi.
  ignoredMate,

  /// Vilka tahdidi yurishdan oldin ham bor edi.
  ignoredFork,

  /// Yurgan dona boshqa donani himoya qilib turgan edi.
  leftDefence,

  /// Yurgan dona hujum yo'lini to'sib turgan edi.
  openedLine,

  /// Dona raqib uradigan katakka qo'yildi.
  steppedIntoAttack,
}

class MoveCause {
  const MoveCause(
    this.kind, {
    this.victim,
    this.square,
    this.attacker,
    this.defended = false,
  });

  final CauseKind kind;

  /// Zarar ko'rgan dona va u turgan katak.
  final Role? victim;
  final Square? square;

  /// Hujum qilgan, vilka qo'ygan yoki mat qiladigan raqib donasi.
  final Role? attacker;

  /// [CauseKind.steppedIntoAttack]: himoyasi bor, lekin u yetarli emas.
  final bool defended;
}

/// Ko'rsatkich farqi: haqiqatda nechta, solishtirilayotgan holatda nechta.
typedef FactorGap = ({Factor factor, int now, int other});

/// Shu yurish o'rniga ikkinchi eng yaxshi yurish qilinsa, nima bo'lardi.
class Alternative {
  const Alternative(this.move, {this.mateIn, this.material = 0});

  final Move move;

  /// Raqib shuncha yurishda mat qilardi.
  final int? mateIn;

  /// Eng yaxshi yurishga nisbatan yo'qotiladigan material, piyoda = 1.
  final int material;
}

/// Yurish izohining tildan mustaqil dalillari.
///
/// Dvijok bahosi "qancha" ekanini aytadi, bu esa "nega" va "keyin nima
/// bo'ladi" degan savollarga javob beradi. Faqat doskadan yoki variantdan aniq
/// ko'rinadigan narsa aytiladi: topilmasa maydon bo'sh qoladi, umumiy gap
/// bilan to'ldirilmaydi.
class MoveStory {
  const MoveStory({
    this.cause,
    this.insights = const [],
    this.chain = const Chain(),
    this.consequence = const [],
    this.chance = const [],
    this.gained,
    this.alternative,
  });

  final MoveCause? cause;

  /// Xatoning odam aytadigan sabablari, muhimi birinchi.
  final List<Insight> insights;

  /// Xatoning oqibati va yechimi.
  final Chain chain;

  /// Xatodan keyin raqib foydani qanday oladi: natija ko'ringuncha.
  final List<StoryMove> consequence;

  /// Boy berilgan imkoniyat: eng yaxshi yurish foydani qanday berardi.
  final List<StoryMove> chance;

  /// Yaxshi yurish nimani yaxshiladi. [FactorGap.other] yurishdan oldingisi.
  final FactorGap? gained;

  final Alternative? alternative;
}

/// Natijasi bundan uzoqda bo'lgan variantni boshlovchi kuzata olmaydi.
const _maxPlies = 5;

/// Shundan kam farq (to'liq ustunlik ulushi) ko'zga tashlanmaydi.
const _clearGap = 0.2;

/// Yutish ehtimoli bundan kam bo'lsa, o'yin amalda yutqazilgan.
const _hopeless = 10.0;

/// Bundan uzoq mat boshlovchi uchun mavhum.
const _visibleMate = 5;

/// [steps] dagi [ply]-yurishning hikoyasi.
///
/// [before] va [after] shu yurishdan oldingi va keyingi dvijok natijalari,
/// [ideas] yurishning o'z maqsadlari ([findIdeas]).
MoveStory tellMove({
  required List<GameStep> steps,
  required int ply,
  required MoveReview review,
  required List<EngineLine> before,
  required List<EngineLine> after,
  List<MoveIdea> ideas = const [],
}) {
  final previous = steps[ply - 1].position;
  final current = steps[ply].position;
  final played = previous.normalizeMove(steps[ply].move!);
  if (current.isGameOver) return const MoveStory();
  final mover = previous.turn;

  if (review.reason case final reason? when review.glyph.isError) {
    final missedChance =
        reason.kind == ReasonKind.materialMissed ||
        reason.kind == ReasonKind.mateMissed;
    final cause = _cause(steps, ply, played, reason, review.replyMove);
    final insights = findInsights(
      steps: steps,
      ply: ply,
      review: review,
      hasCause: cause != null,
      before: before.first,
      after: after.first,
    );
    return MoveStory(
      cause: cause,
      insights: insights,
      chain: findChain(
        steps: steps,
        ply: ply,
        review: review,
        before: before.first,
        after: after.first,
        insights: insights,
      ),
      consequence: switch (reason.kind) {
        ReasonKind.mateAllowed ||
        ReasonKind.pieceLost ||
        ReasonKind.fork ||
        ReasonKind.materialLost => _untilSettled(
          current,
          after.first,
          mover.opposite,
        ),
        _ => const [],
      },
      chance: missedChance
          ? _untilSettled(previous, before.first, mover)
          : const [],
    );
  }
  // Qaytarib olmasa yutqazishini aytib o'tirish shart emas.
  final obvious = ideas.any(
    (i) => i.kind == IdeaKind.recapture || i.kind == IdeaKind.onlyMove,
  );
  return MoveStory(
    gained: ideas.isEmpty && review.glyph != MoveGlyph.book
        ? _gap(PositionFactors.of(current), PositionFactors.of(previous), mover)
        : null,
    alternative: review.isBest && review.glyph != MoveGlyph.book && !obvious
        ? _alternative(previous, before, mover)
        : null,
  );
}

MoveCause? _cause(
  List<GameStep> steps,
  int ply,
  Move played,
  MoveReason reason,
  Move? reply,
) {
  final previous = steps[ply - 1].position;
  final current = steps[ply].position;
  final mover = previous.turn;
  if (reply is! NormalMove || played is! NormalMove) return null;
  final attacker = current.board.roleAt(reply.from);
  // Kishtga majburiy javob "e'tiborsiz qoldirish" emas.
  final threatened = opponentToMove(previous);

  switch (reason.kind) {
    case ReasonKind.mateAllowed:
      final mates =
          reason.mateIn == 1 &&
          threatened != null &&
          threatened.isLegal(reply) &&
          threatened.playUnchecked(reply).isCheckmate;
      return mates
          ? MoveCause(CauseKind.ignoredMate, attacker: attacker)
          : null;

    case ReasonKind.fork:
      final forked =
          threatened != null &&
          threatened.isLegal(reply) &&
          findIdeas(threatened, reply).any((i) => i.kind == IdeaKind.fork);
      return forked
          ? MoveCause(
              CauseKind.ignoredFork,
              attacker: attacker,
              square: reply.to,
            )
          : null;

    case ReasonKind.pieceLost:
      final square = reason.square!;
      final victim = reason.pieces.first;
      if (square == played.to) {
        // Olib, qaytarib olinish alohida holat: "zarba ostiga qo'ydi" emas.
        if (previous.board.pieceAt(square) != null) return null;
        // Almashuvning o'zi teng: zarar undan keyin keladi, sabab bu emas.
        if (exchangeGain(current, square) == 0) return null;
        return MoveCause(
          CauseKind.steppedIntoAttack,
          victim: victim,
          square: square,
          attacker: attacker,
          // Bog'langan himoyachi himoya emas.
          defended: exchangeGain(current, square) < pieceValue(victim),
        );
      }
      MoveCause because(CauseKind kind) =>
          MoveCause(kind, victim: victim, square: square, attacker: attacker);
      if (threatened != null &&
          exchangeGain(threatened, square) > 0 &&
          threatened.board.attacksTo(square, threatened.turn).has(reply.from)) {
        // Raqibning oxirgi yurishidan oldin ham olsa bo'larmidi?
        final earlier = ply >= 2 ? steps[ply - 2].position : null;
        final isNew =
            earlier != null &&
            // Kisht paytida hujum bor bo'lsa ham olib bo'lmasdi.
            !earlier.isCheck &&
            !earlier.board.attacksTo(square, mover.opposite).has(reply.from) &&
            earlier.board.pieceAt(square) == previous.board.pieceAt(square) &&
            exchangeGain(earlier, square) == 0;
        return because(isNew ? CauseKind.ignoredAttack : CauseKind.oldAttack);
      }
      if (exchangeGain(current, square) == 0) return null;
      if (between(reply.from, square).has(played.from)) {
        return because(CauseKind.openedLine);
      }
      if (previous.board.attacksTo(square, mover).has(played.from) &&
          !current.board.attacksTo(square, mover).has(played.to)) {
        return because(CauseKind.leftDefence);
      }
      return null;

    default:
      return null;
  }
}

/// [line] ning [side] material yutguncha yoki mat qilguncha bo'lgan qismi.
/// Natija juda uzoqda yoki umuman bo'lmasa bo'sh.
List<StoryMove> _untilSettled(Position start, EngineLine line, Side side) {
  final outcome = lineOutcome(start, line.pv, side);
  final base = materialBalance(start, side);
  final moves = <StoryMove>[];
  final balances = <int>[];
  var position = start;
  for (final uci in line.pv.take(_maxPlies + 1)) {
    final parsed = Move.parse(uci);
    if (parsed == null || !position.isLegal(parsed)) break;
    final move = position.normalizeMove(parsed);
    moves.add((before: position, move: move));
    position = position.playUnchecked(move);
    balances.add(materialBalance(position, side) - base);
    if (position.isCheckmate) {
      return moves.length <= _maxPlies ? moves : const [];
    }
  }
  if (outcome <= 0) return const [];
  for (var i = 0; i + 1 < balances.length; i++) {
    // Keyingi yurish ham tinch: almashinuv tugagan.
    if (balances[i] == outcome && balances[i + 1] == outcome) {
      return moves.sublist(0, i + 1);
    }
  }
  return const [];
}

/// [better] da [side] uchun [worse] dagidan eng ko'p yaxshilangan ko'rsatkich.
/// Uning o'zida o'zgarmagan (faqat raqibniki o'zgargan) ko'rsatkich aytilmaydi.
FactorGap? _gap(PositionFactors better, PositionFactors worse, Side side) {
  FactorGap? found;
  var most = _clearGap;
  for (final factor in Factor.values) {
    if (factor == Factor.material) continue;
    final (high, low) = (better.lead(factor, side), worse.lead(factor, side));
    final (now, other) = (
      better.value(factor, side),
      worse.value(factor, side),
    );
    if (high == null || low == null || now == null || other == null) continue;
    final improves = factor.lowerIsBetter ? now < other : now > other;
    if (!improves || high - low < most) continue;
    most = high - low + 1e-9;
    found = (factor: factor, now: now, other: other);
  }
  return found;
}

Alternative? _alternative(
  Position position,
  List<EngineLine> before,
  Side mover,
) {
  if (before.length < 2 || before[1].pv.isEmpty) return null;
  final second = before[1];
  // Baribir yutqazilgan holatda "aks holda mat edi" degan gap ma'nosiz.
  if (winPercent(before.first.score, mover) < _hopeless) return null;
  final parsed = Move.parse(second.pv.first);
  if (parsed == null || !position.isLegal(parsed)) return null;
  final move = position.normalizeMove(parsed);
  if (second.score.isMateFor(mover.opposite)) {
    final mateIn = second.score.mate!.abs();
    return mateIn <= _visibleMate ? Alternative(move, mateIn: mateIn) : null;
  }
  final lost =
      lineOutcome(position, before.first.pv, mover) -
      lineOutcome(position, second.pv, mover);
  // Yutuqli variantda qisqa davom materialni yashirishi mumkin: baho ham
  // farqni tasdiqlashi kerak.
  final (best, other) = (before.first.score.cp, second.score.cp);
  if (lost < 2 || best == null || other == null) return null;
  final sign = mover == Side.white ? 1 : -1;
  final gap = (best - other) * sign;
  // Baho farqidan katta yo'qotish aytilmaydi.
  return gap >= 120
      ? Alternative(move, material: math.min(lost, (gap / 100).round()))
      : null;
}
