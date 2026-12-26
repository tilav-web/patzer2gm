import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'material.dart';

/// Yurish odam ko'ziga qanchalik tashlanadi: katta bo'lsa, ko'proq yuriladi.
/// Kuchi bunga kirmaydi.
///
/// Vaznlar turli kuchdagi uch o'yinchining ochiq o'yinlaridan topilgan.
/// Bitta odamnikini alohida hisoblash aniqlikni oshirmadi, shuning uchun ular
/// hamma uchun bir xil.
double moveAppeal(
  Position position,
  Move move, {
  Move? opponentMove,
  bool recaptures = false,
  Move? ownMove,
}) {
  final traits = _traits(
    position,
    move,
    opponentMove: opponentMove,
    recaptures: recaptures,
    ownMove: ownMove,
  );
  var sum = 0.0;
  for (final (i, trait) in traits.indexed) {
    sum += trait * _weights[i];
  }
  return sum;
}

const _weights = [
  0.67, // olingan dona
  1.76, // qaytarib olish
  0.88, // kisht
  1.48, // rokirovka
  0.68, // farzinga aylanish
  0.58, // hujumdagi donani qutqarish
  -1.48, // donani berib qo'yish
  0.27, // qimmat donani himoyalangan arzoniga almashish
  0.55, 0.02, -0.35, -0.26, -0.45, // ot, fil, rux, shoh, farzin
  0.44, // markazga
  0.06, // raqib shohiga yaqinlashish
  -0.40, // orqaga
  0.44, // oldingi yurishdagi donaning o'zi
  -0.41, // oldingi yurishni bekor qilish
  0.53, // qimmatroq donaga hujum
];

List<double> _traits(
  Position position,
  Move move, {
  Move? opponentMove,
  bool recaptures = false,
  Move? ownMove,
}) {
  final side = position.turn, them = side.opposite;
  final board = position.board;
  if (move is! NormalMove) return const [];
  final NormalMove(:from, :to, :promotion) = move;
  final role = board.roleAt(from)!;
  final castles = role == Role.king && board.sideAt(to) == side;
  final victim = castles ? null : board.roleAt(to);
  final value = pieceValue(role);
  final after = position.playUnchecked(move);
  bool guarded(Board board, Square square, Side by) =>
      board.attacksTo(square, by).isNotEmpty;
  int cheapest(Board board, Square square, Side by) =>
      board.attacksTo(square, by).squares.fold(99, (min, s) {
        final role = board.roleAt(s)!;
        return math.min(min, role == Role.king ? 50 : pieceValue(role));
      });
  bool hangs(Board board, Square square, int value) {
    final attacker = cheapest(board, square, them);
    return attacker < 99 && (!guarded(board, square, side) || attacker < value);
  }

  final landed = castles ? null : to;
  final givesAway =
      landed != null &&
      hangs(after.board, landed, value) &&
      value > _valueOf(victim);
  final saves = !castles && role != Role.king && hangs(board, from, value);
  final king = board.kingOf(them);
  double toKing(Square s) => king == null
      ? 0
      : math
            .max((s.file - king.file).abs(), (s.rank - king.rank).abs())
            .toDouble();
  double toCentre(Square s) =>
      math.max((s.file - 3.5).abs(), (s.rank - 3.5).abs());
  final forward = (to.rank - from.rank) * (side == Side.white ? 1 : -1);
  final attacked = landed == null
      ? 0.0
      : attacks(
          Piece(color: side, role: promotion ?? role),
          landed,
          after.board.occupied,
        ).intersect(after.board.bySide(them)).squares.fold(0.0, (sum, s) {
          final target = after.board.roleAt(s)!;
          return target == Role.king || pieceValue(target) <= value
              ? sum
              : sum + 1;
        });
  return [
    _valueOf(victim) / 3,
    recaptures && opponentMove?.to == to ? 1 : 0,
    after.isCheck ? 1 : 0,
    castles ? 1 : 0,
    promotion == Role.queen ? 1 : 0,
    saves ? value / 3 : 0,
    givesAway ? (value - _valueOf(victim)) / 3 : 0,
    victim != null && value > pieceValue(victim) && guarded(board, to, them)
        ? 1
        : 0,
    for (final r in Role.values.skip(1)) role == r && !castles ? 1 : 0,
    castles ? 0 : (toCentre(from) - toCentre(to)) / 2,
    castles ? 0 : (toKing(from) - toKing(to)) / 3,
    !castles && role != Role.pawn && forward < 0 ? 1 : 0,
    ownMove?.to == from ? 1 : 0,
    ownMove is NormalMove && ownMove.to == from && ownMove.from == to ? 1 : 0,
    attacked,
  ];
}

int _valueOf(Role? role) => role == null ? 0 : pieceValue(role);
