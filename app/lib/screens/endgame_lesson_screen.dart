import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../endgames/endgame_controller.dart';
import '../endgames/endgame_lessons.dart';
import '../l10n/strings.dart';
import '../remote/telemetry.dart';
import '../theme.dart';
import '../widgets/board_layout.dart';
import '../widgets/game_board.dart';
import '../widgets/glyph_badge.dart';
import '../widgets/lesson_parts.dart';

/// Bitta endshpil: g'oyasi, namuna yo'l va Stockfish'ga qarshi mashq.
class EndgameLessonScreen extends StatefulWidget {
  const EndgameLessonScreen({
    super.key,
    required this.lesson,
    required this.services,
    this.times = const EndgameTimes(),
  });

  final EndgameLesson lesson;
  final AppServices services;
  final EndgameTimes times;

  @override
  State<EndgameLessonScreen> createState() => _EndgameLessonScreenState();
}

class _EndgameLessonScreenState extends State<EndgameLessonScreen> {
  late final _c = EndgameController(
    widget.lesson,
    engines: widget.services.engines,
    times: widget.times,
  );
  late final _visit = LessonVisit(widget.services.telemetry, widget.lesson);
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
        EndgamePhase.intro => 0,
        EndgamePhase.study => _c.index + 1,
        _ => _c.steps.length + 1,
      },
    );
    _c.dispose();
    _board.dispose();
    super.dispose();
  }

  void _update() {
    _board.updatePosition(_game());
    if (_c.phase == EndgamePhase.finished) {
      widget.services.settings.addLearnedEndgame(widget.lesson);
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
    EndgamePhase.study => {
      for (final (from, to) in _c.step.arrows)
        Arrow(color: ideaColor.withValues(alpha: 0.85), orig: from, dest: to),
    },
    EndgamePhase.practice => {
      ?moveArrow(_c.position, _c.hint, betterMoveColor),
      // Qaytarilgan yurish qaysi ekani ko'rinib tursin.
      if (_c.state == PracticeState.wrong)
        ?moveArrow(_c.position, _c.tried, dangerColor),
    },
    _ => const {},
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(context.strings.endgameTexts[widget.lesson]!.name),
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _c,
        builder: (context, _) => BoardLayout(
          top: _buildProgress(),
          board: (size) => GestureDetector(
            // O'z yurishida surish dona tortish bilan aralashib ketadi.
            onHorizontalDragEnd: _c.phase.index > EndgamePhase.careful.index
                ? null
                : _swipe,
            child: Chessboard(
              size: size,
              controller: _board,
              orientation: widget.lesson.side,
              onMove: (move, {viaDragAndDrop}) => _c.play(move),
              shapes: _shapes(),
              settings: ChessboardSettings(
                colorScheme: context.boardTheme.colors,
                enablePremoves: false,
                borderRadius: const BorderRadius.all(Radius.circular(8)),
              ),
            ),
          ),
          info: LessonInfo(_sections(context.strings)),
          actions: _buildActions(context.strings),
        ),
      ),
    ),
  );

  void _swipe(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < 0 && _c.phase != EndgamePhase.careful) _c.next();
    if (velocity > 0) _c.back();
  }

  Widget _buildProgress() {
    final count = _c.steps.length;
    // Mashqda necha yurish ketishi oldindan ma'lum emas.
    if (_c.phase == EndgamePhase.practice) {
      return widget.lesson.goal == EndgameGoal.draw
          ? LessonProgress(done: _c.played, count: EndgameController.holdMoves)
          : const SizedBox.shrink();
    }
    return LessonProgress(
      done: switch (_c.phase) {
        EndgamePhase.intro => 0,
        EndgamePhase.study => _c.index + 1,
        _ => count,
      },
      count: count,
    );
  }

  List<(String, String)> _sections(Strings strings) {
    final text = strings.endgameTexts[widget.lesson]!;
    final goal = widget.lesson.goal;
    final side = widget.lesson.side == Side.white
        ? strings.youWhite
        : strings.youBlack;
    final task = '${strings.endgameGoal(goal)}. $side.';
    return switch (_c.phase) {
      EndgamePhase.intro => [
        (strings.mainIdea, text.why),
        (strings.endgameGoal(goal), '$side.'),
      ],
      EndgamePhase.study => [
        (
          _c.step.title,
          _c.isOwnStep
              ? text.moves[_c.textIndex]
              : strings.endgameReplied(
                  strings.coach.describeMove(_c.step.before, _c.step.move),
                ),
        ),
      ],
      EndgamePhase.careful => [
        (strings.openingCareful, text.careful),
        (strings.playEngine, strings.endgameFreeMoves),
      ],
      EndgamePhase.finished => [
        (strings.endgameDone(goal), strings.endgameDoneText(_c.played)),
      ],
      EndgamePhase.practice => switch (_c.state) {
        PracticeState.wrong => [
          (strings.findBetter, _slip(strings)),
          (strings.openingCareful, text.careful),
        ],
        PracticeState.drawn => [
          (strings.endgameDrawn, strings.endgameDrawnText),
          (strings.mainIdea, text.why),
        ],
        PracticeState.failed => [(strings.engineFailed, strings.coachFailed)],
        PracticeState.checking => [(strings.checkingMove, task)],
        PracticeState.replying => [(strings.opponentReplies, task)],
        PracticeState.thinking when _c.hint != null => [
          (strings.hint, strings.coach.suggestMove(_c.position, _c.hint!)),
          (strings.mainIdea, text.why),
        ],
        PracticeState.thinking => [
          (
            strings.yourLessonMove,
            goal == EndgameGoal.draw
                ? '$task ${strings.endgameHold(_c.played, EndgameController.holdMoves)}'
                : task,
          ),
          (strings.mainIdea, text.why),
        ],
      },
    };
  }

  String _slip(Strings strings) {
    if (widget.lesson.goal == EndgameGoal.draw) return strings.drawSlip;
    final tried = _c.tried;
    return tried != null && _c.position.playUnchecked(tried).isStalemate
        ? strings.stalemateSlip
        : strings.winSlip;
  }

  Widget _buildActions(Strings strings) => switch (_c.phase) {
    EndgamePhase.intro => LessonActions(
      primary: (strings.startLesson, _c.next),
    ),
    EndgamePhase.study => LessonActions(
      secondary: (strings.previous, _c.back),
      primary: (strings.next, _c.next),
    ),
    EndgamePhase.careful => LessonActions(
      secondary: (strings.previous, _c.back),
      primary: (strings.tryYourself, _c.startPractice),
    ),
    EndgamePhase.practice => LessonActions(
      secondary: (strings.backToLesson, _c.back),
      primary: switch (_c.state) {
        PracticeState.drawn => (strings.tryAgain, _c.startPractice),
        PracticeState.failed => (strings.tryAgain, _c.retry),
        _ => (strings.hint, _c.isMyTurn && _c.hint == null ? _c.askHint : null),
      },
    ),
    EndgamePhase.finished => LessonActions(
      secondary: (strings.tryAgain, _c.startPractice),
      primary: (strings.finish, () => Navigator.of(context).pop()),
    ),
  };
}
