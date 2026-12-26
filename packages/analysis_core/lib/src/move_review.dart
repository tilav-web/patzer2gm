import 'package:dartchess/dartchess.dart';

import 'engine.dart';
import 'evaluation.dart';
import 'game_replay.dart';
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
  });

  final ReasonKind kind;
  final int? mateIn;

  /// Yo'qotilgan yoki boy berilgan material, piyoda = 1.
  final int material;

  /// Olinadigan yoki vilkaga tushadigan donalar.
  final List<Role> pieces;

  /// [ReasonKind.pieceLost]: olinadigan dona turgan katak.
  final Square? square;

  /// [ReasonKind.materialMissed]: eng yaxshi yurish beradigan material. O'yinda
  /// ham biror narsa yutilgan bo'lsa `null`, unda farq [material] da.
  final int? available;
}

class MoveReview {
  const MoveReview({
    required this.glyph,
    required this.isBest,
    this.reason,
    this.lostPercent = 0,
    this.leadPercent = 0,
    this.bestMove,
    this.bestLine,
    this.replyMove,
    this.replyLine,
  });

  final MoveGlyph glyph;
  final bool isBest;

  /// Faqat xato yurishlar uchun.
  final MoveReason? reason;

  /// Yutish ehtimoli eng yaxshi yurishdagidan qancha kam, foiz punkti.
  final double lostPercent;

  /// Eng yaxshi yurish ikkinchi variantdan qancha ustun, foiz punkti.
  final double leadPercent;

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
MoveReview reviewMove({
  required GameStep previous,
  required GameStep current,
  required List<EngineLine> before,
  required List<EngineLine> after,
  MoveGlyph? opponentGlyph,
  bool inBook = false,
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

  final reason = glyph.isError
      ? _explainError(
          position: position,
          current: current,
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

  final playedOutcome = gained + lineOutcome(current.position, after.pv, mover);
  final bestOutcome = lineOutcome(position, before.pv, mover);
  if (playedOutcome <= -1 && playedOutcome < bestOutcome) {
    return _threat(current, after.pv, mover, material: -playedOutcome);
  }
  if (bestOutcome >= 1 && bestOutcome > playedOutcome) {
    return MoveReason(
      ReasonKind.materialMissed,
      material: bestOutcome - playedOutcome,
      available: playedOutcome > 0 || gained > 0 ? null : bestOutcome,
    );
  }
  return const MoveReason(ReasonKind.positional);
}

/// Raqibning birinchi javobi nima qiladi.
MoveReason _threat(
  GameStep current,
  List<String> pv,
  Side mover, {
  required int material,
}) {
  final position = current.position;
  final reply = pv.isEmpty ? null : Move.parse(pv.first);
  if (reply is NormalMove && position.isLegal(reply)) {
    final victim = position.board.pieceAt(reply.to);
    if (victim != null && victim.color == mover) {
      return MoveReason(
        ReasonKind.pieceLost,
        material: material,
        pieces: [victim.role],
        square: reply.to,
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
  return MoveReason(ReasonKind.materialLost, material: material);
}
