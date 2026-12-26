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
  final number =
      '${before.fullmoves}${before.turn == Side.white ? '.' : '...'}';
  final isError = review?.glyph.isError ?? false;
  final idea = isError ? null : ideas.where((i) => !i.kind.isQuiet).firstOrNull;
  return VideoMove(
    ply: ply,
    before: before,
    after: step.position,
    to: shownTarget(before, move),
    label: '$number ${step.san}',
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
