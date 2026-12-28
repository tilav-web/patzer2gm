import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../puzzles/puzzle.dart';
import '../puzzles/puzzle_controller.dart';
import '../theme.dart';
import '../widgets/board_layout.dart';
import '../widgets/drawing_board.dart';
import '../widgets/game_board.dart';
import '../widgets/glyph_badge.dart';
import '../widgets/idea_text.dart';
import '../widgets/lesson_parts.dart';

/// Boshqotirmalarni bittalab yechish.
class PuzzleScreen extends StatefulWidget {
  const PuzzleScreen({
    super.key,
    required this.services,
    required this.title,
    required this.puzzles,
    this.day,
  });

  final AppServices services;
  final String title;
  final List<Puzzle> puzzles;

  /// Kun boshqotirmasi bo'lsa, qaysi kunniki.
  final DateTime? day;

  @override
  State<PuzzleScreen> createState() => _PuzzleScreenState();
}

class _PuzzleScreenState extends State<PuzzleScreen> {
  late final _c = PuzzleController(
    widget.puzzles,
    store: widget.services.puzzles,
    telemetry: widget.services.telemetry,
    day: widget.day,
  );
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

  void _update() => _board.updatePosition(_game());

  GameData _game() {
    final (position, move) = _c.board;
    final solving = _c.phase == PuzzlePhase.solving;
    return GameData(
      fen: position.fen,
      lastMove: shownLastMove(position, move),
      playerSide: !solving
          ? PlayerSide.none
          : position.turn == Side.white
          ? PlayerSide.white
          : PlayerSide.black,
      sideToMove: position.turn,
      validMoves: solving ? makeLegalMoves(position) : const {},
      kingSquareInCheck: position.isCheck
          ? position.board.kingOf(position.turn)
          : null,
    );
  }

  Set<Shape> _shapes() {
    if (_c.showsHint) {
      final move = _c.puzzle.moveAt(_c.step);
      return {
        if (move is NormalMove) Circle(color: betterMoveColor, orig: move.from),
      };
    }
    final guess = _c.guess;
    return {
      if (guess != null)
        glyphShape(
          shownTarget(_c.position, guess),
          _c.phase == PuzzlePhase.wrong ? MoveGlyph.mistake : MoveGlyph.best,
        ),
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _c,
        builder: (context, _) => BoardLayout(
          top: _buildTop(),
          board: (size) => DrawingBoard(
            orientation: _c.puzzle.side,
            position: _c.board.$1.fen,
            builder: (drawn) => Chessboard(
              size: size,
              controller: _board,
              orientation: _c.puzzle.side,
              onMove: (move, {viaDragAndDrop}) => _c.play(move),
              shapes: {..._shapes(), ...drawn},
              settings: ChessboardSettings(
                colorScheme: context.boardTheme.colors,
                enablePremoves: false,
                borderRadius: const BorderRadius.all(Radius.circular(8)),
              ),
            ),
          ),
          info: _Info(controller: _c),
          actions: _buildActions(),
        ),
      ),
    ),
  );

  Widget _buildTop() => Row(
    children: [
      Expanded(
        child: Text(
          context.strings.sideToMove(_c.puzzle.side),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      Text(context.strings.puzzleRating(_c.puzzle.rating)),
    ],
  );

  Widget _buildActions() {
    final strings = context.strings;
    final phase = _c.phase;
    final canReveal =
        phase == PuzzlePhase.solving || phase == PuzzlePhase.wrong;
    return LessonActions(
      secondary: phase == PuzzlePhase.solved
          ? null
          : (strings.showAnswer, canReveal ? _c.reveal : null),
      primary: switch (phase) {
        PuzzlePhase.wrong => (strings.tryAgain, _c.retry),
        PuzzlePhase.solved when _c.isLast => (
          strings.finish,
          () => Navigator.of(context).pop(),
        ),
        PuzzlePhase.solved => (strings.next, _c.next),
        _ => (
          strings.hint,
          phase == PuzzlePhase.solving && !_c.showsHint ? _c.showHint : null,
        ),
      },
    );
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.controller});

  final PuzzleController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final puzzle = c.puzzle;
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    final (
      MoveGlyph? glyph,
      String title,
      List<Widget> body,
    ) = switch (c.phase) {
      PuzzlePhase.opponent when c.guess != null => (
        MoveGlyph.best,
        strings.correct,
        [Text(strings.opponentThinking, style: text.bodyLarge)],
      ),
      PuzzlePhase.opponent || PuzzlePhase.solving => (
        null,
        c.step > 0 ? strings.findNext : strings.findWinning,
        [if (c.showsHint) Text(_hint(strings), style: text.bodyLarge)],
      ),
      PuzzlePhase.wrong => (
        MoveGlyph.mistake,
        strings.puzzleWrong,
        [Text(strings.puzzleWrongText, style: text.bodyLarge)],
      ),
      PuzzlePhase.showing || PuzzlePhase.solved => (
        MoveGlyph.best,
        c.isRevealed
            ? strings.rightAnswer
            : c.board.$1.isCheckmate
            ? strings.foundMate
            : strings.foundBest,
        [
          for (var i = 0; i <= c.step; i++)
            Text(
              '${i + 1}. ${strings.coach.suggestMove(puzzle.positionAt(i), _shown(i))}',
              style: text.bodyLarge,
            ),
          if (c.phase == PuzzlePhase.solved) ..._explain(context),
        ],
      ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (glyph != null) ...[
                  GlyphBadge(glyph, size: 30),
                  const SizedBox(width: 10),
                ],
                Expanded(child: Text(title, style: text.titleLarge)),
              ],
            ),
            if (body.isNotEmpty) const SizedBox(height: 8),
            ...body,
          ],
        ),
      ),
    );
  }

  /// Foydalanuvchi boshqa yurish bilan mat qo'ygan bo'lishi mumkin.
  Move _shown(int step) => step == controller.step && controller.guess != null
      ? controller.guess!
      : controller.puzzle.moveAt(step);

  String _hint(Strings strings) {
    final puzzle = controller.puzzle;
    if (controller.step == 0) {
      if (puzzle.hint case final hint?) return hint.of(strings);
    }
    final move = puzzle.moveAt(controller.step);
    final role = move is NormalMove
        ? controller.position.board.roleAt(move.from)
        : null;
    return role == null ? '' : strings.coach.pieceHint(role);
  }

  /// Admin yozgan sabab, bo'lmasa doskadan topilgani va mavzulari.
  List<Widget> _explain(BuildContext context) {
    final puzzle = controller.puzzle;
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    if (puzzle.why case final why?) {
      return [
        const SizedBox(height: 8),
        Text(why.of(strings), style: text.bodyLarge),
      ];
    }
    return [
      IdeaTexts(puzzle.ideas, mine: true),
      for (final theme in puzzle.themes) ...[
        const SizedBox(height: 10),
        Text(strings.puzzleTheme(theme).$1, style: text.titleSmall),
        Text(strings.puzzleTheme(theme).$2),
      ],
    ];
  }
}
