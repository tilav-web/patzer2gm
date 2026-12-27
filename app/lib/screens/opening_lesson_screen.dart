import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../l10n/strings.dart';
import '../openings/lesson_controller.dart';
import '../openings/opening_lessons.dart';
import '../openings/opening_text.dart';
import '../theme.dart';
import '../widgets/board_layout.dart';
import '../widgets/game_board.dart';
import '../widgets/glyph_badge.dart';

/// Bitta debyut: sababi, yurishlari bittalab va o'zi o'ynab ko'rish.
class OpeningLessonScreen extends StatefulWidget {
  const OpeningLessonScreen({
    super.key,
    required this.lesson,
    required this.settings,
  });

  final OpeningLesson lesson;
  final AppSettings settings;

  @override
  State<OpeningLessonScreen> createState() => _OpeningLessonScreenState();
}

class _OpeningLessonScreenState extends State<OpeningLessonScreen> {
  late final _c = LessonController(widget.lesson);
  late final _board = ChessboardController(game: _game());

  @override
  void initState() {
    super.initState();
    _c.addListener(_update);
  }

  @override
  void dispose() {
    _c.dispose();
    _board.dispose();
    super.dispose();
  }

  void _update() {
    _board.updatePosition(_game());
    if (_c.phase == LessonPhase.finished) {
      widget.settings.addLearnedOpening(widget.lesson);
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
    final text = context.strings.openingTexts[widget.lesson]!;
    return Scaffold(
      appBar: AppBar(title: Text(text.name)),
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
            info: _Info(controller: _c, text: text),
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
    return Row(
      children: [
        Expanded(child: LinearProgressIndicator(value: done / count)),
        const SizedBox(width: 12),
        Text(
          '$done/$count',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.controller, required this.text});

  final LessonController controller;
  final OpeningText text;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final strings = context.strings;
    final side = c.lesson.side == Side.white
        ? strings.youWhite
        : strings.youBlack;
    final sections = switch (c.phase) {
      LessonPhase.intro => [(strings.whyThisWay, text.why)],
      LessonPhase.study => [(c.step.title, text.moves[c.index])],
      LessonPhase.plan => [
        (strings.openingPlan, text.plan),
        (strings.openingCareful, text.careful),
      ],
      LessonPhase.finished => [
        (strings.openingDone, strings.openingDoneText),
        (strings.openingPlan, text.plan),
      ],
      LessonPhase.practice when c.isWrong => [
        (strings.notLessonMove, strings.notLessonMoveText),
      ],
      LessonPhase.practice when c.showsHint => [
        (
          strings.hint,
          '${strings.coach.suggestMove(c.step.before, c.step.move)}. '
              '${text.moves[c.index]}',
        ),
      ],
      LessonPhase.practice => [
        (
          c.isMyTurn ? strings.yourLessonMove : strings.opponentReplies,
          // Birinchi yurishdan keyin har yurishning sababi eslatiladi.
          c.done == null
              ? '$side. ${strings.repeatLesson}'
              : '${c.done!.title}: ${text.moves[c.index - 1]}',
        ),
      ],
    };
    final theme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, (title, body)) in sections.indexed) ...[
              if (i > 0) const SizedBox(height: 14),
              Text(title, style: theme.titleLarge),
              const SizedBox(height: 6),
              Text(body, style: theme.bodyLarge),
            ],
          ],
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.controller});

  final LessonController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final strings = context.strings;
    final (secondary, primary) = switch (c.phase) {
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
    Widget label(String text) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(text));
    return Row(
      spacing: 10,
      children: [
        if (secondary case final (String, VoidCallback) action)
          Expanded(
            child: OutlinedButton(
              onPressed: action.$2,
              child: label(action.$1),
            ),
          ),
        Expanded(
          child: FilledButton(onPressed: primary.$2, child: label(primary.$1)),
        ),
      ],
    );
  }
}
