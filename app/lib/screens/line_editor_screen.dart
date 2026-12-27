import 'dart:math' as math;

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../game_controller.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../video/video_moves.dart';
import '../video/video_script.dart';
import '../widgets/drawing_board.dart';
import '../widgets/game_board.dart';

/// Video uchun o'z variantini tuzish: o'yinning istalgan joyidan boshlab
/// ikkala tomon uchun yuriladi. Tayyor bo'lsa, `List<VideoMove>` qaytaradi.
class LineEditorScreen extends StatefulWidget {
  const LineEditorScreen({
    super.key,
    required this.controller,
    required this.orientation,
    this.line = const [],
  });

  final GameController controller;
  final Side orientation;

  /// Avval tuzilgan variant.
  final List<VideoMove> line;

  @override
  State<LineEditorScreen> createState() => _LineEditorScreenState();
}

class _LineEditorScreenState extends State<LineEditorScreen> {
  late final List<VideoMove> _line = [...widget.line];

  /// Variant o'yinning shu yurishidan keyin boshlanadi.
  late int _startPly = widget.line.isEmpty
      ? widget.controller.ply
      : widget.line.first.ply - 1;
  late final _board = ChessboardController(game: _game());

  Position get _position =>
      _line.lastOrNull?.after ?? widget.controller.steps[_startPly].position;

  bool get _canGoBack => _line.isNotEmpty || _startPly > 0;

  /// Variant boshlangach, o'yin bo'ylab oldinga yurib bo'lmaydi.
  bool get _canGoForward =>
      _line.isEmpty && _startPly < widget.controller.lastPly;

  @override
  void dispose() {
    _board.dispose();
    super.dispose();
  }

  GameData _game() {
    final position = _position;
    return GameData(
      fen: position.fen,
      lastMove: shownLastMove(
        position,
        _line.isEmpty
            ? widget.controller.steps[_startPly].move
            : _line.last.move,
      ),
      playerSide: PlayerSide.both,
      sideToMove: position.turn,
      validMoves: makeLegalMoves(position),
      kingSquareInCheck: position.isCheck
          ? position.board.kingOf(position.turn)
          : null,
    );
  }

  void _change(VoidCallback change) {
    setState(change);
    _board.updatePosition(_game());
  }

  void _play(Move move) => _change(
    () => _line.add(
      lineMove(_startPly + _line.length + 1, _position, move, context.strings),
    ),
  );

  void _back() {
    if (!_canGoBack) return;
    _change(() => _line.isEmpty ? _startPly-- : _line.removeLast());
  }

  void _forward() {
    if (_canGoForward) _change(() => _startPly++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.lineTitle)),
    body: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): _back,
        const SingleActivator(LogicalKeyboardKey.arrowRight): _forward,
      },
      child: Focus(
        autofocus: true,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(builder: (_, box) => _buildBody(box)),
          ),
        ),
      ),
    ),
  );

  Widget _buildBody(BoxConstraints box) {
    const gap = 16.0;
    final wide =
        box.maxWidth >= wideBreakpoint || box.maxWidth > box.maxHeight * 1.2;
    final panelWidth = (box.maxWidth * 0.38).clamp(260.0, 420.0);
    final size = wide
        ? math.min(box.maxWidth - panelWidth - gap, box.maxHeight)
        : math.min(box.maxWidth, box.maxHeight * 0.6);
    final board = DrawingBoard(
      orientation: widget.orientation,
      position: _position.fen,
      builder: (drawn) => Chessboard(
        size: size,
        controller: _board,
        orientation: widget.orientation,
        onMove: (move, {viaDragAndDrop}) => _play(move),
        shapes: drawn,
        settings: ChessboardSettings(
          colorScheme: context.boardTheme.colors,
          enablePremoves: false,
          borderRadius: const BorderRadius.all(Radius.circular(8)),
        ),
      ),
    );
    final panel = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.topLeft,
            child: SingleChildScrollView(
              // Uzun variantda ham oxirgi yurish ko'rinib turadi.
              reverse: _line.isNotEmpty,
              child: _buildText(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        _buildActions(),
      ],
    );
    return wide
        ? Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              board,
              const SizedBox(width: gap),
              SizedBox(width: panelWidth, height: box.maxHeight, child: panel),
            ],
          )
        : Column(
            children: [
              board,
              const SizedBox(height: 10),
              Expanded(child: panel),
            ],
          );
  }

  Widget _buildText() {
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    if (_line.isNotEmpty) return Text(lineText(_line), style: text.titleMedium);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.lineHint, style: text.bodyLarge),
        const SizedBox(height: 6),
        Text(
          _startPly == 0
              ? strings.lineFromStart
              : strings.lineFrom(
                  moveLabel(
                    widget.controller.steps[_startPly - 1].position,
                    widget.controller.steps[_startPly].san!,
                  ),
                ),
          style: text.bodySmall,
        ),
      ],
    );
  }

  Widget _buildActions() {
    final strings = context.strings;
    const constraints = BoxConstraints(minWidth: 48, minHeight: 48);
    return Row(
      children: [
        IconButton.filledTonal(
          tooltip: strings.previousMove,
          constraints: constraints,
          icon: const Icon(Icons.chevron_left),
          onPressed: _canGoBack ? _back : null,
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: strings.nextMove,
          constraints: constraints,
          icon: const Icon(Icons.chevron_right),
          onPressed: _canGoForward ? _forward : null,
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: strings.lineClear,
          constraints: constraints,
          icon: const Icon(Icons.delete_outline),
          onPressed: _line.isEmpty ? null : () => _change(_line.clear),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton(
            onPressed: _line.isEmpty
                ? null
                : () => Navigator.of(context).pop(_line),
            child: Text(strings.lineDone),
          ),
        ),
      ],
    );
  }
}
