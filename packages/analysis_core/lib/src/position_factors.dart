import 'package:dartchess/dartchess.dart';

import 'material.dart';
import 'mistake_stats.dart';

/// Ustunlik nimalardan yig'iladi.
///
/// Bu dvijok bahosi emas: baho hisob-kitobdan keladi, bular esa uni
/// tushuntirishga yordam beradigan, ko'z bilan sanasa bo'ladigan narsalar.
enum Factor {
  /// Donalar qiymati.
  material(9),

  /// Nazoratdagi kataklar.
  territory(20),

  /// d4, e4, d5, e5 dan nechtasi nazoratda.
  center(4),

  /// Donalar xavfsiz bora oladigan kataklar.
  activity(25),

  /// Shoh atrofida raqib nazorat qiladigan kataklar. Kami yaxshi.
  kingDanger(4);

  const Factor(this._scale);

  /// Shuncha farq ustunlikni to'liq ko'rsatadi.
  final int _scale;

  bool get lowerIsBetter => this == kingDanger;
}

/// Har bir katakni kim nazorat qiladi: kim uni arzonroq dona bilan ursa,
/// o'sha, teng bo'lsa ko'proq dona bilan urgani. Hech kim urmaydigan katak
/// ustida turgan donaniki.
class BoardControl {
  const BoardControl._(this._white, this._black);

  factory BoardControl.of(Position position) {
    final board = position.board;
    var white = SquareSet.empty, black = SquareSet.empty;
    for (final square in Square.values) {
      final owner = switch (_strength(
        board,
        square,
        Side.white,
      ).compareTo(_strength(board, square, Side.black))) {
        > 0 => Side.white,
        < 0 => Side.black,
        _ =>
          board.attacksTo(square, Side.white).isEmpty
              ? board.sideAt(square)
              : null,
      };
      if (owner == Side.white) white = white.withSquare(square);
      if (owner == Side.black) black = black.withSquare(square);
    }
    return BoardControl._(white, black);
  }

  final SquareSet _white;
  final SquareSet _black;

  SquareSet operator [](Side side) => side == Side.white ? _white : _black;

  /// [before] da [side] niki bo'lib, endi raqibga o'tgan kataklar.
  SquareSet lostSince(BoardControl before, Side side) =>
      before[side].intersect(this[side.opposite]);

  /// Eng arzon hujumchi muhimroq, keyin ularning soni.
  static int _strength(Board board, Square square, Side side) {
    final attackers = board.attacksTo(square, side);
    if (attackers.isEmpty) return 0;
    var cheapest = 10;
    for (final from in attackers.squares) {
      final role = board.roleAt(from)!;
      final value = role == Role.king ? 10 : pieceValue(role);
      if (value < cheapest) cheapest = value;
    }
    return (11 - cheapest) * 20 + attackers.size;
  }
}

/// Bir pozitsiyadagi barcha ko'rsatkichlar.
class PositionFactors {
  PositionFactors._(this.control, this._values);

  factory PositionFactors.of(Position position) {
    final control = BoardControl.of(position);
    return PositionFactors._(control, {
      for (final factor in Factor.values)
        // Endshpilda shoh o'zi jangga chiqadi, bu sanoq adashtiradi.
        if (factor != Factor.kingDanger ||
            GamePhase.of(position) != GamePhase.endgame)
          factor: (
            _count(factor, position, control, Side.white),
            _count(factor, position, control, Side.black),
          ),
    });
  }

  final BoardControl control;
  final Map<Factor, (int white, int black)> _values;

  /// Bu pozitsiyada ma'noga ega ko'rsatkichlar.
  Iterable<Factor> get factors => _values.keys;

  int? value(Factor factor, Side side) => switch (_values[factor]) {
    (final white, final black) => side == Side.white ? white : black,
    null => null,
  };

  /// [side] qancha oldinda, sanoqda. Xavfda kami yaxshi, shuning uchun
  /// musbat son doim [side] foydasiga.
  int? margin(Factor factor, Side side) {
    final mine = value(factor, side), theirs = value(factor, side.opposite);
    if (mine == null || theirs == null) return null;
    return factor.lowerIsBetter ? theirs - mine : mine - theirs;
  }

  /// [side] ustunligi: -1 raqib foydasiga, 1 to'liq [side] foydasiga.
  double? lead(Factor factor, Side side) => switch (margin(factor, side)) {
    final margin? => (margin / factor._scale).clamp(-1.0, 1.0),
    null => null,
  };

  /// [before] dan beri [side] eng ko'p nimada yutqazdi. Material bundan
  /// mustasno, u alohida aytiladi. Sezilarli o'zgarish bo'lmasa `null`.
  Factor? biggestLoss(PositionFactors before, Side side) {
    Factor? worst;
    var most = _visibleLoss;
    for (final factor in Factor.values) {
      if (factor == Factor.material) continue;
      final (was, now) = (before.lead(factor, side), lead(factor, side));
      if (was == null || now == null) continue;
      if (was - now >= most) {
        worst = factor;
        most = was - now + 1e-9;
      }
    }
    return worst;
  }

  static const _visibleLoss = 0.25;

  static int _count(
    Factor factor,
    Position position,
    BoardControl control,
    Side side,
  ) {
    final board = position.board;
    switch (factor) {
      case Factor.material:
        return board
            .bySide(side)
            .squares
            .fold(0, (sum, s) => sum + pieceValue(board.roleAt(s)!));
      case Factor.territory:
        return control[side].size;
      case Factor.center:
        return control[side].intersect(SquareSet.center).size;
      case Factor.activity:
        var attacked = SquareSet.empty;
        for (final pawn in board.piecesOf(side.opposite, Role.pawn).squares) {
          attacked = attacked.union(pawnAttacks(side.opposite, pawn));
        }
        final closed = board.bySide(side).union(attacked);
        var moves = 0;
        for (final square in board.bySide(side).squares) {
          final piece = board.pieceAt(square)!;
          if (piece.role == Role.pawn || piece.role == Role.king) continue;
          moves += attacks(piece, square, board.occupied).diff(closed).size;
        }
        return moves;
      case Factor.kingDanger:
        final king = board.kingOf(side);
        if (king == null) return 0;
        return kingAttacks(king)
            .withSquare(king)
            .intersect(control[side.opposite])
            .size;
    }
  }
}
