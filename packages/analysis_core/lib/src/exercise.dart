import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'engine.dart';
import 'evaluation.dart';
import 'game_analyzer.dart';
import 'game_replay.dart';
import 'chess_game.dart';
import 'material.dart';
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
    this.lowOnTime = false,
    this.box = 0,
    this.due,
    this.trainedAt,
    this.hidden = false,
  });

  /// Shuncha marta yordamsiz topilgan mashq o'zlashtirilgan hisoblanadi.
  static const learnedBox = 6;

  /// Navbatdagi takrorlashgacha kunlar, topilgan marta soniga qarab.
  static const _intervals = [1, 1, 3, 7, 16, 35];

  /// Topilmagan mashq shuncha pog'ona orqaga qaytadi.
  static const _setback = 2;

  /// Bundan uzoq matni boshlovchi hisoblab chiqa olmaydi.
  static const _maxMate = 4;

  /// Foydalanuvchi topadigan yurishlar soni, mat bundan mustasno.
  static const _maxSteps = 3;

  /// Davomi shuncha material bersa, u ham so'raladi.
  static const _minExtraGain = 2;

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

  /// Xato vaqt tanqisligida qilingan. Vaqti noma'lum o'yinda `false`.
  final bool lowOnTime;

  /// Takrorlash pog'onasi: yordamsiz topilsa oshadi, topilmasa kamayadi.
  final int box;

  /// Shu vaqtgacha ko'rsatilmaydi. Yangi mashqda `null`.
  final DateTime? due;

  /// Oxirgi marta ishlangan vaqt.
  final DateTime? trainedAt;

  /// Foydalanuvchi olib tashlagan.
  final bool hidden;

  late final Position position = Position.setupPosition(
    Rule.chess,
    Setup.parseFen(fen),
  );
  late final MoveReview review = judge(playedMove, after);

  String get id => '$gameId/$ply';

  /// Bir xil pozitsiyalar kaliti: yurishlar hisoblagichisiz FEN.
  late final String positionKey = bookKey(position);
  Side get side => position.turn;
  Move get bestMove => review.bestMove!;

  /// Eng yaxshi yurish nima uchun yaxshi.
  late final List<MoveIdea> ideas = findIdeas(
    position,
    bestMove,
    recaptures: recaptures && previousMove?.to == bestMove.to,
  );

  /// Javobini odamga tushuntirib bo'ladimi. Sababi ko'rinmaydigan sokin
  /// yurishlar mashq qilinmaydi.
  late final bool isClear = switch (review.reason) {
    MoveReason(kind: ReasonKind.pieceLost || ReasonKind.fork) => true,
    MoveReason(
      kind: ReasonKind.mateMissed || ReasonKind.mateAllowed,
      :final mateIn?,
    )
        when mateIn <= _maxMate =>
      true,
    _ =>
      solution.length > 1 ||
          ideas.any(
            (idea) => switch (idea.kind) {
              IdeaKind.castle ||
              IdeaKind.evadeCheck ||
              IdeaKind.onlyMove => false,
              IdeaKind.attack => idea.targets.first != Role.pawn,
              final kind => !kind.isQuiet,
            },
          ),
  };

  /// Yechim: foydalanuvchi va raqib yurishlari navbat bilan, oxirgisi
  /// foydalanuvchiniki.
  ///
  /// Davomi faqat mat yoki yutuq bilan tugaydigan majburiy variantda so'raladi:
  /// boshqa hollarda bir nechta yaxshi yo'l bo'ladi.
  late final List<Move> solution = _findSolution();

  List<Move> _findSolution() {
    final score = before.first.score;
    final mates = score.isMateFor(side) && score.mate!.abs() <= _maxMate;
    final base = materialBalance(position, side);
    final moves = <Move>[];
    var current = position;
    var length = 1, best = 0;
    for (final uci in before.first.pv) {
      final parsed = Move.parse(uci);
      if (parsed == null) break;
      final move = current.normalizeMove(parsed);
      if (!current.isLegal(move)) break;
      final next = current.playUnchecked(move);
      final mine = moves.length.isEven;
      if (mine && moves.isNotEmpty && !mates) {
        final forcing = next.isCheck || materialGain(current, move) > 0;
        if (!forcing || moves.length >= 2 * _maxSteps) break;
      }
      moves.add(move);
      current = next;
      if (!mine) continue;
      if (next.isCheckmate) {
        length = moves.length;
        break;
      }
      // Raqib darhol qaytarib oladigani foyda emas.
      final value = materialBalance(next, side) - base - bestExchange(next);
      if (moves.length == 1) {
        best = value;
      } else if (!mates && value >= best + _minExtraGain) {
        best = value;
        length = moves.length;
      }
    }
    return moves.isEmpty ? [bestMove] : moves.sublist(0, length);
  }

  /// Foydalanuvchi topadigan yurishlar soni.
  int get steps => (solution.length + 1) ~/ 2;

  /// [step] yurish oldidagi pozitsiya, 0 dan boshlab.
  Position positionAt(int step) => solution
      .take(2 * step)
      .fold(position, (current, move) => current.playUnchecked(move));

  /// [step] yurishdan oldin raqib nima yurgan.
  Move? previousAt(int step) =>
      step == 0 ? previousMove : solution[2 * step - 1];

  Move moveAt(int step) => solution[2 * step];

  bool get isLearned => box >= learnedBox;
  bool isDue(DateTime now) => !isLearned && (due == null || !due!.isAfter(now));

  /// [move] dvijoksiz ma'lum bo'lsa, uning yaxshi-yomonligi. Aks holda `null`:
  /// uni [judge] bilan tekshirish kerak.
  bool? check(Move move, {int step = 0}) {
    final position = positionAt(step);
    final guess = position.normalizeMove(move);
    if (guess == moveAt(step) || position.playUnchecked(guess).isCheckmate) {
      return true;
    }
    if (step > 0) return null;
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
  MoveReview judge(Move move, List<EngineLine> after, {int step = 0}) {
    // Birinchi yurishda `late` maydonlarga tegilmaydi: ular shu bahoga tayanadi.
    final position = step == 0 ? this.position : positionAt(step);
    return reviewMove(
      previous: GameStep(
        position: position,
        move: step == 0 ? previousMove : previousAt(step),
      ),
      current: GameStep(
        position: position.playUnchecked(move),
        move: move,
        mover: side,
      ),
      before: step == 0 ? before : [_lineAt(step)],
      after: after,
      opponentGlyph: step == 0 ? opponentGlyph : null,
    );
  }

  /// Eng yaxshi variantning [step] yurishdan boshlangan qismi.
  EngineLine _lineAt(int step) {
    final line = before.first;
    final mate = line.score.mate;
    return EngineLine(
      score: mate == null
          ? line.score
          : Score.mate(mate.sign * math.max(1, mate.abs() - step)),
      depth: line.depth,
      pv: line.pv.skip(2 * step).toList(),
    );
  }

  /// Navbatdagi takrorlash belgilangan nusxa. Yordamsiz topilmagan mashq
  /// ikki pog'ona orqaga qaytadi va ertaga yana chiqadi.
  Exercise solved({required bool clean, required DateTime now}) {
    final next = clean ? box + 1 : math.max(0, box - _setback);
    final days = clean && next < learnedBox ? _intervals[next] : 1;
    return _copyWith(
      box: next,
      due: next >= learnedBox
          ? null
          : DateTime(now.year, now.month, now.day + days),
      trainedAt: now,
      hidden: hidden,
    );
  }

  /// O'yin qayta tahlil qilinganda natijalar saqlanib qoladi.
  Exercise withProgressOf(Exercise other) => _copyWith(
    box: other.box,
    due: other.due,
    trainedAt: other.trainedAt,
    hidden: other.hidden,
  );

  Exercise withHidden(bool hidden) =>
      _copyWith(box: box, due: due, trainedAt: trainedAt, hidden: hidden);

  Exercise _copyWith({
    required int box,
    required DateTime? due,
    required DateTime? trainedAt,
    required bool hidden,
  }) => Exercise(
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
    lowOnTime: lowOnTime,
    box: box,
    due: due,
    trainedAt: trainedAt,
    hidden: hidden,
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
    if (lowOnTime) 'lowOnTime': true,
    'box': box,
    'due': ?due?.millisecondsSinceEpoch,
    'trainedAt': ?trainedAt?.millisecondsSinceEpoch,
    if (hidden) 'hidden': true,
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
      final trainedAt = json['trainedAt'];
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
        lowOnTime: json['lowOnTime'] == true,
        box: box,
        due: due is int ? DateTime.fromMillisecondsSinceEpoch(due) : null,
        trainedAt: trainedAt is int
            ? DateTime.fromMillisecondsSinceEpoch(trainedAt)
            : null,
        hidden: json['hidden'] == true,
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

/// Bir xil pozitsiyadagi xatolardan bittasini qoldiradi.
///
/// Odatda ishlangani qoladi, natijasi yo'qolmasin. Undan keyin o'ynalgan
/// o'yinda xato qaytarilgan bo'lsa, o'sha yangisi boshidan boshlanadi. Bittasi
/// olib tashlangan bo'lsa, hech biri chiqmaydi.
List<Exercise> uniqueExercises(Iterable<Exercise> exercises) {
  final groups = <String, List<Exercise>>{};
  for (final e in exercises) {
    (groups[e.positionKey] ??= []).add(e);
  }
  DateTime? trained(Exercise e) => e.trainedAt ?? e.due;
  return [
    for (final group in groups.values)
      if (!group.any((e) => e.hidden))
        group.reduce((a, b) {
          final newer = a.playedAt.isBefore(b.playedAt) ? b : a;
          final older = identical(newer, a) ? b : a;
          final newerTrained = trained(newer), olderTrained = trained(older);
          if (olderTrained == null) return newer;
          if (newerTrained != null) {
            return newerTrained.isBefore(olderTrained) ? older : newer;
          }
          return newer.playedAt.isAfter(olderTrained) ? newer : older;
        }),
  ];
}

/// Vaqtning shundan kam qismi qolsa, vaqt tanqisligi hisoblanadi.
const _lowTimeShare = 0.1;

/// [side] ning o'rganishga arziydigan xatolari.
List<Exercise> findExercises({
  required ChessGame game,
  required Side side,
  required List<GameStep> steps,
  required GameAnalysis analysis,
}) {
  final opponent = side == Side.white ? game.black : game.white;
  // Birinchi yurishdan keyingi vaqt boshlang'ich vaqtga deyarli teng.
  final startClock = steps
      .where((s) => s.mover == side)
      .firstOrNull
      ?.clock
      ?.inMilliseconds;
  bool isLow(Duration? clock) =>
      clock != null &&
      startClock != null &&
      game.speed != 'correspondence' &&
      clock.inMilliseconds < startClock * _lowTimeShare;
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
            lowOnTime: isLow(steps[i].clock),
          ),
  ];
}
