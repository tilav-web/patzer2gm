import 'package:dartchess/dartchess.dart';

import 'engine.dart';
import 'evaluation.dart';
import 'game_analyzer.dart';
import 'game_replay.dart';
import 'lichess_game.dart';
import 'move_ideas.dart';
import 'move_review.dart';

/// Foydalanuvchining o'z xatosidan yasalgan mashq: xatodan oldingi pozitsiyada
/// yaxshiroq yurishni topish kerak.
///
/// Dvijok natijalari o'zi bilan saqlanadi, shuning uchun o'yin tahlili
/// o'chirilsa ham mashq qoladi.
class Exercise {
  Exercise({
    required this.gameId,
    required this.ply,
    required this.opponent,
    required this.playedAt,
    required this.fen,
    required this.previousMove,
    required this.playedMove,
    required this.before,
    required this.after,
    required this.opponentGlyph,
    this.recaptures = false,
    this.box = 0,
    this.due,
  });

  /// Shuncha marta yordamsiz topilgan mashq o'zlashtirilgan hisoblanadi.
  static const learnedBox = 4;

  /// Navbatdagi takrorlashgacha kunlar, topilgan marta soniga qarab.
  static const _intervals = [1, 1, 3, 7];

  final String gameId;

  /// Xato yurishning tartib raqami, [GameStep] lar bo'yicha.
  final int ply;
  final String opponent;
  final DateTime playedAt;
  final String fen;

  /// Raqibning oldingi yurishi.
  final Move? previousMove;

  /// O'yinda qilingan xato yurish.
  final Move playedMove;

  /// Xatodan oldingi va keyingi pozitsiyalarning dvijok natijalari.
  final List<EngineLine> before;
  final List<EngineLine> after;
  final MoveGlyph? opponentGlyph;

  /// Raqib oldingi yurishida dona olgan, uni qaytarib olish mumkin.
  final bool recaptures;

  /// Ketma-ket yordamsiz topilgan martalar soni.
  final int box;

  /// Shu vaqtgacha ko'rsatilmaydi. Yangi mashqda `null`.
  final DateTime? due;

  late final Position position = Position.setupPosition(
    Rule.chess,
    Setup.parseFen(fen),
  );
  late final MoveReview review = judge(playedMove, after);

  String get id => '$gameId/$ply';
  Side get side => position.turn;
  Move get bestMove => review.bestMove!;

  /// Eng yaxshi yurish nima uchun yaxshi.
  List<MoveIdea> get ideas => findIdeas(
    position,
    bestMove,
    recaptures: recaptures && previousMove?.to == bestMove.to,
  );
  bool get isLearned => box >= learnedBox;
  bool isDue(DateTime now) => !isLearned && (due == null || !due!.isAfter(now));

  /// [move] dvijoksiz ma'lum bo'lsa, uning yaxshi-yomonligi. Aks holda `null`:
  /// uni [judge] bilan tekshirish kerak.
  bool? check(Move move) {
    final guess = position.normalizeMove(move);
    if (guess == bestMove || position.playUnchecked(guess).isCheckmate) {
      return true;
    }
    if (guess == position.normalizeMove(playedMove)) return false;
    // Ikkinchi variant ham deyarli shunday kuchli bo'lishi mumkin.
    for (final line in before.skip(1)) {
      final other = line.pv.isEmpty ? null : Move.parse(line.pv.first);
      if (other == null || position.normalizeMove(other) != guess) continue;
      final judgment = judgeMove(
        before: before.first.score,
        after: line.score,
        mover: side,
      );
      if (judgment == null) return true;
    }
    return null;
  }

  /// [move] bahosi. [after] undan keyingi pozitsiyaning dvijok natijasi.
  MoveReview judge(Move move, List<EngineLine> after) => reviewMove(
    previous: GameStep(position: position, move: previousMove),
    current: GameStep(
      position: position.playUnchecked(move),
      move: move,
      mover: side,
    ),
    before: before,
    after: after,
    opponentGlyph: opponentGlyph,
  );

  /// Navbatdagi takrorlash belgilangan nusxa. Yordamsiz topilmagan mashq
  /// boshidan boshlanadi va ertaga yana chiqadi.
  Exercise solved({required bool clean, required DateTime now}) {
    final next = clean ? box + 1 : 0;
    return _withProgress(
      next,
      next >= learnedBox
          ? null
          : DateTime(now.year, now.month, now.day + _intervals[next]),
    );
  }

  /// O'yin qayta tahlil qilinganda natijalar saqlanib qoladi.
  Exercise withProgressOf(Exercise other) =>
      _withProgress(other.box, other.due);

  Exercise _withProgress(int box, DateTime? due) => Exercise(
    gameId: gameId,
    ply: ply,
    opponent: opponent,
    playedAt: playedAt,
    fen: fen,
    previousMove: previousMove,
    playedMove: playedMove,
    before: before,
    after: after,
    opponentGlyph: opponentGlyph,
    recaptures: recaptures,
    box: box,
    due: due,
  );

  Map<String, Object?> toJson() => {
    'gameId': gameId,
    'ply': ply,
    'opponent': opponent,
    'playedAt': playedAt.millisecondsSinceEpoch,
    'fen': fen,
    'previousMove': ?previousMove?.uci,
    'playedMove': playedMove.uci,
    'before': [for (final line in before) line.toJson()],
    'after': [for (final line in after) line.toJson()],
    'opponentGlyph': ?opponentGlyph?.name,
    if (recaptures) 'recaptures': true,
    'box': box,
    'due': ?due?.millisecondsSinceEpoch,
  };

  /// Buzilgan yozuv uchun `null`.
  static Exercise? tryParse(Object? json) {
    if (json case {
      'gameId': final String gameId,
      'ply': final int ply,
      'opponent': final String opponent,
      'playedAt': final int playedAt,
      'fen': final String fen,
      'playedMove': final String playedMove,
      'before': final List<dynamic> before,
      'after': final List<dynamic> after,
      'box': final int box,
    }) {
      final played = Move.parse(playedMove);
      final beforeLines = [for (final l in before) ?EngineLine.tryParse(l)];
      final afterLines = [for (final l in after) ?EngineLine.tryParse(l)];
      if (played == null || beforeLines.isEmpty || afterLines.isEmpty) {
        return null;
      }
      final previous = json['previousMove'], due = json['due'];
      final exercise = Exercise(
        gameId: gameId,
        ply: ply,
        opponent: opponent,
        playedAt: DateTime.fromMillisecondsSinceEpoch(playedAt, isUtc: true),
        fen: fen,
        previousMove: previous is String ? Move.parse(previous) : null,
        playedMove: played,
        before: beforeLines,
        after: afterLines,
        opponentGlyph: MoveGlyph.values.asNameMap()[json['opponentGlyph']],
        recaptures: json['recaptures'] == true,
        box: box,
        due: due is int ? DateTime.fromMillisecondsSinceEpoch(due) : null,
      );
      try {
        final position = exercise.position;
        if (position.isLegal(position.normalizeMove(played)) &&
            exercise.review.bestMove != null) {
          return exercise;
        }
      } on Exception {
        // Pozitsiyani o'qib bo'lmadi.
      }
    }
    return null;
  }
}

/// [side] ning o'rganishga arziydigan xatolari.
List<Exercise> findExercises({
  required LichessGame game,
  required Side side,
  required List<GameStep> steps,
  required GameAnalysis analysis,
}) {
  final opponent = side == Side.white ? game.black : game.white;
  return [
    for (var i = 1; i < steps.length; i++)
      if (steps[i].mover == side)
        if (analysis.reviews[i] case MoveReview(
          glyph: MoveGlyph.miss || MoveGlyph.mistake || MoveGlyph.blunder,
          bestMove: _?,
        ))
          Exercise(
            gameId: game.id,
            ply: i,
            opponent: opponent.name ?? '',
            playedAt: game.createdAt,
            fen: steps[i - 1].position.fen,
            previousMove: steps[i - 1].move,
            playedMove: steps[i].move!,
            before: analysis.lines[i - 1]!,
            after: analysis.lines[i]!,
            opponentGlyph: analysis.reviews[i - 1]?.glyph,
            recaptures: i > 1 && steps[i - 1].isCaptureAfter(steps[i - 2]),
          ),
  ];
}
