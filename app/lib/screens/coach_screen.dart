import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../coach_controller.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/drawing_board.dart';
import '../widgets/game_board.dart';
import '../widgets/game_list.dart';
import '../widgets/glyph_badge.dart';
import '../widgets/idea_text.dart';

/// [game] ni ustoz bilan o'ynashni boshlaydi. Tugamagan o'yin bo'lsa, u
/// o'chishini oldin so'raydi.
Future<void> openCoach(
  BuildContext context, {
  required AppServices services,
  required CoachGame game,
}) async {
  if (!await _mayReplace(context, services) || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => CoachScreen(services: services, game: game),
    ),
  );
}

Future<bool> _mayReplace(BuildContext context, AppServices services) async {
  if (services.store.coachGame == null) return true;
  return confirm(
    context,
    title: context.strings.newGameTitle,
    text: context.strings.newGameText,
    action: context.strings.startGame,
  );
}

/// Ustoz bilan o'yin: avval rang tanlanadi, keyin o'yin boshlanadi.
class CoachScreen extends StatefulWidget {
  const CoachScreen({super.key, required this.services, this.game, this.times});

  final AppServices services;

  /// Berilsa, o'yin darhol shundan boshlanadi.
  final CoachGame? game;

  /// Berilmasa, qurilmaga qarab.
  final CoachTimes? times;

  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> {
  late CoachController? _controller = switch (widget.game) {
    final game? => _open(game),
    null => null,
  };

  CoachController _open(CoachGame game) => CoachController(
    services: widget.services,
    game: game,
    times: widget.times,
  );

  void _start(CoachGame game) => setState(() => _controller = _open(game));

  void _playAgain() {
    final old = _controller;
    setState(() => _controller = null);
    old?.dispose();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.coachGame)),
    body: SafeArea(
      child: switch (_controller) {
        null => _Setup(services: widget.services, onStart: _start),
        final c => ListenableBuilder(
          listenable: c,
          builder: (context, _) =>
              _Game(key: ObjectKey(c), controller: c, onPlayAgain: _playAgain),
        ),
      },
    ),
  );
}

class _Setup extends StatefulWidget {
  const _Setup({required this.services, required this.onStart});

  final AppServices services;
  final ValueChanged<CoachGame> onStart;

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  /// `null`: farqi yo'q.
  Side? _side = Side.white;

  Future<void> _startNew() async {
    if (!await _mayReplace(context, widget.services) || !mounted) return;
    final side = _side ?? (math.Random().nextBool() ? Side.white : Side.black);
    widget.onStart(CoachGame(side: side));
  }

  void _openPast(ChessProfile user) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _PastGames(services: widget.services, user: user),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    final store = widget.services.store;
    final unfinished = store.coachGame;
    final past = store.coachGames.length;
    final user = store.user;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: pine,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.school_rounded,
                    size: 52,
                    color: gold,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(strings.coachIntro, style: text.bodyLarge),
              if (unfinished != null) ...[
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => widget.onStart(unfinished),
                  child: _Label(
                    strings.resumeGame(unfinished.position.fullmoves),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Text(strings.coachSide, style: text.titleMedium),
              const SizedBox(height: 10),
              SegmentedButton<Side?>(
                showSelectedIcon: false,
                segments: [
                  for (final (side, label) in [
                    (Side.white, strings.whiteSide),
                    (Side.black, strings.blackSide),
                    (null, strings.randomSide),
                  ])
                    ButtonSegment(value: side, label: _Label(label)),
                ],
                selected: {_side},
                onSelectionChanged: (chosen) =>
                    setState(() => _side = chosen.single),
              ),
              const SizedBox(height: 16),
              if (unfinished == null)
                FilledButton(
                  onPressed: _startNew,
                  child: Text(strings.startGame),
                )
              else
                OutlinedButton(
                  onPressed: _startNew,
                  child: Text(strings.startGame),
                ),
              if (past > 0 && user != null) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => _openPast(user),
                  child: Text(strings.pastCoachGames(past)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Ustoz bilan tugagan o'yinlar.
class _PastGames extends StatefulWidget {
  const _PastGames({required this.services, required this.user});

  final AppServices services;
  final ChessProfile user;

  @override
  State<_PastGames> createState() => _PastGamesState();
}

class _PastGamesState extends State<_PastGames> {
  late final _store = widget.services.store;

  @override
  void initState() {
    super.initState();
    _store.loadSummaries(_store.coachGames.map((g) => g.id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.coachGame)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => GameList(
          games: _store.coachGames,
          user: widget.user,
          services: widget.services,
        ),
      ),
    ),
  );
}

class _Game extends StatefulWidget {
  const _Game({super.key, required this.controller, required this.onPlayAgain});

  final CoachController controller;
  final VoidCallback onPlayAgain;

  @override
  State<_Game> createState() => _GameState();
}

class _GameState extends State<_Game> {
  late final _board = ChessboardController(game: _game());

  CoachController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_update);
  }

  @override
  void dispose() {
    _c.removeListener(_update);
    _board.dispose();
    super.dispose();
  }

  void _update() => _board.updatePosition(_game());

  GameData _game() {
    final GameStep(:position, :move) = _c.board;
    final mine = _c.phase == CoachPhase.thinking;
    return GameData(
      fen: position.fen,
      lastMove: move,
      playerSide: !mine
          ? PlayerSide.none
          : position.turn == Side.white
          ? PlayerSide.white
          : PlayerSide.black,
      sideToMove: position.turn,
      validMoves: mine ? makeLegalMoves(position) : const {},
      kingSquareInCheck: position.isCheck
          ? position.board.kingOf(position.turn)
          : null,
    );
  }

  Set<Shape> _shapes() {
    if (_c.verdict case final verdict?) {
      return {
        // Boy berilgan imkoniyatda xavf yo'q, javob yurishi chalg'itadi.
        if (!verdict.isChance) ...{
          ?moveArrow(
            verdict.current.position,
            verdict.review.replyMove,
            replyMoveColor,
          ),
          ...ideaArrows(verdict.threats),
        },
        glyphShape(
          shownTarget(verdict.previous.position, verdict.current.move!),
          verdict.glyph,
        ),
      };
    }
    final advice = _c.advice;
    if (_c.phase == CoachPhase.thinking && _c.showsWhy && advice == null) {
      return ideaArrows(_c.replyIdeas);
    }
    if (_c.phase != CoachPhase.thinking || advice is! NormalMove) {
      return const {};
    }
    return {
      if (_c.help == 1)
        Circle(color: betterMoveColor, orig: advice.from)
      else ...{
        ?moveArrow(_c.game.position, advice, betterMoveColor),
        ...ideaArrows(findIdeas(_c.game.position, advice)),
      },
    };
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const padding = 12.0;
      final wide =
          box.maxWidth >= wideBreakpoint || box.maxWidth > box.maxHeight * 1.2;
      final panelWidth = (box.maxWidth * 0.38).clamp(280.0, 460.0);
      final size = wide
          ? math.min(
              box.maxWidth - panelWidth - 4 * padding,
              box.maxHeight - 2 * padding,
            )
          : math.min(box.maxWidth - 2 * padding, box.maxHeight * 0.58);
      final board = DrawingBoard(
        orientation: _c.game.side,
        position: _c.board.position.fen,
        builder: (drawn) => Chessboard(
          key: const ValueKey('coach-board'),
          size: size,
          controller: _board,
          orientation: _c.game.side,
          onMove: (move, {viaDragAndDrop}) => _c.play(move),
          shapes: {..._shapes(), ...drawn},
          settings: ChessboardSettings(
            colorScheme: context.boardTheme.colors,
            enablePremoves: false,
            borderRadius: const BorderRadius.all(Radius.circular(8)),
          ),
        ),
      );
      final info = SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: _InfoCard(controller: _c),
      );
      final actions = _Actions(controller: _c, onPlayAgain: widget.onPlayAgain);
      if (wide) {
        return Padding(
          padding: const EdgeInsets.all(padding),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              board,
              const SizedBox(width: 2 * padding),
              SizedBox(
                width: panelWidth,
                child: Column(
                  children: [
                    Expanded(child: info),
                    actions,
                  ],
                ),
              ),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(padding, padding, padding, 8),
        child: Column(
          children: [
            board,
            Expanded(child: info),
            actions,
          ],
        ),
      );
    },
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.controller});

  final CoachController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final theme = Theme.of(context);
    final strings = context.strings;
    final (
      MoveGlyph? glyph,
      String title,
      List<Widget> body,
    ) = switch (c.phase) {
      CoachPhase.thinking => (
        null,
        c.rejected == null ? strings.yourMove : strings.findAnother,
        _thinking(context),
      ),
      CoachPhase.declined => (
        null,
        strings.declinedTitle,
        [_Text(strings.declinedText(c.evenMove))],
      ),
      CoachPhase.checking || CoachPhase.replying => (
        null,
        strings.coachThinking,
        const [LinearProgressIndicator()],
      ),
      CoachPhase.warned => (
        c.verdict!.glyph,
        strings.warningTitle(chance: c.verdict!.isChance),
        [_Text(strings.coach.warning(c.verdict!))],
      ),
      CoachPhase.over => (
        null,
        switch (c.game.winner) {
          null => strings.gameDrawn,
          final winner =>
            winner == c.game.side ? strings.youWon : strings.youLost,
        },
        [
          _Text(switch (c.game.winner) {
            null => strings.drawText(c.game.end!),
            final winner =>
              winner == c.game.side ? strings.youWonText : strings.youLostText,
          }),
        ],
      ),
      CoachPhase.failed => (
        null,
        strings.coachGame,
        [_Text(strings.coachFailed)],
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
                Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
                if (c.phase == CoachPhase.warned)
                  TextButton.icon(
                    onPressed: c.askHelp,
                    icon: const Icon(Icons.lightbulb_outline, size: 20),
                    label: Text(strings.help),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ...body,
            const SizedBox(height: 10),
            Text(
              [
                c.game.side == Side.white ? strings.youWhite : strings.youBlack,
                if (c.game.warnings.isNotEmpty || c.phase == CoachPhase.over)
                  strings.warningCount(c.game.warnings.length),
              ].join(' · '),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _thinking(BuildContext context) {
    final c = controller;
    final strings = context.strings;
    final position = c.game.position;
    final advice = c.advice;
    final piece = advice is NormalMove
        ? position.board.roleAt(advice.from)
        : null;
    return [
      if (c.praised case final praised? when c.rejected == null) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlyphBadge(praised.review.glyph, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: _Text(
                strings.coach.explanation(
                  praised.review,
                  praised.current,
                  mine: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
      ],
      if (c.rejected case final rejected?)
        _Text(strings.coach.warning(rejected))
      else if (c.lastReply case (final before, final move)?) ...[
        _Text(strings.coachMoved(strings.coach.suggestMove(before, move))),
        if (c.showsWhy)
          _Why(c.replyIdeas)
        else
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: c.askWhy,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.only(right: 8),
              ),
              child: Text(strings.whyThisMove),
            ),
          ),
      ] else
        _Text(
          c.game.startPly == 0
              ? strings.coachFirstMove
              : strings.coachContinues,
        ),
      if (c.isHelpComing) ...const [
        SizedBox(height: 10),
        LinearProgressIndicator(),
      ] else if (advice != null) ...[
        const SizedBox(height: 10),
        if (c.help == 1 && piece != null)
          _Text(strings.coach.pieceHint(piece))
        else ...[
          _Text(
            strings.coachAdvice(strings.coach.suggestMove(position, advice)),
          ),
          IdeaTexts(findIdeas(position, advice), mine: true),
        ],
      ],
    ];
  }
}

/// Kompyuter o'z yurishining maqsadini aytadi.
class _Why extends StatelessWidget {
  const _Why(this.ideas);

  final List<MoveIdea> ideas;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (ideas.isEmpty) _Text(strings.noSpecialReason),
          for (final idea in ideas) _Text(strings.coach.myIdea(idea)),
        ],
      ),
    );
  }
}

class _Text extends StatelessWidget {
  const _Text(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: Theme.of(context).textTheme.bodyLarge);
}

class _Actions extends StatelessWidget {
  const _Actions({required this.controller, required this.onPlayAgain});

  final CoachController controller;
  final VoidCallback onPlayAgain;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final strings = context.strings;
    final takeBack = OutlinedButton(
      onPressed: c.canTakeBack ? c.takeBack : null,
      child: _Label(strings.takeBack),
    );
    final buttons = switch (c.phase) {
      CoachPhase.warned => [
        OutlinedButton(onPressed: c.insist, child: _Label(strings.insist)),
        FilledButton(onPressed: c.rethink, child: _Label(strings.rethink)),
      ],
      CoachPhase.declined => [
        OutlinedButton(onPressed: c.playOn, child: _Label(strings.playOn)),
        FilledButton(
          onPressed: c.returnToEven,
          child: _Label(strings.goBackThere),
        ),
      ],
      CoachPhase.over => [
        takeBack,
        FilledButton(onPressed: onPlayAgain, child: _Label(strings.playAgain)),
      ],
      CoachPhase.failed => [
        FilledButton(onPressed: c.retry, child: _Label(strings.tryAgain)),
      ],
      _ => [
        takeBack,
        FilledButton(
          onPressed:
              c.phase == CoachPhase.thinking && !c.isHelpComing && c.help < 2
              ? c.askHelp
              : null,
          child: _Label(c.help == 0 ? strings.help : strings.showMove),
        ),
      ],
    };
    return Row(
      spacing: 10,
      children: [for (final button in buttons) Expanded(child: button)],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text));
}
