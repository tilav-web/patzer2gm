import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../openings/lesson_controller.dart';
import '../openings/opening_lessons.dart';
import '../remote/telemetry.dart';
import '../theme.dart';
import '../widgets/board_layout.dart';
import '../widgets/game_board.dart';
import '../widgets/glyph_badge.dart';
import '../widgets/lesson_parts.dart';

/// Bitta debyut: sababi, yurishlari bittalab va o'zi o'ynab ko'rish.
class OpeningLessonScreen extends StatefulWidget {
  const OpeningLessonScreen({
    super.key,
    required this.lesson,
    required this.services,
  });

  final OpeningLesson lesson;
  final AppServices services;

  @override
  State<OpeningLessonScreen> createState() => _OpeningLessonScreenState();
}

class _OpeningLessonScreenState extends State<OpeningLessonScreen> {
  late final _c = LessonController(widget.lesson);
  late final _visit = LessonVisit(widget.services.telemetry, widget.lesson.id);
  late final _board = ChessboardController(game: _game());

  @override
  void initState() {
    super.initState();
    _c.addListener(_update);
    _visit;
  }

  @override
  void dispose() {
    _visit.leave(
      step: switch (_c.phase) {
        LessonPhase.intro => 0,
        LessonPhase.study => _c.index + 1,
        _ => _c.steps.length + 1,
      },
    );
    _c.dispose();
    _board.dispose();
    super.dispose();
  }

  void _update() {
    _board.updatePosition(_game());
    if (_c.phase == LessonPhase.finished) {
      widget.services.settings.addLearnedOpening(widget.lesson.id);
      _visit.finish();
    }
  }

  GameData _game() {
    final (position, move) = _c.board;
    return GameData(
      fen: position.fen,
      lastMove: shownLastMove(position, move),
      playerSide: !_c.isMyTurn
          ? PlayerSide.none
          : position.turn == Side.white
          ? PlayerSide.white
          : PlayerSide.black,
      sideToMove: position.turn,
      validMoves: _c.isMyTurn ? makeLegalMoves(position) : const {},
      kingSquareInCheck: position.isCheck
          ? position.board.kingOf(position.turn)
          : null,
    );
  }

  Set<Shape> _shapes() => switch (_c.phase) {
    LessonPhase.study => {
      for (final (from, to) in _c.step.arrows)
        Arrow(color: ideaColor.withValues(alpha: 0.85), orig: from, dest: to),
    },
    LessonPhase.practice when _c.isMyTurn && _c.showsHint => {
      ?moveArrow(_c.step.before, _c.step.move, betterMoveColor),
    },
    _ => const {},
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.lesson.name.of(context.strings))),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _c,
          builder: (context, _) => BoardLayout(
            top: _Progress(controller: _c),
            board: (size) => GestureDetector(
              // O'z yurishida surish dona tortish bilan aralashib ketadi.
              onHorizontalDragEnd: _c.phase == LessonPhase.practice
                  ? null
                  : _swipe,
              child: Chessboard(
                size: size,
                controller: _board,
                orientation: widget.lesson.side,
                onMove: (move, {viaDragAndDrop}) {
                  _c.play(move);
                  // Darsdagi yurish bo'lmasa, dona joyiga qaytadi.
                  if (_c.isWrong) _board.updatePosition(_game());
                },
                shapes: _shapes(),
                settings: ChessboardSettings(
                  colorScheme: context.boardTheme.colors,
                  enablePremoves: false,
                  borderRadius: const BorderRadius.all(Radius.circular(8)),
                ),
              ),
            ),
            info: _Info(controller: _c),
            actions: _Actions(controller: _c),
          ),
        ),
      ),
    );
  }

  void _swipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < 0 && _c.phase.index < LessonPhase.plan.index) _c.next();
    if (velocity > 0) _c.back();
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.controller});

  final LessonController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final count = c.steps.length;
    final done = switch (c.phase) {
      LessonPhase.intro => 0,
      LessonPhase.study => c.index + 1,
      LessonPhase.practice => c.index,
      LessonPhase.plan || LessonPhase.finished => count,
    };
    return LessonProgress(done: done, count: count);
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.controller});

  final LessonController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final strings = context.strings;
    final lesson = c.lesson;
    String reason(LessonStep step) => step.text!.of(strings);
    final side = c.lesson.side == Side.white
        ? strings.youWhite
        : strings.youBlack;
    final sections = switch (c.phase) {
      LessonPhase.intro => [(strings.whyThisWay, lesson.why.of(strings))],
      LessonPhase.study => [(c.step.title, reason(c.step))],
      LessonPhase.plan => [
        (strings.openingPlan, lesson.plan.of(strings)),
        (strings.openingCareful, lesson.careful.of(strings)),
      ],
      LessonPhase.finished => [
        (strings.openingDone, strings.openingDoneText),
        (strings.openingPlan, lesson.plan.of(strings)),
      ],
      LessonPhase.practice when c.isWrong => [
        (strings.notLessonMove, strings.notLessonMoveText),
      ],
      LessonPhase.practice when c.showsHint => [
        (
          strings.hint,
          '${strings.coach.suggestMove(c.step.before, c.step.move)}. '
              '${reason(c.step)}',
        ),
      ],
      LessonPhase.practice => [
        (
          c.isMyTurn ? strings.yourLessonMove : strings.opponentReplies,
          // Birinchi yurishdan keyin har yurishning sababi eslatiladi.
          c.done == null
              ? '$side. ${strings.repeatLesson}'
              : '${c.done!.title}: ${reason(c.done!)}',
        ),
      ],
    };
    return LessonInfo(sections);
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.controller});

  final LessonController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final strings = context.strings;
    final (
      (String, VoidCallback)? secondary,
      (String, VoidCallback?) primary,
    ) = switch (c.phase) {
      LessonPhase.intro => (null, (strings.startLesson, c.next)),
      LessonPhase.study => ((strings.previous, c.back), (strings.next, c.next)),
      LessonPhase.plan => (
        (strings.previous, c.back),
        (strings.tryYourself, c.startPractice),
      ),
      LessonPhase.practice => (
        (strings.backToLesson, c.back),
        (strings.hint, c.isMyTurn && !c.showsHint ? c.showHint : null),
      ),
      LessonPhase.finished => (
        (strings.tryAgain, c.startPractice),
        (strings.finish, () => Navigator.of(context).pop()),
      ),
    };
    return LessonActions(secondary: secondary, primary: primary);
  }
}
