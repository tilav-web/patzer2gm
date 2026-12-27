import 'package:dartchess/dartchess.dart';

import 'material.dart';
import 'mistake_stats.dart' show GamePhase;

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

  /// Raqibning keyingi yurishdagi matini to'xtatadi.
  preventsMate,

  /// Boshqa qoidali yurish yo'q.
  onlyMove,

  // Sokin yurishlar: yuqoridagilar topilmagandagina aytiladi.
  develop,
  center,

  /// Teng almashuv. `material`: yurgan tomon oldindan qancha oldinda.
  trade,

  /// Yo'lini raqib piyodasi to'smaydigan piyoda suriladi.
  passedPawn,

  /// Raqibning o'tgan piyodasi yo'li to'siladi.
  blockade,

  /// Rux piyodasiz vertikalga chiqadi.
  openFile,

  /// Rux raqib piyodalari turgan qatorga kiradi.
  seventhRank,

  /// Ot yoki fil piyoda haydab chiqara olmaydigan, himoyalangan katakda.
  outpost,

  /// Shoh uchun oxirgi qatordan chiqish yo'li.
  luft,

  /// Markazdagi o'z piyodasini qo'llab-quvvatlaydi.
  supportCenter,

  /// Markazdagi raqib piyodasini siqib chiqarmoqchi.
  challengeCenter,

  /// Piyoda surilib, fil yo'li ochiladi.
  opensBishop,

  /// Endshpilda shoh markazga yaqinlashadi.
  kingActive,

  /// Dona ancha ko'p katakni nazorat qiladigan bo'ladi: `squares`.
  activity;

  /// Aniq zarba yoki himoya emas, umumiy foydali yurish.
  bool get isQuiet => index >= develop.index;
}

class MoveIdea {
  const MoveIdea(
    this.kind, {
    this.piece,
    this.targets = const [],
    this.material = 0,
    this.threat,
    this.squares,
    this.arrows = const [],
    this.escapable = false,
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

  /// [IdeaKind.activity]: yurishdan oldin va keyin nazoratdagi kataklar soni.
  final (int, int)? squares;

  /// [IdeaKind.fork]: bitta yurish hamma nishonni qutqaradi.
  final bool escapable;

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
    if (before.legalMoves.values.fold(0, (n, s) => n + s.size) == 1) {
      return const [MoveIdea(IdeaKind.onlyMove)];
    }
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
      if (threatened != null) ?_preventsMate(threatened),
      if (threatened != null && !recaptures) ?_removeAttacker(threatened),
      ...discovered,
      // Hujum qilingan donaning o'zi uchun kishtli tahdidni aytish chalg'itadi.
      // Yurgan dona qaytarib olinsa, uning tahdidi ham yo'qoladi.
      if (next != null && safe)
        if (_threat(next) case final threat?
            when threat.kind == IdeaKind.mateThreat ||
                !attack.any((a) => a.arrows.first.$2 == threat.arrows.last.$2))
          threat,
      ...attack.where((i) => i.targets.first != Role.pawn),
      if (safe) ?_pin(),
      if (recaptures && before.board.pieceAt(to) != null)
        MoveIdea(IdeaKind.recapture, targets: [before.board.roleAt(to)!]),
      // Zarbaga zarba bilan javob berish qochish emas.
      if (safe && threatened != null && !recaptures) ?_escape(threatened),
      if (threatened != null && !after.isCheck) ?_defend(threatened),
      if (before.isCheck) const MoveIdea(IdeaKind.evadeCheck),
      ...attack.where((i) => i.targets.first == Role.pawn),
    ];
    if (ideas.isNotEmpty) return ideas;
    return [?_trade() ?? (safe ? _opening() ?? _quiet() : _challengesCenter())];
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
    if (pieces.isEmpty || _canBeTraded()) return const [];
    // Shoh qochib, donani himoya qilib qolsa, bu vilka emas.
    if (after.isCheck && _wonAfterCheck(after) == null) return const [];
    // Ikki piyodaga hujum vilka deyilmaydi.
    final strong = targets.where((s) => board.roleAt(s) != Role.pawn).toList();
    final fork = strong.length >= 2;
    // Vilka bo'lmasa ham, ikkinchi nishon aytiladi: `rux va e5 dagi piyoda`.
    final shown = fork
        ? strong
        : after.isCheck
        ? [pieces.first]
        : pieces.take(2).toList();
    return [
      MoveIdea(
        fork ? IdeaKind.fork : IdeaKind.attack,
        piece: board.roleAt(to),
        targets: [for (final s in shown) board.roleAt(s)!],
        arrows: [for (final s in shown) (to, s)],
        escapable: fork && _allSaved(strong),
      ),
    ];
  }

  /// Raqibning bitta yurishi vilkadagi hamma donani qutqaradimi.
  bool _allSaved(List<Square> targets) {
    for (final MapEntry(key: from, value: squares)
        in after.legalMoves.entries) {
      for (final square in squares.squares) {
        final reply = NormalMove(from: from, to: square);
        final next = after.playUnchecked(reply);
        final gained = materialGain(after, reply);
        final left = [
          for (final target in targets)
            if (after.board.roleAt(target) != Role.king)
              target == from ? square : target,
        ];
        if (left.every((s) => exchangeGain(next, s) <= gained)) return true;
      }
    }
    return false;
  }

  /// Raqib yurgan donani teng almashib yuborsa, hujum hech narsa yutmaydi.
  bool _canBeTraded() =>
      after.board.roleAt(to) != Role.pawn &&
      after.board
          .attacksTo(to, opponent)
          .squares
          .any(
            (from) =>
                pieceValue(after.board.roleAt(from)!) ==
                    pieceValue(after.board.roleAt(to)!) &&
                after.isLegal(NormalMove(from: from, to: to)),
          );

  static int _rank(Board board, Square square) {
    final role = board.roleAt(square)!;
    return role == Role.king ? 100 : pieceValue(role);
  }

  MoveIdea? _capture({required bool recaptures}) {
    final victim =
        before.board.roleAt(to) ??
        (role == Role.pawn && move.from.file != to.file ? Role.pawn : null);
    if (victim == null || recaptures) return null;
    var gain = pieceValue(victim) - exchangeGain(after, to);
    if (gain < 1) return null;
    // Raqib javoban boshqa joyda ola olsa, bu tekin emas.
    var lost = 0;
    Role? taken;
    for (final square in after.board.bySide(mover).squares) {
      final value = square == to ? 0 : exchangeGain(after, square);
      if (value <= lost) continue;
      lost = value;
      taken = after.board.roleAt(square);
    }
    if (lost >= gain) {
      return taken != null && pieceValue(taken) == pieceValue(victim)
          ? MoveIdea(IdeaKind.trade, piece: taken, targets: [victim])
          : null;
    }
    if (lost > 1) gain -= lost;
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
    // Farzin almashuvi avvalo almashuv.
    if (victim == Role.queen && role == Role.queen) return null;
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
      // Bog'langan dona hujumchining o'zini ola oladi: bu almashuv taklifi.
      if (board.attacksTo(to, opponent).has(square)) continue;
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

  /// Raqib navbatdan tashqari yurganida mat qila olardi, endi qila olmaydi.
  MoveIdea? _preventsMate(Position threatened) {
    // Kishtga raqib baribir avval javob berishi kerak: tahdid qolishi mumkin.
    if (after.isCheck) return null;
    final mate = _mateIn1(threatened);
    if (mate == null || _mateIn1(after) != null) return null;
    return MoveIdea(
      IdeaKind.preventsMate,
      piece: before.board.roleAt(mate.from),
      threat: mate,
    );
  }

  static NormalMove? _mateIn1(Position position) {
    for (final MapEntry(key: from, value: squares)
        in position.legalMoves.entries) {
      for (final square in squares.squares) {
        final promotes =
            position.board.roleAt(from) == Role.pawn &&
            SquareSet.backranks.has(square);
        final move = NormalMove(
          from: from,
          to: square,
          promotion: promotes ? Role.queen : null,
        );
        if (position.playUnchecked(move).isCheckmate) return move;
      }
    }
    return null;
  }

  MoveIdea? _trade() {
    final victim = before.board.roleAt(to);
    if (victim == null || pieceValue(victim) != exchangeGain(after, to)) {
      return null;
    }
    final lead = materialBalance(before, mover);
    return MoveIdea(
      IdeaKind.trade,
      piece: role,
      targets: [victim],
      material: victim == Role.pawn || lead < _minThreat ? 0 : lead,
    );
  }

  /// Qator o'z tomonidan hisoblanadi, 1 dan 8 gacha.
  static int _rankFor(Side side, Square square) =>
      side == Side.white ? square.rank + 1 : 8 - square.rank;

  /// [side] piyodasi [square] da tursa, oldida va yonida raqib piyodasi yo'qmi.
  /// [besideOnly] da faqat yondagi vertikallar qaraladi.
  static bool _noPawnsAhead(
    Board board,
    Side side,
    Square square, {
    bool besideOnly = false,
  }) => board
      .piecesOf(side.opposite, Role.pawn)
      .squares
      .every(
        (pawn) =>
            _rankFor(side, pawn) <= _rankFor(side, square) ||
            (pawn.file - square.file).abs() > 1 ||
            besideOnly && pawn.file == square.file,
      );

  MoveIdea? _quiet() {
    final board = after.board;
    final rank = _rankFor(mover, to);
    if (role == Role.pawn) {
      if (rank >= 4 && _noPawnsAhead(board, mover, to)) {
        return const MoveIdea(IdeaKind.passedPawn);
      }
      return _pawn(board);
    }
    final ahead = to.offset(mover == Side.white ? 8 : -8);
    if (ahead != null &&
        board.pieceAt(ahead) == Piece(color: opponent, role: Role.pawn) &&
        _rankFor(opponent, ahead) >= 4 &&
        _noPawnsAhead(board, opponent, ahead)) {
      return MoveIdea(IdeaKind.blockade, piece: role);
    }
    if (role == Role.rook) {
      final pawns = board.pawns;
      bool isOpen(Square square) =>
          pawns.intersect(SquareSet.fromFile(square.file)).isEmpty;
      if (rank == 7 &&
          _rankFor(mover, move.from) != 7 &&
          (board
                  .piecesOf(opponent, Role.pawn)
                  .squares
                  .any((s) => _rankFor(mover, s) == 7) ||
              _rankFor(mover, board.kingOf(opponent)!) == 8)) {
        return const MoveIdea(IdeaKind.seventhRank, piece: Role.rook);
      }
      if (isOpen(to) && !isOpen(move.from)) {
        return const MoveIdea(IdeaKind.openFile, piece: Role.rook);
      }
    }
    if ((role == Role.knight || role == Role.bishop) &&
        rank >= 4 &&
        rank <= 6 &&
        before.board.piecesOf(opponent, Role.pawn).isNotEmpty &&
        board
            .attacksTo(to, mover)
            .intersect(board.piecesOf(mover, Role.pawn))
            .isNotEmpty &&
        _noPawnsAhead(board, mover, to, besideOnly: true)) {
      return MoveIdea(IdeaKind.outpost, piece: role);
    }
    if (role == Role.king) {
      return GamePhase.of(before) == GamePhase.endgame &&
              _toCenter(to) < _toCenter(move.from)
          ? const MoveIdea(IdeaKind.kingActive)
          : null;
    }
    final (was, now) = (
      _controls(before.board, move.from),
      _controls(board, to),
    );
    return now >= was + 3 && now * 2 >= was * 3
        ? MoveIdea(IdeaKind.activity, piece: role, squares: (was, now))
        : null;
  }

  MoveIdea? _pawn(Board board) {
    if (_givesLuft(board)) return const MoveIdea(IdeaKind.luft);
    if (before.fullmoves > 12) return null;
    if (_challengesCenter() case final idea?) return idea;
    final center = _attacksFrom(board, to).intersect(SquareSet.center);
    if (center.intersect(board.piecesOf(mover, Role.pawn)).isNotEmpty) {
      return const MoveIdea(IdeaKind.supportCenter);
    }
    for (final bishop in board.piecesOf(mover, Role.bishop).squares) {
      if (_rankFor(mover, bishop) == 1 &&
          _controls(board, bishop) > _controls(before.board, bishop)) {
        return const MoveIdea(IdeaKind.opensBishop, piece: Role.bishop);
      }
    }
    return null;
  }

  /// Gambitda piyoda qurbon qilinishi ham mumkin (1. d4 d5 2. c4).
  MoveIdea? _challengesCenter() =>
      role == Role.pawn &&
          before.fullmoves <= 12 &&
          _attacksFrom(after.board, to)
              .intersect(SquareSet.center)
              .intersect(after.board.piecesOf(opponent, Role.pawn))
              .isNotEmpty
      ? const MoveIdea(IdeaKind.challengeCenter)
      : null;

  /// Oxirgi qatorda o'z piyodalari orqasida qamalgan shohga yo'l ochildimi.
  bool _givesLuft(Board board) {
    if (after.isCheck) return false;
    final king = board.kingOf(mover)!;
    if (_rankFor(mover, king) != 1 || king.file > 2 && king.file < 5) {
      return false;
    }
    // Oxirgi qatorda mat qila oladigan dona qolmagan.
    if (board
        .piecesOf(opponent, Role.rook)
        .union(board.piecesOf(opponent, Role.queen))
        .isEmpty) {
      return false;
    }
    final front = [
      for (final square in kingAttacks(king).squares)
        if (_rankFor(mover, square) == 2) square,
    ];
    return front.every((s) => before.board.sideAt(s) == mover) &&
        front.any(
          (s) =>
              board.sideAt(s) == null && board.attacksTo(s, opponent).isEmpty,
        );
  }

  /// O'z donalari turgan kataklar kirmaydi.
  int _controls(Board board, Square square) =>
      _attacksFrom(board, square).diff(board.bySide(mover)).size;

  static int _toCenter(Square square) {
    int distance(int i) => i < 4 ? 3 - i : i - 4;
    final (file, rank) = (distance(square.file), distance(square.rank));
    return file > rank ? file : rank;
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
