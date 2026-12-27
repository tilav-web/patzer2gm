import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../formatting.dart';
import '../game_controller.dart';
import '../theme.dart';
import 'drawing_board.dart';
import 'eval_bar.dart';
import 'glyph_badge.dart';

/// Dona yetib boradigan katak. Rokirovka "shoh ruxni oladi" deb yoziladi:
/// bunda shoh boradigan katak.
Square shownTarget(Position before, Move move) {
  final to = move.to;
  if (move is! NormalMove || before.board.sideAt(to) != before.turn) return to;
  return Square.fromCoords(to > move.from ? File.g : File.c, to.rank);
}

/// Taxtada bo'yab ko'rsatiladigan oxirgi yurish. [after] yurishdan keyingi holat.
/// Rokirovkada ruxning eski katagi emas, shoh turgan katak bo'yaladi.
Move? shownLastMove(Position after, Move? move) {
  if (move is! NormalMove || after.board.pieceAt(move.to) != null) return move;
  final king = after.board.kingOf(after.turn.opposite);
  return king == null ? move : NormalMove(from: move.from, to: king);
}

/// Yurish chizig'i. Yurish bo'lmasa `null`.
Arrow? moveArrow(Position position, Move? move, Color color) {
  if (move is! NormalMove) return null;
  final to = shownTarget(position, move);
  if (to == move.from) return null;
  return Arrow(color: color.withValues(alpha: 0.8), orig: move.from, dest: to);
}

/// Yurish g'oyasini ko'rsatadigan chiziqlar.
Set<Shape> ideaArrows(List<MoveIdea> ideas, {Color color = ideaColor}) => {
  for (final idea in ideas)
    for (final (from, to) in idea.arrows)
      Arrow(color: color.withValues(alpha: 0.85), orig: from, dest: to),
};

/// Katak burchagidagi yurish belgisi.
CustomShape glyphShape(Square square, MoveGlyph glyph) => CustomShape(
  orig: square,
  child: Align(
    alignment: Alignment.topRight,
    child: FractionallySizedBox(
      widthFactor: 0.45,
      heightFactor: 0.45,
      child: FittedBox(child: GlyphBadge(glyph)),
    ),
  ),
);

/// Doska, baho ustuni va ikkala o'yinchi. O'ngga-chapga surilsa, yurish
/// almashadi.
class GameBoard extends StatelessWidget {
  const GameBoard({
    super.key,
    required this.controller,
    required this.orientation,
    required this.maxWidth,
    required this.maxHeight,
  });

  /// Telefonda pastroq: joy izohga kerak.
  static double playerHeight({required bool compact}) => compact ? 28 : 36;
  static const _gap = 8.0;

  final GameController controller;
  final Side orientation;
  final double maxWidth;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    // Kichik ekranda har bir piksel donalarga beriladi.
    final compact = maxWidth < 600;
    final barWidth = compact ? 10.0 : 18.0;
    final size = math.max(
      0.0,
      math.min(
        maxWidth - barWidth - _gap,
        maxHeight - 2 * playerHeight(compact: compact),
      ),
    );
    final preview = controller.preview;
    final shown = preview?.step ?? controller.step;
    final fen = shown.position.fen;
    final border = compact ? null : const BoardBorder(color: pine, width: 18);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        EvalBar(
          score: controller.analysis?.scoreAt(controller.ply),
          orientation: orientation,
          height: size,
          width: barWidth,
        ),
        const SizedBox(width: _gap),
        SizedBox(
          width: size,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Player(
                controller: controller,
                side: orientation.opposite,
                height: playerHeight(compact: compact),
              ),
              GestureDetector(
                onHorizontalDragEnd: (details) {
                  final velocity = details.primaryVelocity ?? 0;
                  if (velocity < 0) controller.next();
                  if (velocity > 0) controller.previous();
                },
                child: DrawingBoard(
                  orientation: orientation,
                  position: fen,
                  border: border?.width ?? 0,
                  builder: (drawn) => StaticChessboard(
                    size: size,
                    orientation: orientation,
                    fen: fen,
                    lastMove: shownLastMove(shown.position, shown.move),
                    shapes: {
                      if (preview == null)
                        ..._shapes()
                      else
                        ..._previewShapes(preview),
                      ...drawn,
                    },
                    settings: StaticChessboardSettings(
                      colorScheme: context.boardTheme.colors,
                      enableCoordinates: true,
                      border: border,
                    ),
                  ),
                ),
              ),
              _Player(
                controller: controller,
                side: orientation,
                height: playerHeight(compact: compact),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Izohning ochiq qismiga tegishli chiziqlar: ortiqchasi chalg'itadi.
  /// Bo'sh bo'lsa, umumiy manzara chiziladi.
  Set<Shape> _pageShapes(MoveReview review, GameStep step) {
    final before = controller.steps[controller.ply - 1].position;
    switch (controller.page) {
      case ReviewPage.what:
        return {
          ..._insightShapes([?controller.mainInsight]),
          ..._chainShapes(controller.chain, before),
        };
      case ReviewPage.tip:
        return const {};
      case ReviewPage.why:
        final story = controller.story;
        if (story.cause case final cause?) {
          final square = cause.kind == CauseKind.ignoredMate
              ? null
              : cause.square;
          return {
            // Hujumchidan nishonga.
            ?moveArrow(step.position, review.replyMove, dangerColor),
            if (square != null)
              Circle(color: dangerColor.withValues(alpha: 0.9), orig: square),
            // Ketgan himoyachi yoki to'siq qayerdan ketgani.
            if (cause.kind == CauseKind.leftDefence ||
                cause.kind == CauseKind.openedLine)
              ?moveArrow(before, step.move, playedMoveColor),
          };
        }
        if (controller.whyInsights case final insights
            when insights.isNotEmpty) {
          return _insightShapes(insights);
        }
        final factor = story.gained?.factor;
        final mover = step.mover!;
        return {
          if (factor == Factor.center)
            for (final square in const [
              Square.d4,
              Square.e4,
              Square.d5,
              Square.e5,
            ])
              Circle(color: ideaColor.withValues(alpha: 0.9), orig: square),
          if (factor == Factor.kingDanger)
            if (step.position.board.kingOf(mover) case final king?)
              Circle(color: dangerColor.withValues(alpha: 0.9), orig: king),
          ...ideaArrows(controller.ideas),
        };
      case ReviewPage.better:
        return {
          ?moveArrow(before, review.bestMove, betterMoveColor),
          ...ideaArrows(controller.betterIdeas),
        };
      case ReviewPage.reply:
        return {
          ?moveArrow(step.position, review.replyMove, replyMoveColor),
          ...ideaArrows([
            for (final idea in findIdeas(step.position, review.replyMove!))
              if (idea.kind == IdeaKind.fork) idea,
            ...controller.replyIdeas,
          ]),
        };
    }
  }

  /// Ko'rsatilayotgan yurish va uning maqsadi.
  Set<Shape> _previewShapes(LinePreview preview) => {
    ?moveArrow(
      preview.before,
      preview.step.move,
      preview.index.isEven ? betterMoveColor : replyMoveColor,
    ),
    ...ideaArrows(preview.line.ideas(preview.index).take(1).toList()),
  };

  /// Oqibat qizil, uni to'xtatadigan yurish yashil.
  Set<Shape> _chainShapes(Chain chain, Position before) => {
    if (chain.loss ?? chain.chance case final gain?) ...{
      if (gain.path.firstOrNull case final first?)
        ?moveArrow(
          first.before,
          first.move,
          chain.loss == null ? betterMoveColor : dangerColor,
        ),
      Circle(color: dangerColor.withValues(alpha: 0.9), orig: gain.square),
    },
    if (chain.help case final help?)
      ?moveArrow(before, help.move, betterMoveColor),
  };

  /// Xato sababi: raqib zarbasi qizil, boy berilgan yurish yashil.
  Set<Shape> _insightShapes(List<Insight> insights) => {
    for (final insight in insights) ...[
      for (final (from, to) in insight.arrows)
        Arrow(
          color: switch (insight.kind) {
            InsightKind.missedIdea ||
            InsightKind.laterChance ||
            InsightKind.missedShelter ||
            InsightKind.missedCentre ||
            InsightKind.bringOut ||
            InsightKind.kingForward ||
            InsightKind.wrongRecapture ||
            InsightKind.missedQueenTrade ||
            InsightKind.missedRookTrade ||
            InsightKind.pressure ||
            InsightKind.preparesCentre ||
            InsightKind.protects ||
            InsightKind.betterPlan ||
            InsightKind.doubledPawns => betterMoveColor,
            _ => dangerColor,
          },
          orig: from,
          dest: to,
        ),
      for (final square in insight.squares)
        Circle(color: dangerColor.withValues(alpha: 0.9), orig: square),
    ],
  };

  /// Yurish belgisi, eng yaxshi javob (ko'k), kuchliroq variant (yashil) va
  /// foydalanuvchi aslida qilgan yurish (to'q sariq).
  Set<Shape> _shapes() {
    final review = controller.review;
    if (review == null) return const {};
    final step = controller.step;
    final badge = glyphShape(
      shownTarget(controller.steps[controller.ply - 1].position, step.move!),
      review.glyph,
    );
    final focused = _pageShapes(review, step);
    if (focused.isNotEmpty) return {...focused, badge};
    if (controller.showsIdeas) {
      return {...ideaArrows(controller.ideas), badge};
    }
    final reply = moveArrow(step.position, review.replyMove, replyMoveColor);
    final playedPly = controller.playedPly;
    final played = playedPly == null
        ? null
        : moveArrow(
            controller.steps[playedPly - 1].position,
            controller.steps[playedPly].move,
            playedMoveColor,
          );
    return {
      ?reply,
      // Vilkada nima nishonga olinishi ham ko'rinadi.
      if (review.reason?.kind == ReasonKind.fork)
        ...ideaArrows([
          for (final idea in findIdeas(step.position, review.replyMove!))
            if (idea.kind == IdeaKind.fork) idea,
        ], color: replyMoveColor),
      // Raqibga tavsiya chizilmaydi: uni o'zinikidan ajratib bo'lmaydi.
      if (controller.isMine(controller.ply) && controller.showsBetterMove)
        ?moveArrow(
          controller.steps[controller.ply - 1].position,
          review.bestMove,
          betterMoveColor,
        ),
      // Tavsiya bilan bir xil yurish ustiga ikkinchi chiziq chizilmaydi.
      if (played?.orig != reply?.orig || played?.dest != reply?.dest) ?played,
      badge,
    };
  }
}

class _Player extends StatelessWidget {
  const _Player({
    required this.controller,
    required this.side,
    required this.height,
  });

  final GameController controller;
  final Side side;
  final double height;

  @override
  Widget build(BuildContext context) {
    final game = controller.game;
    final player = side == Side.white ? game.white : game.black;
    final colors = Theme.of(context).colorScheme;
    // Shu paytgacha qolgan vaqt; tomon hali yurmagan bo'lsa ko'rsatilmaydi.
    Duration? clock;
    for (var i = controller.ply; i > 0 && clock == null; i--) {
      if (controller.steps[i].mover == side) clock = controller.steps[i].clock;
    }
    return SizedBox(
      height: height,
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: side == Side.white
                  ? Colors.white
                  : const Color(0xFF222222),
              border: Border.all(color: colors.outline),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              [
                context.strings.playerName(player),
                if (player.rating case final rating?) '($rating)',
                if (side == controller.userSide) '· ${context.strings.you}',
              ].join(' '),
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          if (clock != null)
            Text(
              formatClock(clock),
              style: const TextStyle(
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}
