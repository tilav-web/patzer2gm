import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

int pieceValue(Role role) => switch (role) {
  Role.pawn => 1,
  Role.knight || Role.bishop => 3,
  Role.rook => 5,
  Role.queen => 9,
  Role.king => 0,
};

/// [side] materiali minus raqib materiali.
int materialBalance(Position position, Side side) {
  var total = 0;
  for (final (_, piece) in position.board.pieces) {
    total += pieceValue(piece.role) * (piece.color == side ? 1 : -1);
  }
  return total;
}

/// Yurishdan so'ng yutib olingan material (piyoda o'tishi ham).
int materialGain(Position before, Move move) {
  final side = before.turn;
  return materialBalance(before.playUnchecked(move), side) -
      materialBalance(before, side);
}

/// [square] dagi almashinuvda yuradigan tomon oladigan sof material.
int exchangeGain(Position position, Square square) {
  final target = position.board.pieceAt(square);
  if (target == null || target.color == position.turn) return 0;

  NormalMove? cheapest;
  var cheapestValue = 100;
  for (final from in position.board.attacksTo(square, position.turn).squares) {
    final role = position.board.roleAt(from)!;
    final value = role == Role.king ? 99 : pieceValue(role);
    if (value >= cheapestValue) continue;
    final promotes = role == Role.pawn && SquareSet.backranks.has(square);
    final move = NormalMove(
      from: from,
      to: square,
      promotion: promotes ? Role.queen : null,
    );
    if (position.isLegal(move)) {
      cheapest = move;
      cheapestValue = value;
    }
  }
  if (cheapest == null) return 0;
  final after = position.playUnchecked(cheapest);
  return math.max(0, pieceValue(target.role) - exchangeGain(after, square));
}

/// Yuradigan tomon bitta almashinuvda yutishi mumkin bo'lgan eng ko'p material.
int bestExchange(Position position) {
  var best = 0;
  for (final square in position.board.bySide(position.turn.opposite).squares) {
    best = math.max(best, exchangeGain(position, square));
  }
  return best;
}

/// [pv] davomida [side] uchun material o'zgarishi.
///
/// Almashinuv o'rtasida to'xtab qolmaslik uchun oxirgi "tinch" pozitsiya
/// olinadi: undan keyingi yurish material o'zgartirmaydi.
int lineOutcome(Position start, List<String> pv, Side side, {int plies = 10}) {
  final base = materialBalance(start, side);
  var position = start;
  var balance = base, outcome = 0;
  Square? last;
  for (final (i, uci) in pv.indexed) {
    final move = Move.parse(uci);
    if (move == null || !position.isLegal(move)) break;
    // Chegara almashuv o'rtasiga to'g'ri kelsa, u oxirigacha sanaladi.
    if (i >= plies && move.to != last) return balance - base;
    last = move.to;
    position = position.playUnchecked(move);
    final next = materialBalance(position, side);
    if (next == balance) outcome = balance - base;
    balance = next;
  }
  return position.isCheckmate ? balance - base : outcome;
}

/// UCI variantini raqamlangan SAN'ga o'tkazadi: `12. Nf3 d5 13. O-O`.
String sanLine(Position start, List<String> pv, {int plies = 5}) {
  final parts = <String>[];
  var position = start;
  for (final uci in pv.take(plies)) {
    final move = Move.parse(uci);
    if (move == null || !position.isLegal(move)) break;
    if (position.turn == Side.white) {
      parts.add('${position.fullmoves}.');
    } else if (parts.isEmpty) {
      parts.add('${position.fullmoves}...');
    }
    final (next, san) = position.makeSanUnchecked(move);
    parts.add(san);
    position = next;
  }
  return parts.join(' ');
}
