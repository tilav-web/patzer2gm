import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'chain.dart';
import 'engine.dart';
import 'evaluation.dart';
import 'game_replay.dart';
import 'insights.dart';
import 'material.dart';

/// Yurish bahosi.
///
/// `?!`, `?`, `??` chegaralari Lichess qoidalari bo'yicha, qolganlari
/// [reviewMove] dagi o'z qoidalarimiz.
enum MoveGlyph {
  brilliant('!!'),
  great('!'),
  best(''),
  excellent(''),
  good(''),
  interesting('!?'),
  book(''),
  inaccuracy('?!'),
  miss(''),
  mistake('?'),
  blunder('??');

  const MoveGlyph(this.symbol);

  /// Shaxmat yozuvidagi belgi; umumiy belgisi bo'lmasa bo'sh.
  final String symbol;

  bool get isError => switch (this) {
    inaccuracy || miss || mistake || blunder => true,
    _ => false,
  };
}

/// Debyut kitobidagi pozitsiya kaliti: yurishlar hisoblagichisiz FEN.
String bookKey(Position position) => position.fen.split(' ').take(4).join(' ');

enum ReasonKind {
  /// Raqib majburiy mat qila oladi.
  mateAllowed,

  /// Majburiy mat o'tkazib yuborildi.
  mateMissed,

  /// Raqib donani oladi.
  pieceLost,

  /// Raqib bir yurishda bir nechta donaga hujum qiladi.
  fork,

  /// Material boshqa yo'l bilan yo'qotiladi.
  materialLost,

  /// Material yutish mumkin edi.
  materialMissed,

  /// O'yin boshida donalarni chiqarish yoki rokirovka o'rniga boshqa yurish.
  slowDevelopment,

  /// Shoh yoki rux yurib, rokirovka qilib bo'lmaydigan bo'ldi.
  castlingLost,

  /// Teng almashuv, lekin undan raqib foyda ko'rdi.
  badTrade,

  /// Material o'zgarmaydi, pozitsiya yomonlashadi.
  positional,
}

/// Xato sababi, matndan mustaqil ko'rinishda.
class MoveReason {
  const MoveReason(
    this.kind, {
    this.mateIn,
    this.material = 0,
    this.pieces = const [],
    this.square,
    this.available,
    this.recaptured = false,
  });

  final ReasonKind kind;
  final int? mateIn;

  /// Yo'qotilgan yoki boy berilgan material, piyoda = 1.
  final int material;

  /// Olinadigan yoki vilkaga tushadigan donalar.
  final List<Role> pieces;

  /// [ReasonKind.pieceLost] va [ReasonKind.materialLost]: olinadigan dona
  /// turgan katak.
  final Square? square;

  /// [ReasonKind.materialMissed]: eng yaxshi yurish beradigan material. O'yinda
  /// ham biror narsa yutilgan bo'lsa `null`, unda farq [material] da.
  final int? available;

  /// [ReasonKind.pieceLost]: yurish dona olgan, raqib uni qaytarib oladi.
  final bool recaptured;

  /// Dona himoyalangan edi, lekin almashuv baribir zarar.
  bool get isDefended => material < pieceValue(pieces.first);
}

class MoveReview {
  const MoveReview({
    required this.glyph,
    required this.isBest,
    this.reason,
    this.lostPercent = 0,
    this.leadPercent = 0,
    this.winPercent = 50,
    this.bestMove,
    this.bestLine,
    this.replyMove,
    this.replyLine,
  });

  final MoveGlyph glyph;
  final bool isBest;

  /// Odatda faqat xato yurishlar uchun.
  final MoveReason? reason;

  /// Yutish ehtimoli eng yaxshi yurishdagidan qancha kam, foiz punkti.
  final double lostPercent;

  /// Eng yaxshi yurish ikkinchi variantdan qancha ustun, foiz punkti.
  final double leadPercent;

  /// Yurgan tomonning shu yurishdan keyingi yutish ehtimoli.
  final double winPercent;

  /// Dvijok tavsiya qilgan yurish va uning davomi (SAN).
  final Move? bestMove;
  final String? bestLine;

  /// O'ynalgan yurishga raqibning eng kuchli javobi va davomi (SAN).
  final Move? replyMove;
  final String? replyLine;

  /// Tavsiya etilgan yurishni ko'rsatishga arziydimi.
  bool get showsBetterMove =>
      !isBest && glyph != MoveGlyph.excellent && glyph != MoveGlyph.book;
}

/// Shundan kam yo'qotish (foiz punkti) "a'lo", ko'prog'i "yaxshi".
const _excellentLoss = 2.0;

/// Dona qurbon qilingan hisoblanadigan eng kam material.
const _sacrifice = 2;

/// [previous] dan [current] ga olib kelgan yurishni baholaydi.
///
/// [before] va [after] shu pozitsiyalarning dvijok natijalari. O'yin tugagan
/// pozitsiyada [after] bitta, davomsiz qatordan iborat. [opponentGlyph]
/// raqibning oldingi yurishi bahosi, [inBook] yurish debyut nazariyasida bormi.
/// [explainAlways] bo'lsa, xato hisoblanmagan yurishning ham sababi topiladi.
MoveReview reviewMove({
  required GameStep previous,
  required GameStep current,
  required List<EngineLine> before,
  required List<EngineLine> after,
  MoveGlyph? opponentGlyph,
  bool inBook = false,
  bool explainAlways = false,
}) {
  final position = previous.position;
  final mover = position.turn;
  final played = position.normalizeMove(current.move!);
  final best = before.first;
  final parsedBest = best.pv.isEmpty ? null : Move.parse(best.pv.first);
  final bestMove = parsedBest == null
      ? null
      : position.normalizeMove(parsedBest);
  final isBest = played == bestMove || current.position.isCheckmate;

  final gained = materialGain(position, played);
  final sacrificed = bestExchange(current.position) - gained;
  final winBefore = winPercent(best.score, mover);
  final winAfter = winPercent(after.first.score, mover);
  final alternative = before.length > 1
      ? winPercent(before[1].score, mover)
      : null;

  final judgment = isBest
      ? null
      : judgeMove(before: best.score, after: after.first.score, mover: mover);
  final severe = judgment == Judgment.mistake || judgment == Judgment.blunder;
  // Raqib xatosidan yoki majburiy matdan foydalanilmadi, lekin yurgan
  // tomonning o'zi yomon ahvolga tushmadi.
  final missed =
      severe &&
      winAfter >= 45 &&
      (best.score.isMateFor(mover) ||
          opponentGlyph == MoveGlyph.miss ||
          opponentGlyph == MoveGlyph.mistake ||
          opponentGlyph == MoveGlyph.blunder);

  final MoveGlyph glyph;
  if (inBook && !severe) {
    glyph = MoveGlyph.book;
  } else if (isBest) {
    glyph =
        _praise(
          previous: previous,
          played: played,
          sacrificed: sacrificed,
          winAfter: winAfter,
          winBefore: winBefore,
          alternative: alternative,
          isMate: current.position.isCheckmate,
        ) ??
        MoveGlyph.best;
  } else if (missed) {
    glyph = MoveGlyph.miss;
  } else {
    glyph = switch (judgment) {
      Judgment.blunder => MoveGlyph.blunder,
      Judgment.mistake => MoveGlyph.mistake,
      Judgment.inaccuracy => MoveGlyph.inaccuracy,
      null when sacrificed >= _sacrifice && winAfter >= 45 && winAfter < 95 =>
        MoveGlyph.interesting,
      null when winBefore - winAfter < _excellentLoss => MoveGlyph.excellent,
      null => MoveGlyph.good,
    };
  }

  final reason = glyph.isError || explainAlways && !isBest
      ? _explainError(
          position: position,
          current: current,
          played: played,
          bestMove: bestMove,
          before: best,
          after: after.first,
          gained: gained,
        )
      : null;

  return MoveReview(
    glyph: glyph,
    isBest: isBest,
    reason: reason,
    lostPercent: winBefore - winAfter,
    winPercent: winAfter,
    leadPercent: alternative == null ? 0 : winBefore - alternative,
    bestMove: bestMove,
    bestLine: best.pv.isEmpty ? null : sanLine(position, best.pv),
    replyMove: after.first.pv.isEmpty ? null : Move.parse(after.first.pv.first),
    replyLine: after.first.pv.isEmpty
        ? null
        : sanLine(current.position, after.first.pv),
  );
}

MoveGlyph? _praise({
  required GameStep previous,
  required Move played,
  required int sacrificed,
  required double winBefore,
  required double winAfter,
  required double? alternative,
  required bool isMate,
}) {
  // Tanlov deyarli bo'lmagan yoki mat bilan tugagan yurish alohida maqtalmaydi.
  if (alternative == null || isMate) return null;
  if (_legalMoveCount(previous.position) <= 2) return null;

  // Baribir yutuq bo'lgan pozitsiyadagi qurbonlik zarur emas.
  if (sacrificed >= _sacrifice && winAfter >= 50 && alternative < 90) {
    return MoveGlyph.brilliant;
  }
  final recaptures = previous.move?.to == played.to;
  final winsHangingPiece = exchangeGain(previous.position, played.to) >= 2;
  if (winBefore - alternative >= 15 &&
      !recaptures &&
      !winsHangingPiece &&
      !previous.position.isCheck) {
    return MoveGlyph.great;
  }
  return null;
}

int _legalMoveCount(Position position) =>
    position.legalMoves.values.fold(0, (sum, squares) => sum + squares.size);

MoveReason _explainError({
  required Position position,
  required GameStep current,
  required Move played,
  required Move? bestMove,
  required EngineLine before,
  required EngineLine after,
  required int gained,
}) {
  final mover = position.turn;
  if (after.score.isMateFor(mover.opposite)) {
    return MoveReason(ReasonKind.mateAllowed, mateIn: after.score.mate!.abs());
  }
  if (before.score.isMateFor(mover)) {
    return MoveReason(ReasonKind.mateMissed, mateIn: before.score.mate!.abs());
  }

  final playedOutcome =
      gained +
      lineOutcome(current.position, after.pv, mover, plies: _nearPlies);
  final bestOutcome = lineOutcome(
    position,
    before.pv,
    mover,
    plies: _nearPlies,
  );
  final real = _confirmedByScore(
    bestOutcome - playedOutcome,
    before.score,
    after.score,
    mover,
  );
  if (real && playedOutcome <= -1 && playedOutcome < bestOutcome) {
    // Yaqinda ketgan bitta piyoda katta yo'qotishni kam ko'rsatadi, variant
    // oxiri esa ba'zan oshirib yuboradi: bahoga ham qaraladi.
    final whole = gained + lineOutcome(current.position, after.pv, mover);
    final gap = switch ((before.score.cp, after.score.cp)) {
      (final a?, final b?) => ((a - b).abs() / 100).round(),
      _ => null,
    };
    final shown = gap != null && gap > 3 && whole <= -3
        ? math.max(-whole, -playedOutcome)
        : -playedOutcome;
    final reply = after.pv.isEmpty ? null : Move.parse(after.pv.first);
    final now = reply == null
        ? 0
        : exchangeGain(current.position, reply.to) - gained;
    return _threat(
      current,
      after.pv,
      mover,
      material: gap == null
          ? shown
          : math.max(now, math.min(shown, math.max(1, gap))),
      recaptured: gained > 0 && reply?.to == played.to,
    );
  }
  // "Bir piyoda yutsa bo'lardi" besh piyodalik yo'qotishni tushuntirmaydi.
  final missed = bestOutcome - playedOutcome;
  final explains = switch ((before.score.cp, after.score.cp)) {
    (final a?, final b?) => missed > 1 || (a - b).abs() <= 350,
    _ => true,
  };
  // Yo'lini ko'rsatib bo'lmaydigan mayda foyda "imkoniyat" emas. O'ynalgan
  // yurish shu donani olgan bo'lsa ham.
  final route = findGain(followLine(position, before.pv), mover);
  final shown = route == null || route.isLate
      ? bestOutcome >= 3
      : route.square != played.to || gained <= 0;
  if (real && explains && shown && bestOutcome >= 1 && missed > 0) {
    return MoveReason(
      ReasonKind.materialMissed,
      material: missed,
      available: playedOutcome > 0 || gained > 0 ? null : bestOutcome,
    );
  }
  return MoveReason(_quietError(position, current, played, bestMove, after));
}

/// Variantning uzoq oxirida tasodifan ketgan piyoda xato sababi emas: material
/// shuncha yurish ichida o'zgarsa, aytiladi.
const _nearPlies = 6;

/// Sanalgan material farqini baho ham ko'rsatyaptimi. Yutilgan narsa evaziga
/// boshqa narsa berilgan bo'lishi mumkin.
bool _confirmedByScore(int material, Score best, Score played, Side mover) {
  final (a, b) = (best.cp, played.cp);
  if (a == null || b == null) return true;
  final gap = (a - b) * (mover == Side.white ? 1 : -1);
  return gap >= 50 * math.min(material, 3);
}

/// Material o'zgarmagan xatoning doskadan ko'rinadigan sababi.
ReasonKind _quietError(
  Position position,
  GameStep current,
  Move played,
  Move? best,
  EngineLine after,
) {
  if (played is! NormalMove || best is! NormalMove) {
    return ReasonKind.positional;
  }
  final side = position.turn;
  SquareSet rights(Position p) => p.castles.castlingRights.intersect(
    SquareSet.fromRank(side == Side.white ? Rank.first : Rank.eighth),
  );
  final castled = position.board.sideAt(played.to) == side;
  if (!castled &&
      rights(position).isNotEmpty &&
      rights(current.position).isEmpty &&
      position.board.roleAt(best.from) != Role.king) {
    return ReasonKind.castlingLost;
  }
  final reply = after.pv.isEmpty ? null : Move.parse(after.pv.first);
  final victim = position.board.roleAt(played.to);
  if (!castled &&
      victim != null &&
      victim != Role.pawn &&
      reply?.to == played.to &&
      best.to != played.to &&
      pieceValue(victim) == exchangeGain(current.position, played.to)) {
    return ReasonKind.badTrade;
  }
  if (position.fullmoves <= 12 &&
      !position.isCheck &&
      victim == null &&
      position.board.pieceAt(best.to)?.color != side.opposite &&
      _develops(position, best) &&
      !_develops(position, played) &&
      !_takesCenter(position, played)) {
    return ReasonKind.slowDevelopment;
  }
  return ReasonKind.positional;
}

/// Ot yoki fil birinchi marta chiqadi yoki rokirovka qilinadi.
bool _develops(Position position, NormalMove move) {
  final side = position.turn;
  if (position.board.sideAt(move.to) == side) return true;
  final home = side == Side.white ? Rank.first : Rank.eighth;
  final role = position.board.roleAt(move.from);
  return (role == Role.knight || role == Role.bishop) &&
      move.from.rank == home &&
      move.to.rank != home;
}

/// Piyoda markazga chiqadi yoki markazdagi raqib piyodasiga hujum qiladi.
bool _takesCenter(Position position, NormalMove move) {
  final board = position.board;
  if (board.roleAt(move.from) != Role.pawn) return false;
  return SquareSet.center.has(move.to) ||
      pawnAttacks(position.turn, move.to)
          .intersect(SquareSet.center)
          .intersect(board.piecesOf(position.turn.opposite, Role.pawn))
          .isNotEmpty;
}

/// Raqibning birinchi javobi nima qiladi.
MoveReason _threat(
  GameStep current,
  List<String> pv,
  Side mover, {
  required int material,
  required bool recaptured,
}) {
  final position = current.position;
  final reply = pv.isEmpty ? null : Move.parse(pv.first);
  if (reply is NormalMove && position.isLegal(reply)) {
    final victim = position.board.pieceAt(reply.to);
    // Teng almashuv bilan boshlansa, zarar undan keyin keladi.
    if (victim != null &&
        victim.color == mover &&
        exchangeGain(position, reply.to) > 0) {
      return MoveReason(
        ReasonKind.pieceLost,
        material: material,
        pieces: [victim.role],
        square: reply.to,
        recaptured: recaptured,
      );
    }
    final next = position.playUnchecked(reply);
    final attacker = next.board.pieceAt(reply.to);
    if (attacker != null && attacker.role != Role.king) {
      final targets = [
        for (final square in attacks(
          attacker,
          reply.to,
          next.board.occupied,
        ).squares)
          if (next.board.pieceAt(square) case final piece?
              when piece.color == mover &&
                  (piece.role == Role.king ||
                      pieceValue(piece.role) > pieceValue(attacker.role)))
            piece.role,
      ];
      if (targets.length >= 2) {
        return MoveReason(ReasonKind.fork, material: material, pieces: targets);
      }
    }
  }
  final fallen = _fallen(position, pv, mover);
  return MoveReason(
    ReasonKind.materialLost,
    material: material,
    pieces: [?fallen?.role],
    square: fallen?.square,
  );
}

/// Variantda raqib foyda bilan oladigan birinchi dona, hozir turgan joyida.
({Role role, Square square})? _fallen(
  Position start,
  List<String> pv,
  Side side,
) {
  var position = start;
  for (final uci in pv.take(_nearPlies)) {
    final move = Move.parse(uci);
    if (move is! NormalMove || !position.isLegal(move)) return null;
    final victim = position.board.pieceAt(move.to);
    if (victim?.color == side &&
        exchangeGain(position, move.to) > 0 &&
        start.board.pieceAt(move.to) == victim) {
      return (role: victim!.role, square: move.to);
    }
    position = position.playUnchecked(move);
  }
  return null;
}
