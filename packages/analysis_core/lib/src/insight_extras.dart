part of 'insights.dart';

/// Nishon boshqa hujumchilar bilan birga olinadimi yoki o'zi qimmatmi.
typedef _Aim = ({Square square, Role role, Role? helper, Square from});

/// Aniq zarba ham, tuzilish farqi ham topilmaganda aytiladigan sabablar.
extension _Extras on _InsightFinder {
  Iterable<Insight> extras(MoveReview review) sync* {
    if (review.reason?.kind == ReasonKind.mateAllowed) {
      if (_mateWasNear(review) case final mate?) yield mate;
      return;
    }
    switch (review.reason?.kind) {
      case ReasonKind.positional ||
          ReasonKind.badTrade ||
          ReasonKind.slowDevelopment ||
          ReasonKind.castlingLost:
        break;
      default:
        return;
    }
    final small = review.lostPercent < _smallLoss;
    if (_chased() case final chased?) yield chased;
    if (_preparesCentre() case final centre?) yield centre;
    if (_pressure() case final pressure?) yield pressure;
    if (_protects() case final protects?) yield protects;
    if (_tempoCheck() case final check?) yield check;
    if (_pressured() case final pressured?) yield pressured;
    if (_bishopShut() case final shut?) yield shut;
    if (small) {
      if (_bishopTaken() case final taken?) yield taken;
    }
    if (_betterPlan(small: small) case final plan?) yield plan;
  }

  /// `Nh5`, keyin `g4`: ot yana yurishga majbur.
  Insight? _chased() {
    if (_castles(previous, played) || best.to == played.to) return null;
    final role = current.board.roleAt(played.to)!;
    if (role == Role.pawn || role == Role.king) return null;
    for (var i = 0; i + 1 < replies.length && i < 7; i += 2) {
      final (:before, :move) = replies[i];
      if (move is! NormalMove || move.to == played.to) return null;
      if (before.board.pieceAt(played.to) != current.board.pieceAt(played.to)) {
        return null;
      }
      final next = before.playUnchecked(move);
      final kicker = next.board.pieceAt(move.to);
      final away = replies[i + 1].move;
      if (kicker != null &&
          kicker.role != Role.king &&
          pieceValue(kicker.role) < pieceValue(role) &&
          attacks(kicker, move.to, next.board.occupied).has(played.to) &&
          !next.isCheck &&
          _worksNow(move) &&
          away is NormalMove &&
          away.from == played.to &&
          !_InsightFinder._captures(replies[i + 1].before, away)) {
        return Insight(
          InsightKind.chased,
          at: before,
          move: move,
          piece: role,
          square: played.to,
          squares: [played.to],
          arrows: [(move.from, move.to)],
        );
      }
      if (away is NormalMove && away.from == played.to) return null;
    }
    return null;
  }

  /// Haydash hozir ham mumkin va hech narsa boy bermaydi.
  bool _worksNow(NormalMove kick) =>
      current.isLegal(kick) && bestExchange(current.playUnchecked(kick)) == 0;

  /// `c3`, keyin `d4`.
  Insight? _preparesCentre() {
    if (previous.fullmoves > 15 || bestLine.length < 3) return null;
    if (_castles(previous, best)) return null;
    final (:before, :move) = bestLine[2];
    if (move is! NormalMove ||
        !SquareSet.center.has(move.to) ||
        before.board.roleAt(move.from) != Role.pawn ||
        _InsightFinder._captures(before, move) ||
        move.from.file != move.to.file) {
      return null;
    }
    bool covers(Position position, Square from) => attacks(
      position.board.pieceAt(from)!,
      from,
      position.board.occupied,
    ).has(move.to);
    if (!covers(better, best.to) ||
        covers(previous, best.from) ||
        _castles(previous, played) ||
        covers(current, played.to)) {
      return null;
    }
    return Insight(
      InsightKind.preparesCentre,
      at: before,
      move: move,
      first: bestLine.first,
      square: move.to,
      arrows: [(best.from, best.to), (move.from, move.to)],
    );
  }

  static bool _castles(Position position, NormalMove move) =>
      position.board.sideAt(move.to) == position.turn;

  /// Yurgan dona (rokirovkada rux) qayerdan qayerga o'tdi.
  static (Square, Square) _mover(Position before, NormalMove move) {
    if (!_castles(before, move)) return (move.from, move.to);
    final file = move.to > move.from ? File.f : File.d;
    return (move.to, Square.fromCoords(file, move.to.rank));
  }

  /// Yurgan dona qaysi raqib donasini yangi nishonga oladi. Faqat variantda
  /// shu nishon olinsa yoki qochsa: aks holda bu tasodifiy qarash.
  _Aim? _aim(Position before, NormalMove move, List<StoryMove> line) {
    final side = before.turn;
    final (from, to) = _mover(before, move);
    final after = before.playUnchecked(move);
    final piece = after.board.pieceAt(to);
    if (piece == null || piece.role == Role.king || piece.color != side) {
      return null;
    }
    if (exchangeGain(after, to) > 0) return null;
    final board = after.board;
    // O'z ruxi yoki fili orqasidan ham hujum qiladi: ruxlar juftligi.
    SquareSet seen(Board on, Piece who, Square at) {
      final direct = attacks(who, at, on.occupied);
      final front = direct
          .intersect(on.bySide(side))
          .squares
          .where((s) => _sameLine(who.role, on.roleAt(s)!, at, s));
      return front.fold(
        direct,
        (all, s) => all.union(attacks(who, at, on.occupied.withoutSquare(s))),
      );
    }

    final old = seen(before.board, before.board.pieceAt(from)!, from);
    _Aim? found;
    for (final target in seen(
      board,
      piece,
      to,
    ).intersect(board.bySide(side.opposite)).squares) {
      final role = board.roleAt(target)!;
      if (role == Role.king || old.has(target)) continue;
      final others = board.attacksTo(target, side).withoutSquare(to);
      final guards = board.attacksTo(target, side.opposite).size;
      final many = others.isNotEmpty && others.size + 1 >= guards;
      final dear =
          role != Role.pawn &&
          (pieceValue(role) >= pieceValue(piece.role) || guards == 0) &&
          !board.attacksTo(to, side.opposite).has(target);
      if (!many && !dear) continue;
      final matters = line.skip(1).take(7).any((s) {
        final step = s.move;
        return step is NormalMove &&
            (s.before.turn == side && step.to == target ||
                s.before.turn != side && step.from == target);
      });
      if (!matters) continue;
      if (found != null && pieceValue(role) <= pieceValue(found.role)) continue;
      found = (
        square: target,
        role: role,
        helper: many ? board.roleAt(others.first!) : null,
        from: to,
      );
    }
    return found;
  }

  static bool _sameLine(Role back, Role front, Square from, Square to) {
    final straight = from.file == to.file || from.rank == to.rank;
    bool goes(Role role) => switch (role) {
      Role.queen => true,
      Role.rook => straight,
      Role.bishop => !straight,
      _ => false,
    };
    return goes(back) && goes(front);
  }

  Insight? _pressure() {
    final aim = _aim(previous, best, bestLine);
    if (aim == null) return null;
    final full = [(before: previous, move: played as Move), ...replies];
    if (_aim(previous, played, full)?.square == aim.square) return null;
    return Insight(
      InsightKind.pressure,
      at: previous,
      move: best,
      piece: aim.role,
      behind: aim.helper,
      square: aim.square,
      arrows: [(best.from, best.to), (aim.from, aim.square)],
    );
  }

  Insight? _pressured() {
    if (replies.isEmpty) return null;
    final reply = replies.first.move;
    if (reply is! NormalMove || _InsightFinder._captures(current, reply)) {
      return null;
    }
    final aim = _aim(current, reply, replies);
    if (aim == null) return null;
    return Insight(
      InsightKind.pressured,
      at: current,
      move: reply,
      piece: aim.role,
      behind: aim.helper,
      square: aim.square,
      arrows: [(reply.from, reply.to), (aim.from, aim.square)],
    );
  }

  /// Eng yaxshi yurish zaif nuqtani himoya qilardi.
  Insight? _protects() {
    if (_castles(previous, best)) return null;
    final enemy = mover.opposite;
    final piece = better.board.pieceAt(best.to)!;
    if (piece.role == Role.king || exchangeGain(better, best.to) > 0) {
      return null;
    }
    for (final square in attacks(
      piece,
      best.to,
      better.board.occupied,
    ).intersect(better.board.bySide(mover)).squares) {
      final role = better.board.roleAt(square)!;
      if (role == Role.king ||
          current.board.pieceAt(square) != better.board.pieceAt(square) ||
          previous.board.attacksTo(square, mover).has(best.from)) {
        continue;
      }
      final guards = current.board.attacksTo(square, mover);
      final attackers = current.board.attacksTo(square, enemy);
      if (attackers.isEmpty || attackers.size < guards.size) continue;
      if (better.board.attacksTo(square, mover).size <= guards.size) continue;
      final falls = replies
          .take(8)
          .any((s) => s.before.turn == enemy && s.move.to == square);
      final onlyKing =
          guards == SquareSet.fromSquare(current.board.kingOf(mover)!);
      if (!falls && !onlyKing) continue;
      return Insight(
        InsightKind.protects,
        at: previous,
        move: best,
        piece: role,
        behind: current.board.roleAt(attackers.first!),
        square: square,
        squares: [square],
        arrows: [(best.from, best.to)],
      );
    }
    return null;
  }

  Insight? _tempoCheck() {
    if (replies.isEmpty) return null;
    final reply = replies.first.move;
    if (reply is! NormalMove || _InsightFinder._captures(current, reply)) {
      return null;
    }
    if (!current.playUnchecked(reply).isCheck) return null;
    if (better.isCheck) return null;
    if (better.isLegal(reply)) {
      final next = better.playUnchecked(reply);
      if (next.isCheck && exchangeGain(next, reply.to) == 0) return null;
    }
    return Insight(
      InsightKind.tempoCheck,
      at: current,
      move: reply,
      first: bestLine.first,
      squares: [current.board.kingOf(mover)!],
      arrows: [(reply.from, reply.to)],
    );
  }

  Insight? _bishopShut() {
    if (replies.isEmpty) return null;
    final reply = replies.first.move;
    if (reply is! NormalMove ||
        current.board.roleAt(reply.from) != Role.pawn ||
        reply.from.file != reply.to.file) {
      return null;
    }
    final next = current.playUnchecked(reply);
    if (exchangeGain(next, reply.to) > 0) return null;
    for (final bishop in current.board.piecesOf(mover, Role.bishop).squares) {
      final was = attacks(
        current.board.pieceAt(bishop)!,
        bishop,
        current.board.occupied,
      );
      final now = attacks(
        next.board.pieceAt(bishop)!,
        bishop,
        next.board.occupied,
      );
      if (was.size - now.size < 3) continue;
      // Eng yaxshi yurishdan keyin ham shunday bo'lsa, farq bunda emas.
      if (better.board.pieceAt(bishop) == current.board.pieceAt(bishop) &&
          bestLine.length > 1 &&
          bestLine[1].move == reply) {
        continue;
      }
      return Insight(
        InsightKind.bishopShut,
        at: current,
        move: reply,
        square: bishop,
        squares: [bishop],
        arrows: [(reply.from, reply.to)],
      );
    }
    return null;
  }

  Insight? _bishopTaken() {
    if (replies.length < 2) return null;
    final reply = replies.first.move;
    if (reply is! NormalMove ||
        current.board.roleAt(reply.from) != Role.knight ||
        current.board.pieceAt(reply.to) !=
            Piece(color: mover, role: Role.bishop) ||
        replies[1].move.to != reply.to) {
      return null;
    }
    int bishops(Side side) => current.board.piecesOf(side, Role.bishop).size;
    if (bishops(mover.opposite) < 2 || bishops(mover) != 2) return null;
    return Insight(
      InsightKind.bishopTaken,
      at: current,
      move: reply,
      square: reply.to,
      squares: [reply.to],
      arrows: [(reply.from, reply.to)],
    );
  }

  Insight? _betterPlan({required bool small}) {
    bool tells(MoveIdea idea) => switch (idea.kind) {
      IdeaKind.passedPawn ||
      IdeaKind.blockade ||
      IdeaKind.openFile ||
      IdeaKind.seventhRank ||
      IdeaKind.outpost => true,
      IdeaKind.challengeCenter || IdeaKind.activity => small,
      _ => false,
    };
    final idea = findIdeas(previous, best).where(tells).firstOrNull;
    if (idea == null) return null;
    if (findIdeas(previous, played).any((i) => i.kind == idea.kind)) {
      return null;
    }
    return Insight(
      InsightKind.betterPlan,
      at: previous,
      move: best,
      idea: idea,
      arrows: [(best.from, best.to)],
    );
  }

  /// Almashuvdan keyin faqat shoh va piyodalar qoladi va bu yutqazadi.
  Insight? _lostPawnEnding(MoveReview review) {
    if (review.winPercent > 25 || review.lostPercent < _smallLoss) return null;
    bool bare(Position p) =>
        p.board.occupied.diff(p.board.pawns).diff(p.board.kings).isEmpty;
    bool reaches(List<StoryMove> line, int plies) =>
        line.take(plies).any((s) => bare(s.before.playUnchecked(s.move)));
    if (bare(previous) || current.board.pawns.isEmpty) return null;
    if (!reaches(replies, 4) || reaches(bestLine, bestLine.length)) return null;
    final reply = replies.first;
    return Insight(
      InsightKind.lostPawnEnding,
      at: reply.before,
      move: reply.move,
      arrows: [if (reply.move case final NormalMove move) (move.from, move.to)],
    );
  }

  /// `Bg4` ot f3 ni bog'lagan, `fxe5` ni endi qaytarib olib bo'lmaydi.
  Insight? _pinnedGuard() {
    if (replies.isEmpty) return null;
    final reply = replies.first.move;
    if (reply is! NormalMove || !_InsightFinder._captures(current, reply)) {
      return null;
    }
    final next = current.playUnchecked(reply);
    final guards = next.board.attacksTo(reply.to, mover).squares.toList();
    if (guards.isEmpty) return null;
    Insight? found;
    for (final guard in guards) {
      final role = next.board.roleAt(guard)!;
      if (role == Role.king) continue;
      final pin = _pinOn(next.board, guard);
      if (pin == null || pin.slider == reply.to) return null;
      final back = NormalMove(from: guard, to: reply.to);
      if (next.isLegal(back)) {
        final king = pin.behind == Role.king;
        final open = next.playUnchecked(back);
        final behind = next.board
            .piecesOf(mover, pin.behind)
            .squares
            .where((s) => between(pin.slider, s).has(guard))
            .firstOrNull;
        // Bog'langan dona chiziq bo'ylab ola oladi.
        if (king || behind == null || exchangeGain(open, behind) < 3) {
          return null;
        }
      }
      found ??= Insight(
        InsightKind.pinnedGuard,
        at: current,
        move: reply,
        piece: role,
        behind: pin.behind,
        square: guard,
        squares: [guard],
        arrows: [(reply.from, reply.to), (pin.slider, guard)],
      );
    }
    return found;
  }

  /// Shu mat navbat raqibda bo'lganida ham chiqardi.
  Insight? _mateWasNear(MoveReview review) {
    final mateIn = review.reason!.mateIn!;
    if (mateIn < 2 || mateIn > 3) return null;
    var position = opponentToMove(previous);
    if (position == null) return null;
    for (final (:before, :move) in replies) {
      if (!position!.isLegal(move)) return null;
      if (before.board.sideAt(move.to) != position.board.sideAt(move.to)) {
        return null;
      }
      position = position.playUnchecked(move);
    }
    if (!position!.isCheckmate) return null;
    return Insight(
      InsightKind.mateWasNear,
      at: current,
      move: replies.first.move,
      squares: [current.board.kingOf(mover)!],
      arrows: [
        if (replies.first.move case final NormalMove move) (move.from, move.to),
      ],
    );
  }
}
