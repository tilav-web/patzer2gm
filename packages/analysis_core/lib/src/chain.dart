import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'engine.dart';
import 'game_replay.dart';
import 'insights.dart';
import 'material.dart';
import 'move_ideas.dart';
import 'move_review.dart';

/// Variantda bir tomon qo'lga kiritadigan narsa va unga olib boradigan
/// yurishlar.
class LineGain {
  const LineGain({
    required this.path,
    required this.square,
    required this.material,
    this.role,
    this.isLate = false,
  });

  /// Yutadigan tomonning yurishlari, oxirgisi donani oladi. Raqib javobi
  /// faqat usiz yo'l tushunarsiz bo'lsa qo'shiladi. Asosiy sabab ularni aytib
  /// bo'lgan bo'lsa, bo'sh.
  final List<StoryMove> path;
  final Square square;

  /// Sof foyda, piyoda = 1.
  final int material;

  /// Olingan dona. Almashuvdan kelgan foydada `null`.
  final Role? role;

  /// Dona keyinroq ketadi, yo'li esa uzun: faqat nishon aytiladi.
  final bool isLate;

  /// Yo'ldagi yurishlarga raqib boshqacha javob bera olardi.
  bool get isOpen =>
      material < 3 &&
      path.isNotEmpty &&
      path
          .take(path.length - 1)
          .any(
            (step) =>
                !_takes(step.before, step.move) &&
                !step.before.playUnchecked(step.move).isCheck,
          );

  /// [step] yutadigan tomonning emas, raqibining javobimi.
  bool isAnswer(StoryMove step) => step.before.turn != path.last.before.turn;
}

/// Eng yaxshi yurish xato oqibatini aynan qanday oldini olardi.
enum HelpKind {
  /// Zarba beradigan donani oladi.
  captures,

  /// Nishondagi donani olib qochadi.
  escapes,

  /// Zarba katagini o'zi egallaydi.
  occupies,

  /// Zarba yo'lini to'sadi.
  blocks,

  /// Zarba beradigan donani bog'laydi.
  pins,

  /// Zarba katagini qo'riqlaydi.
  guards,

  /// Nishondagi donani himoya qiladi.
  defends,
}

class Help {
  const Help(
    this.kind, {
    required this.at,
    required this.move,
    required this.reply,
    this.square,
  });

  final HelpKind kind;

  /// [move] shu pozitsiyada qilinardi.
  final Position at;
  final NormalMove move;

  /// Raqibning shu yurishi to'xtatiladi.
  final NormalMove reply;

  /// Qo'riqlanadigan, himoyalanadigan yoki to'siladigan katak.
  final Square? square;
}

/// Izoh zanjiri: xatodan keyin nima ketadi, eng yaxshi yurish buni qanday
/// to'xtatardi yoki o'zi nima berardi.
///
/// Hammasi ikki variantni solishtirishdan chiqadi, shuning uchun alohida
/// holatlar ro'yxatiga bog'liq emas.
class Chain {
  const Chain({this.loss, this.chance, this.help});

  final LineGain? loss;
  final LineGain? chance;
  final Help? help;

  /// Izohda aytilmagan qismi: asosiy sabab va xato turi allaqachon aytib
  /// turgan narsa takrorlanmaydi.
  Chain shownWith(MoveReason? reason, Insight? main) {
    final kind = reason?.kind;
    final told = switch (kind) {
      ReasonKind.mateAllowed ||
      ReasonKind.mateMissed ||
      ReasonKind.fork ||
      ReasonKind.pieceLost => true,
      _ => false,
    };
    LineGain? untold(LineGain? gain) {
      if (gain == null || told) return null;
      // Uzoqdagi yo'qotish aniqroq sabab yonida chalkashtiradi.
      if (gain.isLate && (main != null || reason?.square != null)) return null;
      if (main == null || gain.isLate) return gain;
      if (main.move != gain.path.last.move) return gain;
      return switch (main.idea?.kind) {
        IdeaKind.winsPiece || IdeaKind.goodTrade => null,
        null when gain.path.length == 1 => null,
        // Yurish aytilgan, uning foydasi hali aytilmagan.
        _ => LineGain(
          path: const [],
          square: gain.square,
          material: gain.material,
          role: gain.role,
        ),
      };
    }

    final prevents =
        loss != null ||
        switch (kind) {
          ReasonKind.pieceLost ||
          ReasonKind.fork ||
          ReasonKind.materialLost => true,
          ReasonKind.mateAllowed => reason!.mateIn! <= 3,
          _ =>
            help != null &&
                (main?.move == help!.reply || main?.first?.move == help!.reply),
        };
    // Bitta gapda ham yo'qotish, ham boy berilgan foyda chalkashtiradi.
    final shownLoss = kind == ReasonKind.materialMissed ? null : untold(loss);
    final shownChance = switch (kind) {
      ReasonKind.materialLost => null,
      // Kichik yo'qotishdan ko'ra boy berilgan katta foyda muhimroq.
      ReasonKind.pieceLost =>
        chance != null && chance!.material > reason!.material ? chance : null,
      ReasonKind.materialMissed => untold(chance),
      _ => loss == null ? untold(chance) : null,
    };
    final repeats =
        main?.move == help?.move ||
        shownChance != null && shownChance.path.firstOrNull?.move == help?.move;
    return Chain(
      loss: shownLoss,
      chance: shownChance,
      help: prevents && !repeats ? help : null,
    );
  }
}

/// Foyda yutadigan tomonning shuncha yurishidan ko'p talab qilsa, uni kuzatib
/// bo'lmaydi.
const _maxPath = 4;

Chain findChain({
  required List<GameStep> steps,
  required int ply,
  required MoveReview review,
  required EngineLine before,
  required EngineLine after,
  required List<Insight> insights,
}) {
  final previous = steps[ply - 1].position;
  final current = steps[ply].position;
  final played = previous.normalizeMove(steps[ply].move!);
  final best = review.bestMove;
  if (played is! NormalMove || best is! NormalMove) return const Chain();
  final mover = previous.turn;
  final replies = followLine(current, after.pv);
  final full = [(before: previous, move: played as Move), ...replies];
  final bestLine = followLine(previous, before.pv);

  bool confirmed(int material) {
    final (a, b) = (before.score.cp, after.score.cp);
    if (a == null || b == null) return false;
    final gap = (a - b) * (mover == Side.white ? 1 : -1);
    return gap >= 50 * math.min(material, 3);
  }

  LineGain? only(LineGain? gain, Side side, List<StoryMove> other) =>
      gain != null &&
          confirmed(gain.material) &&
          _finalBalance(other, side) < gain.material
      ? gain
      : null;

  final loss = only(findGain(full, mover.opposite), mover.opposite, bestLine);
  // Uzoq yo'l bilan keladigan foydani "boy berildi" deb bo'lmaydi.
  final gain = findGain(bestLine, mover);
  // O'ynalgan yurish ham shu donani olgan bo'lsa, u boy berilmagan.
  final taken = gain?.square == played.to && _takes(previous, played);
  final chance = gain != null && (gain.isLate || taken)
      ? null
      : only(gain, mover, full);
  return Chain(
    loss: loss,
    chance: chance,
    help: replies.isEmpty
        ? null
        : _help(
            previous: previous,
            current: current,
            played: played,
            best: best,
            reply: replies.first.move,
            target: _target(previous, mover, loss, insights, review),
          ),
  );
}

/// Himoya kerak bo'lgan katak: ketadigan yoki hujum ostidagi dona.
Square? _target(
  Position previous,
  Side mover,
  LineGain? loss,
  List<Insight> insights,
  MoveReview review,
) {
  final hit = insights
      .where(
        (i) =>
            i.kind == InsightKind.allowedHit ||
            i.kind == InsightKind.threatIgnored,
      )
      .firstOrNull;
  final candidates = [
    if (review.reason?.kind == ReasonKind.pieceLost) review.reason!.square,
    loss?.square,
    if (hit?.idea case final idea? when idea.arrows.isNotEmpty)
      idea.arrows.first.$2,
  ];
  for (final square in candidates) {
    if (square != null && previous.board.sideAt(square) == mover) {
      return square;
    }
  }
  return null;
}

Square? _from(Move move) => move is NormalMove ? move.from : null;
Square? _to(Move move) => move is NormalMove ? move.to : null;

bool _takes(Position position, Move move) =>
    move is NormalMove &&
    (position.board.sideAt(move.to) == position.turn.opposite ||
        position.board.roleAt(move.from) == Role.pawn &&
            move.from.file != move.to.file);

int _finalBalance(List<StoryMove> line, Side side) =>
    line.isEmpty ? 0 : settledBalance(line, side).lastOrNull?.$2 ?? 0;

/// [side] ning variantda birinchi marta oladigan va oxirigacha saqlanadigan
/// foydasi.
LineGain? findGain(List<StoryMove> line, Side side) {
  if (line.isEmpty) return null;
  final settled = settledBalance(line, side);
  final first = settled.indexWhere((point) => point.$2 >= 1);
  if (first < 0) return null;
  // Keyin qaytarib berilsa, bu foyda emas.
  final material = settled[first].$2;
  if (settled.skip(first).any((point) => point.$2 < material)) return null;

  final start = first == 0 ? 0 : settled[first - 1].$1 + 1;
  final takes = [
    for (var i = start; i <= settled[first].$1; i++)
      if (line[i].before.turn == side && _takes(line[i].before, line[i].move))
        i,
  ];
  if (takes.isEmpty) return null;
  Role victim(int i) =>
      line[i].before.board.roleAt((line[i].move as NormalMove).to) ?? Role.pawn;
  // Almashuvda bir nechta dona ketsa, foydaga tengi aytiladi.
  final decisive = takes
      .where((i) => pieceValue(victim(i)) == material)
      .firstOrNull;
  final last = decisive ?? takes.last;
  // Dona u yerga keyin boradi: hozir doskada ko'rinmaydigan narsani aytish
  // chalkashtiradi.
  final target = (line[last].move as NormalMove).to;
  final arrival = line
      .take(last)
      .where((s) => _to(s.move) == target)
      .lastOrNull;
  final isHere = arrival == null || identical(arrival, line.first);
  if (decisive != null && !isHere && !_takes(arrival.before, arrival.move)) {
    return null;
  }
  final own = [
    for (var i = 0; i <= last; i++)
      if (line[i].before.turn == side) line[i],
  ];
  final late = decisive == null || !isHere
      ? null
      : LineGain(
          path: const [],
          square: target,
          material: material,
          role: victim(last),
          isLate: true,
        );
  if (own.length > _maxPath) return late;
  final short = [
    for (final (i, step) in own.indexed)
      if (i == 0 ||
          i == own.length - 1 ||
          _takes(step.before, step.move) ||
          step.before.playUnchecked(step.move).isCheck ||
          _to(step.move) == _from(own.last.move))
        step,
  ];
  final from = own.indexed.first.$2 == line.first ? 0 : 1;
  final whole = line.sublist(from, last + 1);
  final path = _standsAlone(short)
      ? short
      : whole.length <= _maxPath &&
            _isForced(whole) &&
            _pays(whole.last.before, whole.last.move)
      ? whole
      : null;
  if (path == null) return late;
  return LineGain(
    path: path,
    square: (line[last].move as NormalMove).to,
    material: material,
    role: decisive == null || !isHere ? null : victim(last),
  );
}

/// Yurishlar raqib javobisiz ketma-ket qilinsa ham mumkinmi va oxirgi olish
/// foydalimi. Aks holda boshlovchi doskada ko'rmaydigan narsa aytiladi:
/// yo'l to'silgan, dona u yerda emas yoki uni himoya qilgan dona bor.
bool _standsAlone(List<StoryMove> path) {
  var position = path.first.before;
  final side = position.turn;
  for (final (i, step) in path.indexed) {
    if (!position.isLegal(step.move) ||
        _takes(position, step.move) != _takes(step.before, step.move)) {
      return false;
    }
    if (_takes(position, step.move) && !_pays(position, step.move)) {
      return false;
    }
    if (i == path.length - 1) return _takes(position, step.move);
    position = position
        .playUnchecked(step.move)
        .copyWith(turn: side, epSquare: null);
  }
  return false;
}

/// Olingan dona qaytarib olishdan qimmatmi.
bool _pays(Position position, Move move) {
  final to = _to(move)!;
  final victim = position.board.roleAt(to) ?? Role.pawn;
  final enemy = position.turn.opposite;
  final king = position.board.kingOf(enemy);
  if (king != null &&
      position.board.attacksTo(king, position.turn).isNotEmpty) {
    // Raqib avval kishtdan qochadi, shuning uchun qaytarib olishini
    // hozirgi yurishlaridan bilib bo'lmaydi.
    return position.board.attacksTo(to, enemy).isEmpty ||
        pieceValue(victim) >= pieceValue(position.board.roleAt(_from(move)!)!);
  }
  return pieceValue(victim) - exchangeGain(position.playUnchecked(move), to) >=
      1;
}

/// Raqibning har bir javobi majburiymi: kishtdan qochadi yoki qaytarib oladi.
bool _isForced(List<StoryMove> line) => line.every(
  (step) =>
      step.before.turn == line.first.before.turn ||
      step.before.isCheck ||
      _takes(step.before, step.move),
);

Help? _help({
  required Position previous,
  required Position current,
  required NormalMove played,
  required NormalMove best,
  required Move reply,
  required Square? target,
}) {
  if (reply is! NormalMove) return null;
  final mover = previous.turn;
  final better = previous.playUnchecked(best);
  Help help(HelpKind kind, [Square? square]) =>
      Help(kind, at: previous, move: best, reply: reply, square: square);
  final striker = current.board.pieceAt(reply.from);
  // Raqib shu yurishning o'zini jazolasa, uni qilmaslik kifoya edi.
  if (reply.to == played.to) return null;
  // Rokirovka alohida: ikki dona birdan ko'chadi.
  if (previous.board.sideAt(best.to) == mover) return null;

  if (best.to != reply.from && best.from == target) {
    return help(HelpKind.escapes, target);
  }
  if (best.to == reply.from ||
      target != null &&
          previous.board.sideAt(best.to) == mover.opposite &&
          current.board.attacksTo(target, mover.opposite).has(best.to)) {
    return help(HelpKind.captures);
  }
  if (better.board.pieceAt(reply.from) != striker) return null;
  if (best.to == reply.to) return help(HelpKind.occupies, reply.to);
  if (between(reply.from, reply.to).has(best.to)) {
    return help(HelpKind.blocks, best.to);
  }
  if (!better.isLegal(reply)) {
    // Kisht zarbani faqat kechiktiradi: undan keyin nima bo'lishi noma'lum.
    if (better.isCheck) return null;
    // Nishon joyidan ketgan bo'lsa ham yurish mumkin bo'lmay qoladi, bu
    // bog'lash emas.
    final king = better.board.kingOf(mover.opposite);
    final possible =
        better.board.sideAt(reply.to) == mover ||
        striker?.role != Role.pawn && better.board.pieceAt(reply.to) == null;
    final pinned =
        possible &&
        king != null &&
        between(best.to, king).has(reply.from) &&
        attacks(
          better.board.pieceAt(best.to)!,
          best.to,
          better.board.occupied.withoutSquare(reply.from),
        ).has(king);
    return pinned ? help(HelpKind.pins, reply.from) : null;
  }
  final struck = better.playUnchecked(reply);
  final hit = current.playUnchecked(reply);
  // Shu yurish [square] dagi donani haqiqatan saqlab qoladimi.
  bool saves(Square square) {
    final (now, then) = (opponentToMove(hit), opponentToMove(struck));
    return now != null &&
        then != null &&
        previous.board.roleAt(square) != Role.king &&
        exchangeGain(now, square) > 0 &&
        exchangeGain(then, square) == 0;
  }

  bool newlyCovers(Square square) =>
      struck.board.attacksTo(square, mover).has(best.to) &&
      !previous.board.attacksTo(square, mover).has(best.from);
  if (striker?.role != Role.pawn &&
      newlyCovers(reply.to) &&
      exchangeGain(struck, reply.to) > exchangeGain(hit, reply.to)) {
    return help(HelpKind.guards, reply.to);
  }
  if (target != null && target != reply.to) {
    if (between(reply.to, target).has(best.to) &&
        hit.board.attacksTo(target, mover.opposite).has(reply.to)) {
      return help(HelpKind.blocks, best.to);
    }
    if (newlyCovers(target) && saves(target)) {
      return help(HelpKind.defends, target);
    }
  }
  return null;
}

/// Qaysi sabab birinchi bo'lib aytiladi va zanjir qayerda davom etadi.
extension StoryOrder on List<Insight> {
  /// Birinchi sahifadagi asosiy sabab. Material yo'qolgan xatoda uni izohning
  /// o'zi aytadi.
  Insight? mainFor(ReasonKind? kind) => switch (kind) {
    ReasonKind.positional ||
    ReasonKind.badTrade ||
    ReasonKind.slowDevelopment => firstOrNull,
    ReasonKind.materialMissed => where(
      (i) => i.kind == InsightKind.missedIdea,
    ).firstOrNull,
    _ => null,
  };
}
