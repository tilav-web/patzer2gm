import 'package:dartchess/dartchess.dart';

import 'material.dart';

/// Yurishning tushunarli maqsadi.
enum IdeaKind {
  /// Piyoda farzin yoki boshqa donaga aylanadi.
  promotion,

  /// Yurgan dona birdan ikki yoki ko'proq nishonga hujum qiladi.
  fork,

  /// Himoyasiz dona olinadi.
  winsPiece,

  /// Almashinuv foydali.
  goodTrade,

  /// Donalarga hujum qilib turgan dona teng almashuv bilan yo'qotiladi.
  removeAttacker,

  /// Yurgan dona orqasidagi dona yo'li ochilib, hujum qiladi.
  discovered,

  /// Keyingi yurishda mat tahdidi.
  mateThreat,

  /// Keyingi yurishda kisht bilan dona yutish tahdidi.
  threat,
  attack,

  /// Nishon qimirlasa, orqasidagi shoh yoki farzin ochiladi.
  pin,

  /// Raqib hozirgina olgan dona o'rniga olinadi.
  recapture,

  /// Zarba ostidagi dona qochadi.
  escape,

  /// Zarba ostidagi boshqa dona himoyalanadi.
  defend,
  castle,
  evadeCheck,
  develop,
  center,
}

class MoveIdea {
  const MoveIdea(
    this.kind, {
    this.piece,
    this.targets = const [],
    this.material = 0,
    this.threat,
    this.arrows = const [],
  });

  final IdeaKind kind;

  /// Harakat qiladigan dona: hujumchi yoki tahdidni bajaradigan.
  final Role? piece;

  /// Hujum ostidagi, olinadigan yoki himoyalanadigan donalar.
  final List<Role> targets;

  /// Almashinuvdagi foyda, piyoda = 1.
  final int material;

  /// Tahdid qilinayotgan keyingi yurish.
  final NormalMove? threat;

  /// Doskada g'oyani ko'rsatadigan chiziqlar.
  final List<(Square, Square)> arrows;
}

/// Bir yurishda shundan ortiq g'oya ko'rsatilmaydi.
const _maxIdeas = 2;

/// Shundan kam yutuq tahdid deb aytilmaydi.
const _minThreat = 2;

/// [before] pozitsiyada [played] yurishining maqsadlari, muhimi birinchi.
///
/// Faqat doskaning o'zidan ko'rinadigan narsalar aytiladi, topilmasa ro'yxat
/// bo'sh. [recaptures] raqib shu katakda hozirgina dona olganmi.
List<MoveIdea> findIdeas(
  Position before,
  Move played, {
  bool recaptures = false,
}) {
  final move = before.normalizeMove(played);
  if (move is! NormalMove) return const [];
  final after = before.playUnchecked(move);
  if (after.isGameOver) return const [];
  final finder = _IdeaFinder(before, move, after);
  final ideas = finder.find(recaptures: recaptures);
  return ideas.take(_maxIdeas).toList();
}

typedef _Won = ({int gain, Square attacker, Square target, Role role});

class _IdeaFinder {
  _IdeaFinder(this.before, this.move, this.after)
    : mover = before.turn,
      role = before.board.roleAt(move.from)!;

  final Position before;
  final NormalMove move;
  final Position after;
  final Side mover;
  final Role role;

  Side get opponent => mover.opposite;
  Square get to => move.to;

  /// Rokirovka "shoh o'z ruxini oladi" deb yoziladi.
  bool get _castles => before.board.sideAt(to) == mover;

  /// [side] navbatdan tashqari yursa. Shoh kishtda bo'lsa `null`.
  static Position? _withTurn(Position position, Side side) {
    if (position.turn == side) return position;
    if (position.isCheck) return null;
    return position.copyWith(turn: side, epSquare: null);
  }

  List<MoveIdea> find({required bool recaptures}) {
    if (_castles) return const [MoveIdea(IdeaKind.castle)];
    final next = _withTurn(after, mover);
    final threatened = _withTurn(before, opponent);
    // Yutib olinadigan donaning hujumi quruq gap.
    final safe = exchangeGain(after, to) == 0;
    final direct = safe ? _attacks(next) : const <MoveIdea>[];
    final attack = direct.where((i) => i.kind == IdeaKind.attack);
    final discovered = _discovered(next);
    final ideas = [
      if (move.promotion case final promoted? when safe)
        MoveIdea(IdeaKind.promotion, piece: promoted),
      ...direct.where((i) => i.kind == IdeaKind.fork),
      ?_capture(recaptures: recaptures),
      if (threatened != null && !recaptures) ?_removeAttacker(threatened),
      ...discovered,
      if (next != null) ?_threat(next),
      ...attack.where((i) => i.targets.first != Role.pawn),
      if (safe) ?_pin(),
      if (recaptures && before.board.pieceAt(to) != null)
        MoveIdea(IdeaKind.recapture, targets: [before.board.roleAt(to)!]),
      if (safe && threatened != null) ?_escape(threatened),
      if (threatened != null && !after.isCheck) ?_defend(threatened),
      if (before.isCheck) const MoveIdea(IdeaKind.evadeCheck),
      ...attack.where((i) => i.targets.first == Role.pawn),
    ];
    if (ideas.isEmpty && safe) return [?_opening()];
    return ideas;
  }

  SquareSet _attacksFrom(Board board, Square square) =>
      attacks(board.pieceAt(square)!, square, board.occupied);

  /// [target] ni olib, foyda ko'rish mumkinmi.
  ///
  /// Raqib kishtda bo'lsa, almashinuvni aniq hisoblab bo'lmaydi. Unda faqat
  /// himoyasiz yoki hujumchidan qimmat dona nishon hisoblanadi.
  bool _wins(Position? next, Square attacker, Square target) {
    if (next != null) return exchangeGain(next, target) > 0;
    final board = after.board;
    final defended = board.attacksTo(target, opponent).isNotEmpty;
    return !defended ||
        pieceValue(board.roleAt(target)!) > pieceValue(board.roleAt(attacker)!);
  }

  /// Yurishdan oldin ham olish mumkin bo'lgan dona yangi nishon emas.
  bool _isNew(Square target) => exchangeGain(before, target) == 0;

  List<MoveIdea> _attacks(Position? next) {
    final board = after.board;
    final targets = [
      for (final square in _attacksFrom(
        board,
        to,
      ).intersect(board.bySide(opponent)).squares)
        if (board.roleAt(square) == Role.king ||
            _isNew(square) && _wins(next, to, square))
          square,
    ]..sort((a, b) => _rank(board, b).compareTo(_rank(board, a)));
    final pieces = targets.where((s) => board.roleAt(s) != Role.king);
    if (pieces.isEmpty) return const [];
    // Ikki piyodaga hujum vilka deyilmaydi.
    final strong = targets.where((s) => board.roleAt(s) != Role.pawn).toList();
    final fork = strong.length >= 2;
    final shown = fork ? strong : [pieces.first];
    return [
      MoveIdea(
        fork ? IdeaKind.fork : IdeaKind.attack,
        piece: board.roleAt(to),
        targets: [for (final s in shown) board.roleAt(s)!],
        arrows: [for (final s in shown) (to, s)],
      ),
    ];
  }

  static int _rank(Board board, Square square) {
    final role = board.roleAt(square)!;
    return role == Role.king ? 100 : pieceValue(role);
  }

  MoveIdea? _capture({required bool recaptures}) {
    final victim =
        before.board.roleAt(to) ??
        (role == Role.pawn && move.from.file != to.file ? Role.pawn : null);
    if (victim == null || recaptures) return null;
    final gain = pieceValue(victim) - exchangeGain(after, to);
    if (gain < 1) return null;
    final free = gain == pieceValue(victim);
    return MoveIdea(
      free ? IdeaKind.winsPiece : IdeaKind.goodTrade,
      piece: role,
      targets: [victim],
      material: gain,
    );
  }

  /// Nishonlar: avval olingan hujumchi, keyin u hujum qilib turgan donalar.
  MoveIdea? _removeAttacker(Position threatened) {
    final victim = before.board.roleAt(to);
    if (victim == null || pieceValue(victim) != exchangeGain(after, to)) {
      return null;
    }
    final saved = [
      for (final square in _attacksFrom(
        before.board,
        to,
      ).intersect(before.board.bySide(mover)).squares)
        if (square != move.from &&
            before.board.roleAt(square) != Role.king &&
            exchangeGain(threatened, square) > 0 &&
            exchangeGain(after, square) == 0)
          before.board.roleAt(square)!,
    ]..sort((a, b) => pieceValue(b).compareTo(pieceValue(a)));
    if (saved.isEmpty) return null;
    return MoveIdea(
      IdeaKind.removeAttacker,
      piece: role,
      targets: [victim, ...saved.take(2)],
    );
  }

  List<MoveIdea> _discovered(Position? next) {
    final board = after.board;
    return [
      for (final slider in board.bySide(mover).squares)
        if (slider != to && _isSlider(board.roleAt(slider)!))
          for (final target in _attacksFrom(
            board,
            slider,
          ).intersect(board.bySide(opponent)).squares)
            if (between(slider, target).has(move.from) &&
                (board.roleAt(target) == Role.king ||
                    board.roleAt(target) != Role.pawn &&
                        _isNew(target) &&
                        _wins(next, slider, target)))
              MoveIdea(
                IdeaKind.discovered,
                piece: board.roleAt(slider),
                targets: [board.roleAt(target)!],
                arrows: [(slider, target)],
              ),
    ];
  }

  static bool _isSlider(Role role) =>
      role == Role.bishop || role == Role.rook || role == Role.queen;

  /// Raqib javob bermasa, kisht bilan nima yutiladi.
  MoveIdea? _threat(Position next) {
    MoveIdea? best;
    for (final MapEntry(key: from, value: squares) in next.legalMoves.entries) {
      for (final square in squares.squares) {
        final promotes =
            next.board.roleAt(from) == Role.pawn &&
            SquareSet.backranks.has(square);
        final check = NormalMove(
          from: from,
          to: square,
          promotion: promotes ? Role.queen : null,
        );
        if (next.board.sideAt(square) == mover) continue;
        final position = next.playUnchecked(check);
        if (!position.isCheck) continue;
        final piece = next.board.roleAt(from);
        if (position.isCheckmate) {
          // Yurishdan oldin ham shu mat bor bo'lsa, u yangi tahdid emas.
          if (_matesBefore(check)) continue;
          return MoveIdea(
            IdeaKind.mateThreat,
            piece: piece,
            threat: check,
            arrows: [(from, square)],
          );
        }
        // Shu katakda olinadigan dona oddiy hujumda aytiladi.
        if (next.board.pieceAt(square) != null) continue;
        final won = _wonAfterCheck(position);
        if (won == null || won.gain < _minThreat) continue;
        if (won.gain <= (best?.material ?? 0)) continue;
        // Usiz ham olinadigan donaga kisht shart emas.
        if (exchangeGain(next, won.target) >= won.gain) continue;
        if (_winsBefore(check, won.gain)) continue;
        best = MoveIdea(
          IdeaKind.threat,
          piece: piece,
          targets: [won.role],
          material: won.gain,
          threat: check,
          arrows: [(from, square), (won.attacker, won.target)],
        );
      }
    }
    return best;
  }

  bool _matesBefore(NormalMove check) =>
      before.isLegal(check) && before.playUnchecked(check).isCheckmate;

  bool _winsBefore(NormalMove check, int gain) {
    if (!before.isLegal(check)) return false;
    final position = before.playUnchecked(check);
    return position.isCheck && (_wonAfterCheck(position)?.gain ?? 0) >= gain;
  }

  /// Kishtdan keyin raqibning har qanday javobida ham yutiladigan dona.
  _Won? _wonAfterCheck(Position check) {
    _Won? worst;
    for (final MapEntry(key: from, value: squares)
        in check.legalMoves.entries) {
      for (final square in squares.squares) {
        final reply = NormalMove(from: from, to: square);
        final lost = materialGain(check, reply);
        final position = check.playUnchecked(reply);
        _Won? best;
        for (final target in position.board.bySide(opponent).squares) {
          final gain = exchangeGain(position, target) - lost;
          if (gain < _minThreat || gain <= (best?.gain ?? 0)) continue;
          final attacker = _cheapestAttacker(position, target);
          if (attacker == null) continue;
          best = (
            gain: gain,
            attacker: attacker,
            target: target,
            role: position.board.roleAt(target)!,
          );
        }
        // Bu javob bilan raqib qutulib ketadi.
        if (best == null) return null;
        if (worst == null || best.gain < worst.gain) worst = best;
      }
    }
    return worst;
  }

  static Square? _cheapestAttacker(Position position, Square target) {
    Square? best;
    for (final from
        in position.board.attacksTo(target, position.turn).squares) {
      if (!position.isLegal(NormalMove(from: from, to: target))) continue;
      if (best == null ||
          _rank(position.board, from) < _rank(position.board, best)) {
        best = from;
      }
    }
    return best;
  }

  MoveIdea? _pin() {
    final board = after.board;
    if (!_isSlider(board.roleAt(to)!)) return null;
    for (final square in _attacksFrom(
      board,
      to,
    ).intersect(board.bySide(opponent)).squares) {
      final pinned = board.roleAt(square)!;
      if (pinned == Role.pawn || pinned == Role.king || pinned == Role.queen) {
        continue;
      }
      final behind = attacks(
        board.pieceAt(to)!,
        to,
        board.occupied.withoutSquare(square),
      ).diff(_attacksFrom(board, to));
      for (final target in behind.intersect(board.bySide(opponent)).squares) {
        final hidden = board.roleAt(target)!;
        final isPin =
            hidden == Role.king ||
            hidden == Role.queen && board.roleAt(to) != Role.queen;
        // Shu chiziq bo'ylab surilgan dona oldin ham bog'lab turgan.
        if (!isPin || ray(to, target).has(move.from)) continue;
        return MoveIdea(
          IdeaKind.pin,
          piece: board.roleAt(to),
          targets: [pinned, hidden],
          arrows: [(to, target)],
        );
      }
    }
    return null;
  }

  MoveIdea? _escape(Position threatened) =>
      role != Role.king && exchangeGain(threatened, move.from) > 0
      ? MoveIdea(IdeaKind.escape, targets: [role])
      : null;

  MoveIdea? _defend(Position threatened) {
    final board = after.board;
    for (final square in _attacksFrom(
      board,
      to,
    ).intersect(board.bySide(mover)).squares) {
      final defended = board.roleAt(square)!;
      if (defended == Role.king) continue;
      if (exchangeGain(threatened, square) > 0 &&
          exchangeGain(after, square) == 0) {
        return MoveIdea(
          IdeaKind.defend,
          piece: board.roleAt(to),
          targets: [defended],
          arrows: [(to, square)],
        );
      }
    }
    return null;
  }

  /// O'yin boshidagi umumiy qoidalar.
  MoveIdea? _opening() {
    if (before.fullmoves > 12) return null;
    final home = mover == Side.white ? Rank.first : Rank.eighth;
    if ((role == Role.knight || role == Role.bishop) &&
        move.from.rank == home &&
        to.rank != home) {
      return MoveIdea(IdeaKind.develop, piece: role);
    }
    if (role == Role.pawn && SquareSet.center.has(to)) {
      return const MoveIdea(IdeaKind.center);
    }
    return null;
  }
}
