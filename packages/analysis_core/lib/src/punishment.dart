import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'coach_game.dart';
import 'game_replay.dart';
import 'material.dart';
import 'move_ideas.dart';

/// Xatoning badali: foydalanuvchi yurishidan boshlab, uning oqibati doskada
/// ko'ringuncha bo'lgan yurishlar. Ikkala tomon ham eng yaxshi yuradi.
class Punishment {
  Punishment._(this._previous, this.steps, this.taken, this.materialLost);

  /// Ko'rsatadigan davomi bo'lmasa `null`. Boy berilgan imkoniyatda ham:
  /// u yerda xavf yo'q, davomi esa javobni aytib qo'yadi.
  static Punishment? of(CoachVerdict verdict) {
    if (verdict.isChance || verdict.end != null) return null;
    return Punishment.follow(
      previous: verdict.previous,
      current: verdict.current,
      pv: verdict.after.first.pv,
      loser: verdict.previous.position.turn,
    );
  }

  /// [current] yurishidan keyingi [pv]. [loser] boy bergan donalar sanaladi.
  static Punishment? follow({
    required GameStep previous,
    required GameStep current,
    required List<String> pv,
    required Side loser,
  }) {
    final steps = [current];
    final taken = [_taken(previous.position, current.move!)];
    for (final uci in pv.take(_maxPlies)) {
      final position = steps.last.position;
      final move = Move.parse(uci);
      if (move == null || !position.isLegal(move)) break;
      final played = position.normalizeMove(move);
      final (next, san) = position.makeSan(played);
      taken.add(_taken(position, played));
      steps.add(
        GameStep(position: next, move: played, san: san, mover: position.turn),
      );
    }
    if (steps.length < 2) return null;

    final base = materialBalance(previous.position, loser);
    final (end, lost) = _end(steps, loser, base);
    return Punishment._(
      previous,
      steps.sublist(0, end + 1),
      taken.sublist(0, end + 1),
      lost,
    );
  }

  static const _maxPlies = 12;

  /// Material o'zgarmasa, oqibat asta bilinadi: shuncha yurish yetarli.
  static const _quietPlies = 5;

  final GameStep _previous;

  /// Birinchisi foydalanuvchining xato yurishi.
  final List<GameStep> steps;

  /// Har qadamda olingan dona.
  final List<Piece?> taken;

  /// Xatodan oldingiga nisbatan yo'qotilgan sof material, yo'q bo'lsa 0.
  final int materialLost;

  bool get isMate => steps.last.position.isCheckmate;

  /// [index]-qadamdan oldingi pozitsiya.
  Position before(int index) =>
      (index == 0 ? _previous : steps[index - 1]).position;

  /// [index]-qadam nega qilindi. Birinchisida qaytarib olish noma'lum.
  List<MoveIdea> ideas(int index) => findIdeas(
    before(index),
    steps[index].move!,
    recaptures:
        index > 0 &&
        taken[index - 1] != null &&
        steps[index - 1].move!.to == steps[index].move!.to,
  );

  /// [index]-qadamgacha [side] boy bergan donalar.
  List<Role> lostBy(Side side, int index) => [
    for (final piece in taken.take(index + 1))
      if (piece != null && piece.color == side) piece.role,
  ];

  /// Oqibat to'liq ko'ringan qadam va yo'qotilgan material.
  static (int, int) _end(List<GameStep> steps, Side side, int base) {
    final last = steps.length - 1;
    if (steps[last].position.isCheckmate) return (last, 0);
    final balance = [
      for (final step in steps) materialBalance(step.position, side),
    ];
    // Almashinuv o'rtasida to'xtamaslik uchun keyingi yurish ham tinch
    // bo'lgan qadamlargina hisobga olinadi.
    bool settled(int i) => i < last && balance[i + 1] == balance[i];
    var end = -1;
    for (var i = last - 1; i >= 1; i--) {
      if (!settled(i)) continue;
      if (end >= 0 && balance[i] != balance[end]) break;
      end = i;
    }
    if (end >= 0 && balance[end] < base) return (end, base - balance[end]);
    // Kompyuter yurishida (toq qadamlar uniki), almashinuv tugagan joyda.
    final quiet = math.min(last, _quietPlies);
    final odd = quiet.isOdd ? quiet : quiet - 1;
    for (var i = odd; i >= 1; i -= 2) {
      if (settled(i) && balance[i] >= base) return (i, 0);
    }
    return (odd, 0);
  }

  static Piece? _taken(Position before, Move move) {
    final target = before.board.pieceAt(move.to);
    if (target != null) return target.color == before.turn ? null : target;
    if (move is NormalMove &&
        before.board.roleAt(move.from) == Role.pawn &&
        move.from.file != move.to.file) {
      return Piece(color: before.turn.opposite, role: Role.pawn);
    }
    return null;
  }
}
