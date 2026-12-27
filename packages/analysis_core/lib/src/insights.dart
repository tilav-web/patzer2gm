import 'package:dartchess/dartchess.dart';

import 'engine.dart';
import 'game_replay.dart';
import 'material.dart';
import 'mistake_stats.dart' show GamePhase;
import 'move_ideas.dart';
import 'move_review.dart';

part 'insight_extras.dart';

/// Xatoning odam ustoz aytadigan sababi.
enum InsightKind {
  /// Raqibning tahdidi yurishdan oldin ham bor edi, eng yaxshi yurish uni
  /// to'xtatardi.
  threatIgnored,

  /// Yurish raqibga shu zarbani berdi.
  allowedHit,

  /// Raqib bog'lab qo'yilgan donaga yana hujum qiladi.
  pinnedHit,

  /// Eng yaxshi yurishning aniq foydasi bor edi.
  missedIdea,

  /// Zarba raqibning ikkinchi yurishida keladi.
  laterHit,

  /// Foyda eng yaxshi yurishdan keyingi yurishda kelardi.
  laterChance,

  /// Shu katakda boshqa dona bilan olish kerak edi.
  wrongRecapture,

  /// Shoh oldidagi piyodalar buziladi.
  shelterBroken,

  /// Eng yaxshi yurish raqib shohini ochib qo'yardi.
  missedShelter,

  /// Piyodalar bir vertikalda ustma-ust qoladi.
  doubledPawns,

  /// Almashinuvda shoh o'zi olishga majbur bo'lib, rokirovka yo'qoladi.
  kingDragged,

  /// Kisht shohni joyidan qo'zg'atadi, rokirovka yo'qoladi.
  kingDriven,

  /// Avval rokirovka qilish kerak edi.
  castleFirst,

  /// Piyoda ketib, raqib donasi bo'shagan katakka chiqadi.
  squareGivenUp,

  /// Dona o'z markaziy piyodasining yo'lini to'sdi.
  blocksPawn,

  /// Almashuv raqib donasini yaxshi joyga olib chiqadi.
  helpsRecapture,

  /// Material kam bo'lsa ham almashuvga yo'l berildi.
  tradesWhenBehind,

  /// O'yin boshida bir dona qayta yurdi, boshqalari joyida.
  movedAgain,

  /// Raqibning o'tgan piyodasi oldinga ketadi.
  passerRuns,

  /// Raqib piyodasi farzinga bir qadam qolgan, oxirgi katak kam qo'riqlangan.
  passerClose,

  /// Hujum ostidagi dona ketishi kerak edi, endi raqib uni almashib yuboradi.
  leftToTrade,

  /// Fil otga majburiyatsiz almashtirildi, raqibda ikkala fil qoldi.
  givenBishop,

  /// Raqib markazga piyoda chiqaradi, eng yaxshi yurish bunga qarshi edi.
  centreGiven,

  /// Eng yaxshi yurish markazga piyoda chiqarardi.
  missedCentre,

  /// Ketgan dona qo'riqlagan katakka raqib keladi.
  guardLeft,

  /// Ketgan dona to'sib turgan chiziq ochildi.
  lineOpened,

  /// Yurgan dona o'z donasining himoya yo'lini to'sib qo'ydi.
  defenceBlocked,

  /// Raqib to'xtovsiz kisht berib, durangga erishadi.
  perpetual,

  /// Raqib ketma-ket kisht berib, shohni quvadi.
  kingHunted,

  /// Yurish farzinlarni almashtirib yubordi.
  queensOff,

  /// Farzinlarni almashtirish kerak edi.
  missedQueenTrade,

  /// Oldinda bo'lgan tomon ruxlarni almashtirishi kerak edi.
  missedRookTrade,

  /// Kisht hech narsa bermadi: shoh yaxshiroq joyga o'tdi.
  emptyCheck,

  /// Piyoda olishga ketgan vaqtdan raqib foydalanadi.
  pawnGrab,

  /// Hali joyida turgan ot yoki filni chiqarish kerak edi.
  bringOut,

  /// O'yin oxirida shohni oldinga yurgizish kerak edi.
  kingForward,

  /// Olingan donani qaytarib olib bo'lmaydi: himoyachi bog'langan.
  pinnedGuard,

  // Quyidagilar boshqa sabab topilmagandagina aytiladi.

  /// Yurgan dona yangi joyidan haydaladi, vaqt yo'qoladi.
  chased,

  /// Eng yaxshi yurish raqib donasini nishonga olardi.
  pressure,

  /// Raqib javobi donani nishonga oladi.
  pressured,

  /// Eng yaxshi yurish markazga piyoda chiqarishni tayyorlardi.
  preparesCentre,

  /// Eng yaxshi yurish hujum ostidagi donani himoya qilardi.
  protects,

  /// Raqib kisht berib vaqt yutadi, eng yaxshi yurishda bu kisht yo'q edi.
  tempoCheck,

  /// Raqib piyodasi filning yo'lini to'sadi.
  bishopShut,

  /// Raqib otini filga almashtirib, ikkala filini saqlaydi.
  bishopTaken,

  /// Eng yaxshi yurishning sokin, lekin aniq foydasi.
  betterPlan,

  /// Mat tahdidi yurishdan oldin ham bor edi.
  mateWasNear,

  /// Oxirgi donalar almashib, yutqazilgan piyoda endshpili qoladi.
  lostPawnEnding,
}

class Insight {
  const Insight(
    this.kind, {
    this.at,
    this.move,
    this.first,
    this.idea,
    this.piece,
    this.behind,
    this.square,
    this.loose = false,
    this.trapped = false,
    this.squares = const [],
    this.arrows = const [],
  });

  final InsightKind kind;

  /// [move] shu pozitsiyada qilinadi.
  final Position? at;
  final Move? move;

  /// Undan oldingi yurish: [InsightKind.laterHit] va
  /// [InsightKind.laterChance] da birinchi qadam.
  final StoryMove? first;

  /// [move] nima beradi.
  final MoveIdea? idea;
  final Role? piece;

  /// Bog'langan dona orqasidagi dona.
  final Role? behind;
  final Square? square;

  /// Nishonni hech narsa himoya qilmaydi.
  final bool loose;

  /// Nishonning qochadigan joyi yo'q.
  final bool trapped;

  /// Doskada ko'rsatiladigan kataklar va chiziqlar.
  final List<Square> squares;
  final List<(Square, Square)> arrows;
}

/// Variantdagi bitta yurish. [before] shu yurishdan oldingi pozitsiya.
typedef StoryMove = ({Position before, Move move});

/// Navbat raqibda bo'lsa, nima qila olardi. Kishtda buni so'rab bo'lmaydi.
Position? opponentToMove(Position position) => position.isCheck
    ? null
    : position.copyWith(turn: position.turn.opposite, epSquare: null);

/// Bir yurishda ko'pi bilan shuncha sabab aytiladi.
const _maxInsights = 2;

/// Piyodalar tuzilishi variantning shuncha yurishidan keyin solishtiriladi.
const _structurePlies = 8;

/// Bundan ko'p yo'qotilsa (foiz punkti), sabab aniq zarba bo'lishi kerak.
const _smallLoss = 15.0;

/// Buzilish shu yurishlar ichida bo'lsa, u o'ynalgan yurish oqibati.
const _nearPlies = 4;

/// Xato yurishning sabablari, muhimi birinchi.
///
/// Hammasi doskadan yoki dvijok variantidan tekshiriladi: topilmasa ro'yxat
/// bo'sh qoladi.
List<Insight> findInsights({
  required List<GameStep> steps,
  required int ply,
  required MoveReview review,
  required EngineLine before,
  required EngineLine after,
  bool hasCause = false,
}) {
  final previous = steps[ply - 1].position;
  final played = previous.normalizeMove(steps[ply].move!);
  final best = review.bestMove;
  if (played is! NormalMove || best is! NormalMove) return const [];
  final finder = _InsightFinder(
    steps: steps,
    ply: ply,
    played: played,
    best: best,
    before: before,
    after: after,
  );
  final found = finder
      .find(review, hasCause: hasCause)
      .take(_maxInsights)
      .toList();
  final open =
      found.isEmpty ||
      found.length == 1 && found.single.kind == InsightKind.wrongRecapture;
  return [
    ...found,
    if (open && !hasCause)
      ...finder.extras(review).take(_maxInsights - found.length),
  ];
}

/// [pv] tasdiqlamagan "tekin oldi" va "foydali almashuv" g'oyalarisiz.
List<MoveIdea> supportedIdeas(
  List<MoveIdea> ideas,
  Position start,
  List<String> pv,
) {
  final line = followLine(start, pv);
  return [
    for (final idea in ideas)
      if (_supported(idea, line)) idea,
  ];
}

/// Olingan dona variantda darhol qaytarib berilmaydimi.
bool _supported(MoveIdea idea, List<StoryMove> line) {
  // Variantda raqib qaytarib olmasa, bu teng almashuv emas.
  if (idea.kind == IdeaKind.trade && line.length >= 2) {
    final square = line.first.move.to;
    return line[1].move.to == square ||
        line.length >= 4 && line[3].move.to == square;
  }
  if (idea.kind != IdeaKind.winsPiece && idea.kind != IdeaKind.goodTrade ||
      line.length < 4) {
    return true;
  }
  final settled = settledBalance(line, line.first.before.turn);
  return settled.isEmpty || settled.first.$2 >= 1;
}

/// Almashuv tugagan har bir nuqtadagi material o'zgarishi.
List<(int, int)> settledBalance(List<StoryMove> line, Side side) {
  bool takes(StoryMove step) =>
      step.before.board.sideAt(step.move.to) == step.before.turn.opposite ||
      step.move is NormalMove &&
          step.before.board.roleAt((step.move as NormalMove).from) ==
              Role.pawn &&
          (step.move as NormalMove).from.file != step.move.to.file;
  final base = materialBalance(line.first.before, side);
  return [
    for (final (i, step) in line.indexed)
      if (!takes(i + 1 < line.length ? line[i + 1] : step))
        (i, materialBalance(step.before.playUnchecked(step.move), side) - base),
  ];
}

/// Dvijok varianti: har bir yurish va undan oldingi pozitsiya.
List<StoryMove> followLine(Position start, List<String> pv) {
  final moves = <StoryMove>[];
  var position = start;
  for (final uci in pv) {
    final parsed = Move.parse(uci);
    if (parsed == null || !position.isLegal(parsed)) break;
    final move = position.normalizeMove(parsed);
    moves.add((before: position, move: move));
    position = position.playUnchecked(move);
  }
  return moves;
}

class _InsightFinder {
  _InsightFinder({
    required this.steps,
    required this.ply,
    required this.played,
    required this.best,
    required EngineLine before,
    required EngineLine after,
  }) : previous = steps[ply - 1].position,
       current = steps[ply].position,
       better = steps[ply - 1].position.playUnchecked(best),
       bestLine = followLine(steps[ply - 1].position, before.pv),
       replies = followLine(steps[ply].position, after.pv);

  final List<GameStep> steps;
  final int ply;
  final NormalMove played;
  final NormalMove best;
  final Position previous;
  final Position current;

  /// Eng yaxshi yurishdan keyingi pozitsiya.
  final Position better;
  final List<StoryMove> bestLine;
  final List<StoryMove> replies;

  Side get mover => previous.turn;

  bool get _wasCapture => _captures(previous, played);

  static bool _captures(Position position, Move move) =>
      move is NormalMove &&
      position.board.sideAt(move.to) == position.turn.opposite;

  /// Shu katakda hozirgina dona olingan bo'lsa, yurish shunchaki qaytarib
  /// olishdir.
  static bool _retakes(StoryMove? last, Move move) =>
      last != null &&
      _captures(last.before, last.move) &&
      last.move.to == move.to;

  Iterable<Insight> find(MoveReview review, {required bool hasCause}) sync* {
    final material = switch (review.reason?.kind) {
      ReasonKind.positional ||
      ReasonKind.badTrade ||
      ReasonKind.slowDevelopment ||
      ReasonKind.castlingLost => false,
      _ => true,
    };
    final missed = !material || review.reason?.kind == ReasonKind.materialMissed
        ? _missed()
        : null;
    // Mat o'zi yetarli zarba: undagi hujum va bog'lashlar ahamiyatsiz.
    if (replies.isNotEmpty &&
        current.playUnchecked(replies.first.move).isCheckmate) {
      if (!hasCause) yield* _uncovered();
      return;
    }
    if (_perpetual(review) case final perpetual?) {
      yield perpetual;
    } else if (_kingHunted(review) case final hunted?) {
      yield hunted;
    }
    final hit = _hit();
    if (!hasCause && review.reason?.kind == ReasonKind.mateAllowed) {
      yield* _uncovered();
    }
    final pinned = _pinnedHit();
    // Yutuq zarbadan muhimroq, quruq hujum esa undan keyin.
    final missedWins = missed != null && _isBig(missed.idea!);
    if (missedWins) yield missed;
    final hits = hit != null && _isBig(hit.idea!);
    if (hits) yield hit;
    if (pinned != null) yield pinned;
    if (_pinnedGuard() case final guard?) yield guard;
    if (hit != null && !hits && !_isMinor(hit.idea!)) yield hit;
    // Oddiy javob uchun "qo'riqlanmay qoldi" deyish ortiqcha vahima.
    final sharp =
        hit != null ||
        replies.isNotEmpty &&
            (_captures(current, replies.first.move) ||
                current.playUnchecked(replies.first.move).isCheck);
    if (!hasCause && sharp && review.reason?.kind != ReasonKind.mateAllowed) {
      yield* _uncovered();
    }
    if (hit == null && pinned == null) {
      if (_later(replies, current, InsightKind.laterHit) case final later?) {
        yield later;
      }
    }
    if (missed != null && !missedWins && !_isMinor(missed.idea!)) yield missed;
    if (missed == null) {
      if (_wrongRecapture() case final wrong?) yield wrong;
    }
    if (material) return;
    if (missed == null) {
      if (_later(bestLine, previous, InsightKind.laterChance)
          case final later?) {
        yield later;
      }
    }
    if (_lostPawnEnding(review) case final ending?) yield ending;
    if (_leftToTrade() case final left?) yield left;
    if (_kingDragged() case final dragged?) yield dragged;
    if (hit == null) {
      if (_kingDriven() case final driven?) yield driven;
      final grab = review.lostPercent < _smallLoss ? _pawnGrab() : null;
      if ((_emptyCheck() ?? grab) case final wasted?) yield wasted;
    }
    // Mayda sabab katta yo'qotishni tushuntirmaydi.
    final small = review.lostPercent < _smallLoss;
    yield* _structure(small: small);
    if ((_passerClose() ?? _passerRuns()) case final passer?) yield passer;
    if (small) {
      if (_givenBishop() case final given?) yield given;
    }
    if (review.winPercent < 40) {
      if (_tradesWhenBehind() case final trade?) yield trade;
    }
    if (hit == null) {
      if ((_queens() ?? _missedRookTrade()) case final trade?) yield trade;
    }
    if (_castleFirst() case final castle?) yield castle;
    if (_squareGivenUp() case final square?) yield square;
    if (small) {
      if (_centre() case final centre?) yield centre;
      if (_blocksPawn() case final blocked?) yield blocked;
      if (_helpsRecapture() case final helped?) yield helped;
      if (_movedAgain() case final again?) yield again;
      if (_bringOut() case final sleeping?) yield sleeping;
      if (_kingForward() case final king?) yield king;
    }
    // Piyodaga hujum boshqa sabab topilmagandagina arziydi.
    if (hit != null && _isMinor(hit.idea!)) yield hit;
    if (missed != null && _isMinor(missed.idea!)) yield missed;
  }

  /// Shunchaki piyodaga yoki donaga hujum emas, darhol natija beradigan g'oya.
  static bool _isBig(MoveIdea idea) => switch (idea.kind) {
    IdeaKind.fork ||
    IdeaKind.mateThreat ||
    IdeaKind.threat ||
    IdeaKind.promotion ||
    IdeaKind.winsPiece ||
    IdeaKind.goodTrade => true,
    _ => false,
  };

  static bool _isMinor(MoveIdea idea) =>
      idea.kind == IdeaKind.attack &&
      idea.targets.length == 1 &&
      idea.targets.first == Role.pawn;

  static bool _isHit(MoveIdea idea) => switch (idea.kind) {
    IdeaKind.promotion ||
    IdeaKind.fork ||
    IdeaKind.winsPiece ||
    IdeaKind.goodTrade ||
    IdeaKind.removeAttacker ||
    IdeaKind.discovered ||
    IdeaKind.mateThreat ||
    IdeaKind.threat ||
    IdeaKind.attack ||
    IdeaKind.pin => true,
    _ => false,
  };

  static bool _same(MoveIdea a, MoveIdea b) =>
      a.kind == b.kind &&
      (a.targets.isEmpty
          ? b.targets.isEmpty
          : b.targets.isNotEmpty && a.targets.first == b.targets.first);

  /// Raqibning eng kuchli javobi nimaga zarba beradi.
  Insight? _hit() {
    if (replies.isEmpty) return null;
    final reply = replies.first.move;
    if (reply is! NormalMove) return null;
    final idea = findIdeas(
      current,
      reply,
      recaptures: _wasCapture && reply.to == played.to,
    ).where(_isHit).firstOrNull;
    if (idea == null || !_supported(idea, replies)) return null;
    if (idea.kind == IdeaKind.winsPiece || idea.kind == IdeaKind.goodTrade) {
      // Javobda katta qismi qaytarib olinsa, bu yutuq emas, almashuv.
      final lost = current.board.roleAt(reply.to);
      final next = current.playUnchecked(reply);
      if (lost != null && bestExchange(next) * 2 >= pieceValue(lost)) {
        return null;
      }
    }
    // Yurish o'zi ham teng dona olgan: bu almashuv, tekin emas.
    final enPassant =
        previous.board.roleAt(played.from) == Role.pawn &&
        played.from.file != played.to.file;
    if (idea.kind == IdeaKind.winsPiece && (_wasCapture || enPassant)) {
      // Yo'l-yo'lakay olishda katak bo'sh bo'ladi.
      final gained = previous.board.roleAt(played.to) ?? Role.pawn;
      final lost = current.board.roleAt(reply.to);
      if (lost != null && pieceValue(gained) >= pieceValue(lost)) {
        return null;
      }
    }
    final threatened = opponentToMove(previous);
    // Shunchaki hujum qilib yurish mumkinligi hali tahdid emas.
    final existed =
        _isBig(idea) && threatened != null && _worksIn(threatened, reply, idea);
    // Tahdid eng yaxshi yurishdan keyin ham qolsa, farq unda emas.
    if (_worksIn(better, reply, idea)) return null;
    return Insight(
      existed ? InsightKind.threatIgnored : InsightKind.allowedHit,
      at: current,
      move: reply,
      idea: idea,
      loose: _isLoose(reply, idea),
      trapped: _isTrapped(reply, idea),
      arrows: [(reply.from, reply.to), ...idea.arrows],
    );
  }

  /// Raqibning shu zarbasi [position] da ham ishlaydimi.
  bool _worksIn(Position position, NormalMove reply, MoveIdea idea) {
    if (!position.isLegal(reply)) return false;
    final next = position.playUnchecked(reply);
    // U yerda bu katakka kelgan dona yutib olinadi.
    if (exchangeGain(next, reply.to) >
        exchangeGain(current.playUnchecked(reply), reply.to)) {
      return false;
    }
    return findIdeas(position, reply).any((i) => _same(i, idea));
  }

  /// Nishon oldiga boshqa dona qo'yib bo'ladimi. Bog'langan nishon ham shu
  /// yerda: u yura olmaydi, lekin yutilgani hali ma'lum emas.
  static bool _canBlock(Position position, Square from, Square target) {
    final moves = position.legalMoves;
    if (moves[target]?.isEmpty ?? true) return true;
    final path = between(from, target);
    return moves.entries.any(
      (e) => e.key != target && e.value.intersect(path).isNotEmpty,
    );
  }

  /// Nishondagi dona qayerga yursa ham yutib olinadi.
  bool _isTrapped(NormalMove reply, MoveIdea idea) {
    if (idea.kind != IdeaKind.attack || idea.arrows.length != 1) return false;
    final next = current.playUnchecked(reply);
    final target = idea.arrows.first.$2;
    final role = next.board.roleAt(target);
    if (next.isCheck ||
        role == null ||
        role == Role.pawn ||
        // Uzoqdan kelgan hujumni to'sib bo'ladi.
        _canBlock(next, reply.to, target) ||
        exchangeGain(next, reply.to) > 0) {
      return false;
    }
    return (next.legalMoves[target]?.squares ?? const <Square>[]).every((to) {
      final gained = switch (next.board.roleAt(to)) {
        final victim? => pieceValue(victim),
        null => 0,
      };
      final moved = next.playUnchecked(NormalMove(from: target, to: to));
      return exchangeGain(moved, to) - gained >= 1;
    });
  }

  /// Hujum qilingan donani hech narsa himoya qilmaydi.
  bool _isLoose(NormalMove reply, MoveIdea idea) {
    if (idea.kind != IdeaKind.attack || idea.arrows.length != 1) return false;
    final board = current.playUnchecked(reply).board;
    final target = idea.arrows.first.$2;
    // Qimmat donaga arzon dona hujum qilsa, himoya baribir yordam bermaydi.
    if (pieceValue(board.roleAt(target)!) >
        pieceValue(board.roleAt(reply.to)!)) {
      return false;
    }
    return board.attacksTo(target, mover).isEmpty;
  }

  /// Bog'langan donaga yangi hujum: u qochib keta olmaydi.
  Insight? _pinnedHit() {
    if (replies.isEmpty) return null;
    final reply = replies.first.move;
    if (reply is! NormalMove) return null;
    final board = current.playUnchecked(reply).board;
    final attacker = board.pieceAt(reply.to);
    if (attacker == null) return null;
    for (final square in attacks(
      attacker,
      reply.to,
      board.occupied,
    ).intersect(board.bySide(mover)).squares) {
      final role = board.roleAt(square)!;
      if (role == Role.pawn || role == Role.king) continue;
      final pin = _pinOn(current.board, square);
      if (pin == null || pin.slider == reply.from) continue;
      // Eng yaxshi yurish bog'lashni bartaraf qilgan bo'lishi kerak.
      if (better.board.pieceAt(square) == board.pieceAt(square) &&
          better.board.pieceAt(pin.slider) ==
              current.board.pieceAt(pin.slider) &&
          _pinOn(better.board, square) != null &&
          !better.board.attacksTo(pin.slider, mover).isNotEmpty) {
        continue;
      }
      return Insight(
        InsightKind.pinnedHit,
        at: current,
        move: reply,
        piece: role,
        behind: pin.behind,
        square: square,
        squares: [square],
        arrows: [(reply.from, reply.to), (pin.slider, square)],
      );
    }
    return null;
  }

  /// [square] dagi dona shohga yoki farzinga bog'lab qo'yilganmi.
  ({Square slider, Role behind})? _pinOn(Board board, Square square) {
    final role = board.roleAt(square)!;
    for (final slider in board.bySide(mover.opposite).squares) {
      final piece = board.pieceAt(slider)!;
      if (piece.role != Role.bishop &&
          piece.role != Role.rook &&
          piece.role != Role.queen) {
        continue;
      }
      if (!attacks(piece, slider, board.occupied).has(square)) continue;
      final through = attacks(
        piece,
        slider,
        board.occupied.withoutSquare(square),
      ).diff(attacks(piece, slider, board.occupied));
      for (final target in through.intersect(board.bySide(mover)).squares) {
        final behind = board.roleAt(target)!;
        if (behind == Role.king ||
            behind == Role.queen &&
                piece.role != Role.queen &&
                role != Role.queen) {
          return (slider: slider, behind: behind);
        }
      }
    }
    return null;
  }

  Insight? _missed() {
    final last = ply >= 2
        ? (before: steps[ply - 2].position, move: steps[ply - 1].move!)
        : null;
    final idea = findIdeas(
      previous,
      best,
      recaptures: _retakes(last, best),
    ).where(_isHit).firstOrNull;
    if (idea == null || !_supported(idea, bestLine)) return null;
    final same = findIdeas(
      previous,
      played,
      recaptures: _retakes(last, played),
    ).any((i) => _same(i, idea));
    if (same) return null;
    return Insight(
      InsightKind.missedIdea,
      at: previous,
      move: best,
      idea: idea,
      arrows: [(best.from, best.to), ...idea.arrows],
    );
  }

  /// Zarba bir yurishdan keyin keladi: `d5`, keyin `d4` bilan vilka.
  Insight? _later(List<StoryMove> line, Position start, InsightKind kind) {
    if (line.length < 3) return null;
    final third = line[2];
    final move = third.move;
    if (move is! NormalMove) return null;
    final idea = findIdeas(
      third.before,
      move,
      recaptures: _retakes(line[1], move),
    ).where(_isDecisive).firstOrNull;
    if (idea == null || !_supported(idea, line.sublist(2))) return null;
    // O'ynalgan yurish shu katakda teng dona olgan: bu qaytarib olish, tekin
    // emas.
    if (kind == InsightKind.laterHit &&
        idea.kind == IdeaKind.winsPiece &&
        _wasCapture &&
        move.to == played.to) {
      final gained = previous.board.roleAt(played.to);
      final lost = current.board.roleAt(played.to);
      if (gained != null &&
          lost != null &&
          pieceValue(gained) >= pieceValue(lost)) {
        return null;
      }
    }
    // Raqib donani o'zi shu katakka qo'ygan bo'lsa, bu reja emas edi.
    if (_captures(third.before, move) &&
        start.board.pieceAt(move.to) != third.before.board.pieceAt(move.to)) {
      return null;
    }
    return Insight(
      kind,
      at: third.before,
      move: move,
      first: line.first,
      idea: idea,
      arrows: [
        if (line.first.move case final NormalMove first) (first.from, first.to),
        (move.from, move.to),
      ],
    );
  }

  static bool _isDecisive(MoveIdea idea) => switch (idea.kind) {
    IdeaKind.fork || IdeaKind.mateThreat || IdeaKind.threat => true,
    IdeaKind.winsPiece => idea.targets.first != Role.pawn,
    IdeaKind.goodTrade => idea.material >= 2,
    _ => false,
  };

  Insight? _wrongRecapture() {
    if (best.to != played.to || best.from == played.from || !_wasCapture) {
      return null;
    }
    final right = previous.board.roleAt(best.from)!;
    final wrong = previous.board.roleAt(played.from)!;
    final doubled =
        wrong == Role.pawn && _doubled(current) > _doubled(previous);
    if (right == wrong && !doubled) return null;
    // Noto'g'ri olgan dona shu yerda almashib ketadi.
    final traded =
        wrong != Role.pawn &&
        replies.isNotEmpty &&
        replies.first.move.to == played.to;
    return Insight(
      doubled ? InsightKind.doubledPawns : InsightKind.wrongRecapture,
      at: previous,
      move: best,
      piece: right,
      behind: wrong,
      first: traded ? replies.first : null,
      square: played.to,
      squares: [played.to],
      arrows: [(best.from, best.to)],
    );
  }

  /// Bir vertikalda oldida o'z piyodasi bor piyodalar soni.
  int _doubled(Position position, [Side? side, SquareSet? files]) {
    final pawns = position.board.piecesOf(side ?? mover, Role.pawn);
    var count = 0;
    for (final file in File.values) {
      final squares = SquareSet.fromFile(file);
      if (files != null && files.intersect(squares).isEmpty) continue;
      final size = pawns.intersect(squares).size;
      if (size > 1) count += size - 1;
    }
    return count;
  }

  static Position _end(List<StoryMove> line, Position start, int plies) {
    if (line.isEmpty) return start;
    final last = line[line.length > plies ? plies - 1 : line.length - 1];
    return last.before.playUnchecked(last.move);
  }

  /// Shoh turgan va qo'shni vertikallar.
  static SquareSet _kingFiles(Position position, Side side) {
    final king = position.board.kingOf(side)!;
    return kingAttacks(king).withSquare(king);
  }

  /// Rokirovka qilgan shoh yonida piyodasi yo'q vertikallar soni.
  static int? _shelter(Position position, Side side) {
    if (GamePhase.of(position) == GamePhase.endgame) return null;
    final king = position.board.kingOf(side)!;
    final home = side == Side.white ? king.rank : 7 - king.rank;
    if (home > 1 || king.file > 2 && king.file < 5) return null;
    // `gxf6` dan keyin piyodalar soni o'sha, lekin g vertikali ochiq.
    // Oldinga surilgan piyoda hali buzilish emas.
    final pawns = position.board.piecesOf(side, Role.pawn);
    final files = king.file < 4
        ? const [File.a, File.b, File.c]
        : const [File.f, File.g, File.h];
    return files
        .where((f) => pawns.intersect(SquareSet.fromFile(f)).isEmpty)
        .length;
  }

  /// Ikki variant oxirini solishtiradi: farq faqat bittasida bo'lsa aytiladi.
  Iterable<Insight> _structure({required bool small}) sync* {
    final mine = _end(replies, current, _structurePlies);
    final other = _end(bestLine, previous, _structurePlies + 1);
    final mineSoon = _end(replies, current, _nearPlies);
    final otherSoon = _end(bestLine, previous, _nearPlies + 1);
    Insight? shelter(
      Side side,
      Position soon,
      Position broken,
      Position whole,
    ) {
      final (now, was, kept) = (
        _shelter(broken, side),
        _shelter(previous, side),
        _shelter(whole, side),
      );
      if (now == null || was == null || kept == null) return null;
      // Bitta piyoda surilgani hali buzilish emas: u yo'qolgan yoki chetga
      // olgan bo'lishi kerak.
      final near = _shelter(soon, side);
      final files = _kingFiles(soon, side);
      final torn =
          _doubled(soon, side, files) > _doubled(previous, side, files);
      if (near == null || near <= was || now <= was || kept >= now || !torn) {
        return null;
      }
      // "Bu yurish qalqonni buzardi" deyish uchun buzilish shu yurish va unga
      // javobdan kelib chiqishi kerak, keyingi yurishlardan emas.
      if (side != mover &&
          _doubled(_end(bestLine, previous, 2), side, files) <=
              _doubled(previous, side, files)) {
        return null;
      }
      final line = side == mover ? replies : bestLine;
      return Insight(
        side == mover ? InsightKind.shelterBroken : InsightKind.missedShelter,
        at: line.first.before,
        move: line.first.move,
        squares: [previous.board.kingOf(side)!],
      );
    }

    final own = shelter(mover, mineSoon, mine, other);
    if (own != null) {
      yield own;
    } else if (small &&
        _doubled(_end(replies, current, 2)) > _doubled(previous) &&
        _doubled(mine) > _doubled(previous) &&
        _doubled(mine) > _doubled(other)) {
      yield const Insight(InsightKind.doubledPawns);
    }
    if (shelter(mover.opposite, otherSoon, other, mine) case final missed?) {
      yield missed;
    }
  }

  /// `dxe5`, `Qxd1+ Kxd1`: shoh almashuvda o'zi olib, joyidan siljiydi.
  Insight? _kingDragged() {
    bool drags(List<StoryMove> line) => line
        .take(6)
        .any(
          (step) =>
              step.before.turn == mover &&
              _captures(step.before, step.move) &&
              step.before.board.roleAt((step.move as NormalMove).from) ==
                  Role.king &&
              _canCastle(step.before),
        );
    if (GamePhase.of(previous) != GamePhase.opening) return null;
    if (!_canCastle(current) || !drags(replies) || drags(bestLine)) {
      return null;
    }
    return Insight(
      InsightKind.kingDragged,
      squares: [current.board.kingOf(mover)!],
    );
  }

  /// `Qh4+ Kd2`: kishtni to'sib bo'lmaydi, shoh yurishga majbur.
  Insight? _kingDriven() {
    bool drives(List<StoryMove> line, int start) =>
        line.length > start + 1 &&
        line[start + 1].before.isCheck &&
        _canCastle(line[start + 1].before) &&
        line[start + 1].before.board.roleAt(
              (line[start + 1].move as NormalMove).from,
            ) ==
            Role.king;
    if (!drives(replies, 0) || drives(bestLine, 1)) return null;
    // Kishtni to'sib yoki kisht berganni olib bo'lsa, shoh majbur emas.
    final forced = replies[1].before.legalMoves.entries.every(
      (e) =>
          e.value.isEmpty || replies[1].before.board.roleAt(e.key) == Role.king,
    );
    if (!forced) return null;
    final (:before, :move) = replies.first;
    if (move is! NormalMove) return null;
    return Insight(
      InsightKind.kingDriven,
      at: before,
      move: move,
      squares: [current.board.kingOf(mover)!],
      arrows: [(move.from, move.to)],
    );
  }

  bool _canCastle(Position position) => position.castles.castlingRights
      .intersect(
        SquareSet.fromRank(mover == Side.white ? Rank.first : Rank.eighth),
      )
      .isNotEmpty;

  Insight? _castleFirst() =>
      previous.board.sideAt(best.to) == mover &&
          previous.board.sideAt(played.to) != mover
      ? Insight(
          InsightKind.castleFirst,
          squares: [previous.board.kingOf(mover)!],
        )
      : null;

  /// d5 dagi piyoda d4 ga o'tsa, e4 bo'shaydi va raqib oti u yerga chiqadi.
  Insight? _squareGivenUp() {
    if (previous.board.roleAt(played.from) != Role.pawn || replies.isEmpty) {
      return null;
    }
    final reply = replies.first.move;
    if (reply is! NormalMove) return null;
    final role = current.board.roleAt(reply.from)!;
    if (role == Role.pawn || role == Role.king) return null;
    bool guards(Board board, Square from) =>
        board.pieceAt(from) == Piece(color: mover, role: Role.pawn) &&
        pawnAttacks(mover, from).has(reply.to);
    if (!guards(previous.board, played.from)) return null;
    final stillGuarded = current.board
        .piecesOf(mover, Role.pawn)
        .squares
        .any((from) => guards(current.board, from));
    if (stillGuarded || _captures(current, reply)) return null;
    return Insight(
      InsightKind.squareGivenUp,
      at: current,
      move: reply,
      piece: role,
      square: reply.to,
      squares: [reply.to],
      arrows: [(reply.from, reply.to)],
    );
  }

  /// d3 yoki e3 ga qo'yilgan dona o'z piyodasini to'sadi.
  Insight? _blocksPawn() {
    if (previous.fullmoves > 12) return null;
    final role = previous.board.roleAt(played.from)!;
    if (role == Role.pawn || role == Role.king) return null;
    final home = mover == Side.white ? Rank.second : Rank.seventh;
    final third = mover == Side.white ? Rank.third : Rank.sixth;
    if (played.to.rank != third ||
        played.to.file != File.d && played.to.file != File.e) {
      return null;
    }
    final pawn = Square.fromCoords(played.to.file, home);
    if (current.board.pieceAt(pawn) != Piece(color: mover, role: Role.pawn) ||
        best.to == played.to) {
      return null;
    }
    return Insight(
      InsightKind.blocksPawn,
      piece: role,
      square: pawn,
      squares: [pawn],
    );
  }

  /// Almashuvda raqib qaytarib olgan dona yangi, faolroq joyga chiqadi.
  Insight? _helpsRecapture() {
    if (!_wasCapture || replies.isEmpty || best.to == played.to) return null;
    final reply = replies.first.move;
    if (reply is! NormalMove || reply.to != played.to) return null;
    final role = current.board.roleAt(reply.from)!;
    if (role == Role.pawn || role == Role.king) return null;
    return Insight(
      InsightKind.helpsRecapture,
      at: current,
      move: reply,
      piece: role,
      square: reply.to,
      arrows: [(reply.from, reply.to)],
    );
  }

  /// Material kam tomonga almashuv foydasiz: har safar farq sezilarliroq.
  Insight? _tradesWhenBehind() {
    if (materialBalance(previous, mover) > -2) return null;
    Role? traded(List<StoryMove> line, int plies) {
      for (var i = 0; i + 1 < line.length && i < plies; i++) {
        final (:before, :move) = line[i];
        final victim = before.board.roleAt(move.to);
        if (!_captures(before, move) ||
            line[i + 1].move.to != move.to ||
            victim == null ||
            pieceValue(victim) < 5) {
          continue;
        }
        if (victim == before.board.roleAt((move as NormalMove).from)) {
          return victim;
        }
      }
      return null;
    }

    final full = [(before: previous, move: played as Move), ...replies];
    final role = traded(full, 3);
    if (role == null || traded(bestLine, 4) == role) return null;
    return Insight(InsightKind.tradesWhenBehind, piece: role);
  }

  bool _developsPiece(NormalMove move, Rank home) =>
      previous.board.sideAt(move.to) == mover ||
      move.from.rank == home &&
          switch (previous.board.roleAt(move.from)) {
            Role.knight || Role.bishop => true,
            _ => false,
          };

  /// O'yin boshida bir dona ikkinchi marta, hujumsiz va majburiyatsiz yurdi.
  Insight? _movedAgain() {
    if (previous.fullmoves > 10 || _wasCapture || previous.isCheck) return null;
    final role = previous.board.roleAt(played.from)!;
    if (role == Role.pawn || role == Role.king) return null;
    final home = mover == Side.white ? Rank.first : Rank.eighth;
    if (played.from.rank == home || !_developsPiece(best, home)) return null;
    final waiting = previous.board
        .bySide(mover)
        .intersect(SquareSet.fromRank(home))
        .intersect(previous.board.knights.union(previous.board.bishops));
    final threatened = opponentToMove(previous);
    if (waiting.size < 2 ||
        threatened == null ||
        exchangeGain(threatened, played.from) > 0) {
      return null;
    }
    return Insight(
      InsightKind.movedAgain,
      piece: role,
      squares: waiting.squares.toList(),
    );
  }

  /// Raqib javobiga yurgan donaning ketgani yo'l ochdi.
  Iterable<Insight> _uncovered() sync* {
    if (replies.isEmpty) return;
    final reply = replies.first.move;
    if (reply is! NormalMove || reply.to == played.to) return;
    final piece = previous.board.pieceAt(played.from)!;
    if (current.board.sideAt(reply.to) == mover) {
      for (final from in previous.board.attacksTo(reply.to, mover).squares) {
        if (from == played.from || !between(from, reply.to).has(played.to)) {
          continue;
        }
        yield Insight(
          InsightKind.defenceBlocked,
          at: current,
          move: reply,
          piece: previous.board.roleAt(from),
          behind: current.board.roleAt(reply.to),
          square: reply.to,
          squares: [played.to],
          arrows: [(reply.from, reply.to)],
        );
        return;
      }
    }
    final opened =
        between(reply.from, reply.to).has(played.from) &&
        !between(best.from, best.to).has(played.from);
    if (opened && best.from != played.from) {
      yield Insight(
        InsightKind.lineOpened,
        at: current,
        move: reply,
        piece: piece.role,
        square: played.from,
        squares: [played.from],
        arrows: [(reply.from, reply.to)],
      );
      return;
    }
    // Shohning yolg'iz o'zi himoyachi emas: u olsa, kisht ostida qolishi mumkin.
    SquareSet guards(Position position) => position.board
        .attacksTo(reply.to, mover)
        .diff(position.board.piecesOf(mover, Role.king));
    if (piece.role == Role.king ||
        _squareGivenUp() != null ||
        !guards(previous).has(played.from) ||
        guards(current).isNotEmpty ||
        guards(better).isEmpty) {
      return;
    }
    yield Insight(
      InsightKind.guardLeft,
      at: current,
      move: reply,
      piece: piece.role,
      square: reply.to,
      squares: [reply.to],
      arrows: [(reply.from, reply.to)],
    );
  }

  /// Yutuq turgan joydan durang: raqibning barcha javoblari kisht.
  Insight? _perpetual(MoveReview review) {
    if (review.winPercent + review.lostPercent < 65 ||
        (review.winPercent - 50).abs() > 5) {
      return null;
    }
    final checks = [
      for (var i = 0; i < replies.length; i += 2)
        replies[i].before.playUnchecked(replies[i].move).isCheck,
    ];
    // Takrorlanish boshlanadigan joyda dvijok variantni qisqa uzadi.
    final cut = replies.length < 5 && !replies.last.before.isGameOver;
    if (checks.isEmpty || checks.contains(false)) return null;
    if (checks.length < 4 && !cut) return null;
    return Insight(
      InsightKind.perpetual,
      at: current,
      move: replies.first.move,
      squares: [current.board.kingOf(mover)!],
    );
  }

  static int _checks(List<StoryMove> line, Side side) => line
      .take(7)
      .where(
        (s) => s.before.turn == side && s.before.playUnchecked(s.move).isCheck,
      )
      .length;

  Insight? _kingHunted(MoveReview review) {
    // Kishtlar bo'lsa ham, yurgan tomon yutayotgan bo'lishi mumkin.
    if (review.winPercent > 40) return null;
    final enemy = mover.opposite;
    if (_checks(replies, enemy) < 3 || _checks(bestLine, enemy) > 1) {
      return null;
    }
    if (!current.playUnchecked(replies.first.move).isCheck) return null;
    return Insight(
      InsightKind.kingHunted,
      at: current,
      move: replies.first.move,
      squares: [current.board.kingOf(mover)!],
      arrows: [
        if (replies.first.move case final NormalMove move) (move.from, move.to),
      ],
    );
  }

  /// Farzinlar faqat bitta variantda almashadi.
  Insight? _queens() {
    bool off(List<StoryMove> line, int plies) => line
        .take(plies)
        .any((s) => s.before.playUnchecked(s.move).board.queens.isEmpty);
    if (previous.board.queens.size != 2) return null;
    final full = [(before: previous, move: played as Move), ...replies];
    if (off(full, 4) &&
        !off(bestLine, bestLine.length) &&
        // Buni boshqa sabab aytadi.
        materialBalance(previous, mover) >= 0) {
      return const Insight(InsightKind.queensOff);
    }
    if (off(bestLine, 4) && !off(full, full.length)) {
      return Insight(
        InsightKind.missedQueenTrade,
        at: previous,
        move: best,
        // Oldinda bo'lgan tomonga almashuv foydali.
        loose: materialBalance(previous, mover) >= 1,
        arrows: [(best.from, best.to)],
      );
    }
    return null;
  }

  /// Oldinda bo'lgan tomon faqat eng yaxshi variantda rux almashtiradi.
  Insight? _missedRookTrade() {
    final start = materialBalance(previous, mover);
    if (start < 1 || previous.board.rooks.size < 2) return null;
    bool traded(List<StoryMove> line, int plies) => line.take(plies).any((s) {
      final next = s.before.playUnchecked(s.move);
      return next.board.piecesOf(mover, Role.rook).size <
              previous.board.piecesOf(mover, Role.rook).size &&
          next.board.piecesOf(mover.opposite, Role.rook).size <
              previous.board.piecesOf(mover.opposite, Role.rook).size;
    });
    final full = [(before: previous, move: played as Move), ...replies];
    if (!traded(bestLine, 4) || traded(full, full.length)) return null;
    return Insight(
      InsightKind.missedRookTrade,
      at: previous,
      move: best,
      arrows: [(best.from, best.to)],
    );
  }

  Insight? _emptyCheck() {
    if (!current.isCheck || replies.isEmpty || better.isCheck) return null;
    final reply = replies.first.move;
    if (reply is! NormalMove ||
        current.board.roleAt(reply.from) != Role.king ||
        _captures(current, reply)) {
      return null;
    }
    return Insight(
      InsightKind.emptyCheck,
      at: current,
      move: reply,
      square: reply.to,
      squares: [reply.to],
    );
  }

  Insight? _pawnGrab() {
    if (!_wasCapture ||
        replies.isEmpty ||
        previous.board.roleAt(played.to) != Role.pawn ||
        previous.board.roleAt(played.from) == Role.pawn ||
        previous.board.roleAt(played.from) == Role.king ||
        _captures(previous, best) ||
        _captures(current, replies.first.move) ||
        GamePhase.of(previous) == GamePhase.endgame) {
      return null;
    }
    return Insight(
      InsightKind.pawnGrab,
      at: current,
      move: replies.first.move,
      square: played.to,
    );
  }

  Insight? _bringOut() {
    if (previous.fullmoves > 20 || _wasCapture || previous.isCheck) return null;
    final home = mover == Side.white ? Rank.first : Rank.eighth;
    bool develops(NormalMove move) =>
        move.from.rank == home &&
        const [
          Role.knight,
          Role.bishop,
        ].contains(previous.board.roleAt(move.from));
    if (!develops(best) || develops(played)) return null;
    return Insight(
      InsightKind.bringOut,
      at: previous,
      move: best,
      piece: previous.board.roleAt(best.from),
      square: best.from,
      squares: [best.from],
      arrows: [(best.from, best.to)],
    );
  }

  /// Dona kam qolganda shoh markazga yoki piyodalar oldiga boradi.
  Insight? _kingForward() {
    if (GamePhase.of(previous) != GamePhase.endgame ||
        previous.isCheck ||
        previous.board.roleAt(best.from) != Role.king ||
        previous.board.sideAt(best.to) != null ||
        previous.board.roleAt(played.from) == Role.king) {
      return null;
    }
    int ahead(Square s) => mover == Side.white ? s.rank : 7 - s.rank;
    if (ahead(best.to) <= ahead(best.from)) return null;
    return Insight(
      InsightKind.kingForward,
      at: previous,
      move: best,
      square: best.to,
      arrows: [(best.from, best.to)],
    );
  }

  /// Eng yaxshi yurish olib ketadigan donani raqib almashib yuboradi.
  Insight? _leftToTrade() {
    if (replies.isEmpty ||
        best.from == played.from ||
        _captures(previous, best)) {
      return null;
    }
    final reply = replies.first.move;
    if (reply is! NormalMove || reply.to != best.from) return null;
    final role = current.board.roleAt(best.from);
    final taker = current.board.roleAt(reply.from)!;
    if (role == null || role == Role.pawn || role == Role.king) return null;
    // Qaytarib olib bo'lmasa, bu almashuv emas.
    if (exchangeGain(current, best.from) >= pieceValue(role)) return null;
    if (taker == Role.pawn || taker == Role.king) return null;
    return Insight(
      InsightKind.leftToTrade,
      at: current,
      move: reply,
      piece: role,
      behind: taker,
      square: best.from,
      squares: [best.from],
      arrows: [(reply.from, reply.to)],
    );
  }

  Insight? _givenBishop() {
    if (!_wasCapture || replies.isEmpty || best.to == played.to) return null;
    if (previous.board.roleAt(played.from) != Role.bishop ||
        previous.board.roleAt(played.to) != Role.knight ||
        replies.first.move.to != played.to) {
      return null;
    }
    int bishops(Side side) => current.board.piecesOf(side, Role.bishop).size;
    if (bishops(mover.opposite) < 2 || bishops(mover) > 1) return null;
    return Insight(InsightKind.givenBishop, square: played.to);
  }

  /// Debyutda d4, e4, d5, e5 uchun kurash.
  Insight? _centre() {
    if (previous.fullmoves > 15) return null;
    bool takes(Position position, NormalMove move) =>
        SquareSet.center.has(move.to) &&
        position.board.roleAt(move.from) == Role.pawn &&
        !_captures(position, move);
    int holds(Position position, Square square) =>
        position.board.sideAt(square) == mover
        ? 9
        : pawnAttacks(
            mover.opposite,
            square,
          ).intersect(position.board.piecesOf(mover, Role.pawn)).size;
    if (replies.isNotEmpty) {
      final reply = replies.first.move;
      if (reply is NormalMove &&
          takes(current, reply) &&
          holds(better, reply.to) > holds(current, reply.to)) {
        return Insight(
          InsightKind.centreGiven,
          at: previous,
          move: best,
          square: reply.to,
          squares: [reply.to],
          arrows: [(reply.from, reply.to)],
        );
      }
    }
    if (!takes(previous, best) || takes(previous, played)) return null;
    return Insight(
      InsightKind.missedCentre,
      at: previous,
      move: best,
      square: best.to,
      arrows: [(best.from, best.to)],
    );
  }

  /// Piyoda oxirgi qatordan bitta oldin, eng yaxshi yurish uni to'xtatardi.
  Insight? _passerClose() {
    final enemy = mover.opposite;
    final seventh = enemy == Side.white ? Rank.seventh : Rank.second;
    final last = enemy == Side.white ? Rank.eighth : Rank.first;
    int guards(Position position, Square square) =>
        position.board.attacksTo(square, mover).size +
        (position.board.sideAt(square) == mover ? 1 : 0);
    for (final pawn in current.board.piecesOf(enemy, Role.pawn).squares) {
      if (pawn.rank != seventh) continue;
      final goal = Square.fromCoords(pawn.file, last);
      if (guards(better, goal) <= guards(current, goal)) continue;
      return Insight(
        InsightKind.passerClose,
        at: previous,
        move: best,
        square: pawn,
        squares: [pawn],
        arrows: [(pawn, goal)],
      );
    }
    return null;
  }

  /// Raqib piyodasi farzinga yaqinlashadi, eng yaxshi yurishda esa yo'q.
  Insight? _passerRuns() {
    if (GamePhase.of(previous) != GamePhase.endgame) return null;
    final enemy = mover.opposite;
    int rank(Square s) => enemy == Side.white ? s.rank + 1 : 8 - s.rank;
    int farthest(Position position) {
      if (position.board.piecesOf(enemy, Role.queen).size >
          previous.board.piecesOf(enemy, Role.queen).size) {
        return 8;
      }
      var most = 0;
      for (final pawn in position.board.piecesOf(enemy, Role.pawn).squares) {
        if (rank(pawn) > most) most = rank(pawn);
      }
      return most;
    }

    final now = farthest(_end(replies, current, _structurePlies));
    final kept = farthest(_end(bestLine, previous, _structurePlies + 1));
    if (now < 6 || now < kept + 2 || farthest(previous) >= now) return null;
    // Qaysi piyoda ketishini variantdan topamiz.
    for (final (:before, :move) in replies.take(_structurePlies)) {
      if (move is! NormalMove ||
          before.turn != enemy ||
          before.board.roleAt(move.from) != Role.pawn ||
          rank(move.to) < 5) {
        continue;
      }
      return Insight(
        InsightKind.passerRuns,
        square: move.from,
        squares: [move.from],
      );
    }
    return null;
  }
}
