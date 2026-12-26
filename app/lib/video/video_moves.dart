import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';

import '../game_controller.dart';
import '../l10n/strings.dart';
import '../widgets/game_board.dart';
import 'video_script.dart';

/// O'yindagi barcha yurishlar, tomoshabinga tushunarli yozuvlar bilan.
List<VideoMove> videoMoves(GameController controller, Strings strings) {
  final steps = controller.steps;
  final analysis = controller.analysis;
  return [
    for (var ply = 1; ply < steps.length; ply++)
      _move(
        ply,
        steps[ply - 1].position,
        steps[ply],
        analysis?.reviews[ply],
        controller.ideasAt(ply),
        analysis?.scoreAt(ply),
        strings,
      ),
  ];
}

/// Foydalanuvchi o'zi tuzgan variantdagi yurish. Bahosi yo'q.
VideoMove lineMove(int ply, Position before, Move move, Strings strings) {
  final normal = before.normalizeMove(move);
  final (after, san) = before.makeSan(normal);
  return VideoMove(
    ply: ply,
    before: before,
    after: after,
    move: normal,
    to: shownTarget(before, normal),
    label: moveLabel(before, san),
    title: after.isCheckmate ? strings.videoMate : null,
  );
}

/// `12. Nf3` yoki `12... Nf6`.
String moveLabel(Position before, String san) =>
    '${before.fullmoves}${before.turn == Side.white ? '.' : '...'} $san';

/// Variant bitta qatorda: `12. Nf3 Nf6 13. d4`.
String lineText(List<VideoMove> line) => [
  for (final (i, move) in line.indexed)
    i > 0 && move.before.turn == Side.black
        ? move.label.split(' ').last
        : move.label,
].join(' ');

VideoMove _move(
  int ply,
  Position before,
  GameStep step,
  MoveReview? review,
  List<MoveIdea> ideas,
  Score? score,
  Strings strings,
) {
  final move = step.move!;
  final isError = review?.glyph.isError ?? false;
  final idea = isError ? null : ideas.where((i) => !i.kind.isQuiet).firstOrNull;
  return VideoMove(
    ply: ply,
    before: before,
    after: step.position,
    move: move,
    to: shownTarget(before, move),
    label: moveLabel(before, step.san!),
    glyph: review?.glyph,
    title: step.position.isCheckmate
        ? strings.videoMate
        : review == null
        ? null
        : strings.coach.glyphTitle(review.glyph),
    caption: switch (review) {
      _ when step.position.isCheckmate => null,
      null => null,
      MoveReview(reason: final reason?) => strings.coach.mistakeKind(
        reason.kind,
      ),
      _ when idea != null => strings.coach.idea(idea, mine: null),
      MoveReview(glyph: MoveGlyph.brilliant) => strings.videoSacrifice,
      _ => null,
    },
    arrows: idea?.arrows ?? const [],
    whitePercent: score == null ? null : winPercent(score, Side.white),
  );
}
