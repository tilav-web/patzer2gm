import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../app_settings.dart';
import '../coach_controller.dart';
import '../game_analysis.dart';
import '../l10n/coach_strings.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/drawing_board.dart';
import '../widgets/eval_bar.dart';
import '../widgets/factor_panel.dart';
import '../widgets/game_board.dart';
import '../widgets/game_list.dart';
import '../widgets/game_window.dart';
import '../widgets/glyph_badge.dart';
import '../widgets/idea_text.dart';
import '../widgets/territory.dart';

/// Ustoz bilan o'yinni ochadi, kompyuterda alohida oynada. [game] berilsa,
/// darhol shundan boshlanadi va tugamagan o'yin o'chishi oldin so'raladi.
Future<void> openCoach(
  BuildContext context, {
  required AppServices services,
  CoachGame? game,
}) async {
  if (game != null &&
      !await confirmNewGame(context, unfinished: services.store.coachGame)) {
    return;
  }
  if (!context.mounted) return;
  openWindow(
    context,
    id: 'coach',
    title: context.strings.coachGame,
    screen: CoachScreen(services: services, game: game),
    replace: game != null,
  );
}

/// [game] ni do'st uslubidagi raqib bilan ochadi, kompyuterda alohida oynada.
void openFriendGame(
  BuildContext context, {
  required AppServices services,
  required CoachGame game,
}) {
  final friend = game.friend!;
  openWindow(
    context,
    id: 'friend-${friend.id}',
    title: context.strings.friendStyle(friend.username),
    screen: CoachScreen(services: services, game: game),
    replace: true,
  );
}

/// Tugamagan o'yin bo'lsa, u o'chishini so'raydi.
Future<bool> confirmNewGame(
  BuildContext context, {
  required CoachGame? unfinished,
}) async {
  if (unfinished == null) return true;
  return confirm(
    context,
    title: context.strings.newGameTitle,
    text: context.strings.newGameText,
    action: context.strings.startGame,
  );
}

/// Ustoz bilan o'yin: avval rang tanlanadi, keyin o'yin boshlanadi. Do'st
/// uslubidagi raqib bilan o'yin ham shu yerda, u doim [game] bilan ochiladi.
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

  late final PlayerModel? _friend = switch (widget.game?.friend) {
    final friend? =>
      widget.services.store
              .friend(friend.id)
              ?.model(user: widget.services.store.user) ??
          PlayerModel(username: friend.username, games: const []),
    null => null,
  };

  CoachController _open(CoachGame game) => CoachController(
    services: widget.services,
    game: game,
    times: widget.times,
    loadBook: loadOpeningBook,
    friend: _friend,
  );

  void _start(CoachGame game) => setState(() => _controller = _open(game));

  void _playAgain() {
    final old = _controller;
    // Do'st bilan darhol yana o'sha sharoitda, ustoz bilan rang tanlanadi.
    final again = _friend == null ? null : old?.game.again();
    setState(() => _controller = again == null ? null : _open(again));
    old?.dispose();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(switch (_friend) {
        final friend? => context.strings.friendStyle(friend.username),
        null => context.strings.coachGame,
      }),
      actions: [
        if (_controller?.game.warns ?? false)
          IconButton(
            onPressed: () => showAboutAdvantage(context),
            tooltip: context.strings.aboutAdvantage,
            icon: const Icon(Icons.info_outline),
          ),
      ],
    ),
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
    final unfinished = widget.services.store.coachGame;
    if (!await confirmNewGame(context, unfinished: unfinished) || !mounted) {
      return;
    }
    final side = _side ?? (math.Random().nextBool() ? Side.white : Side.black);
    widget.onStart(CoachGame(side: side));
  }

  void _openPast(ChessProfile user) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PastGamesScreen(services: widget.services, user: user),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    final store = widget.services.store;
    final unfinished = store.coachGame;
    final past = store.coachGames().length;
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
                  child: Text(strings.newGame),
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

/// Ustoz yoki [friend] uslubidagi raqib bilan tugagan o'yinlar.
class PastGamesScreen extends StatefulWidget {
  const PastGamesScreen({
    super.key,
    required this.services,
    required this.user,
    this.friend,
  });

  final AppServices services;
  final ChessProfile user;
  final ChessProfile? friend;

  @override
  State<PastGamesScreen> createState() => _PastGamesScreenState();
}

class _PastGamesScreenState extends State<PastGamesScreen> {
  late final _store = widget.services.store;
  List<ChessGame> get _games => _store.coachGames(widget.friend);

  @override
  void initState() {
    super.initState();
    _store.loadSummaries(_games.map((g) => g.id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(switch (widget.friend) {
        final friend? => context.strings.friendStyle(friend.username),
        null => context.strings.coachGame,
      }),
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => GameList(
          games: _games,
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
  AppSettings get _settings => _c.services.settings;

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
    final mine = _c.phase == CoachPhase.thinking && !_c.isLineOpen;
    return GameData(
      fen: position.fen,
      lastMove: shownLastMove(position, move),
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
    if (_c.lineStep case final step?) {
      final line = _c.punishment!;
      final GameStep(:move, :mover) = line.steps[step];
      final before = line.before(step);
      return {
        if (step == 0)
          glyphShape(shownTarget(before, move!), _c.mistake!.glyph)
        else if (mover != _c.game.side)
          ...ideaArrows(_c.lineIdeas),
      };
    }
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
    final badge = _judgedShape();
    if (_c.phase == CoachPhase.thinking && _c.showsWhy && advice == null) {
      return {...ideaArrows(_c.replyIdeas), ?badge};
    }
    if (_c.phase != CoachPhase.thinking || advice is! NormalMove) {
      return {?badge};
    }
    return {
      ?badge,
      if (_c.help == 1)
        Circle(color: betterMoveColor, orig: advice.from)
      else ...{
        ?moveArrow(_c.game.position, advice, betterMoveColor),
        ...ideaArrows(findIdeas(_c.game.position, advice)),
      },
    };
  }

  /// Foydalanuvchi oxirgi yurgan dona ustidagi belgi. Dona olingan bo'lsa
  /// chizilmaydi: belgi kompyuter donasiniki bo'lib ko'rinardi.
  Shape? _judgedShape() {
    final judged = _c.judged;
    if (judged == null || _c.rejected != null) return null;
    final square = shownTarget(judged.previous.position, judged.current.move!);
    return _c.board.position.board.sideAt(square) == _c.game.side
        ? glyphShape(square, judged.glyph)
        : null;
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.arrowLeft): _c.previousInLine,
      const SingleActivator(LogicalKeyboardKey.arrowRight): _c.nextInLine,
    },
    child: Focus(
      autofocus: true,
      child: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) => _layout(context),
      ),
    ),
  );

  Widget _layout(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const padding = 12.0;
      final wide =
          box.maxWidth >= wideBreakpoint || box.maxWidth > box.maxHeight * 1.2;
      final panelWidth = (box.maxWidth * 0.38).clamp(280.0, 460.0);
      // Ustoz jim o'yinda baho ham ko'rinmaydi: bu haqiqiy o'yindek mashq.
      final warns = _c.game.warns;
      final barWidth = !warns
          ? 0.0
          : wide
          ? 18.0
          : 10.0;
      final barGap = warns ? 8.0 : 0.0;
      final size = wide
          ? math.min(
              box.maxWidth - panelWidth - 4 * padding - barWidth - barGap,
              box.maxHeight - 2 * padding,
            )
          : math.min(
              box.maxWidth - 2 * padding - barWidth - barGap,
              box.maxHeight * (box.maxHeight < 600 ? 0.5 : 0.55),
            );
      final side = _c.game.side;
      final now = PositionFactors.of(_c.board.position);
      final before = switch (_c.baseline) {
        final baseline? => PositionFactors.of(baseline),
        null => null,
      };
      final explains = _c.isLineOpen || _c.phase == CoachPhase.warned;
      final showsMap = warns && _settings.showTerritory;
      final lost = _c.isLineOpen || explains && showsMap
          ? now.control.lostSince(before!.control, side)
          : SquareSet.empty;
      final drawing = DrawingBoard(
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
            colorScheme: territoryColors(
              context.boardTheme.colors,
              side: side,
              control: now.control,
              showsMap: showsMap,
              lost: lost,
            ),
            enablePremoves: false,
            borderRadius: const BorderRadius.all(Radius.circular(8)),
          ),
        ),
      );
      final board = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (warns)
            EvalBar(
              score: _c.score,
              orientation: side,
              height: size,
              width: barWidth,
            ),
          SizedBox(width: barGap),
          drawing,
        ],
      );
      final standing = warns
          ? _Standing(
              score: _c.score,
              side: side,
              settings: _settings,
              showsLost: lost.isNotEmpty,
              isMine: _c.friend == null,
            )
          : const SizedBox.shrink();
      final info = SingleChildScrollView(
        // Yangi matn doim boshidan ko'rinsin.
        key: ValueKey((_c.phase, _c.lineStep)),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            _InfoCard(controller: _c, now: now, before: before),
            if (warns)
              FactorPanel(
                now: now,
                before: before,
                side: side,
                isMine: _c.friend == null,
                note: explains
                    ? context.strings.changeSinceMistake
                    : context.strings.changeSinceTurn,
              ),
          ],
        ),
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
                    standing,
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
            const SizedBox(height: 4),
            standing,
            Expanded(child: info),
            actions,
          ],
        ),
      );
    },
  );
}

/// Hozir kim ustun va hududlar xaritasini yoqish.
class _Standing extends StatelessWidget {
  const _Standing({
    required this.score,
    required this.side,
    required this.settings,
    required this.showsLost,
    required this.isMine,
  });

  final Score? score;
  final Side side;
  final AppSettings settings;
  final bool showsLost;

  /// Raqib ustozning o'zimi.
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final score = this.score;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                score == null
                    ? strings.calculating
                    : isMine
                    ? strings.standing(Advantage.of(score, side))
                    : strings.coach.advantage(Advantage.of(score, side)),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            FilterChip(
              label: Text(strings.territoryMap),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              selected: settings.showTerritory,
              onSelected: (value) => settings.showTerritory = value,
            ),
          ],
        ),
        if (settings.showTerritory || showsLost)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: TerritoryLegend(
              showsMap: settings.showTerritory,
              showsLost: showsLost,
              isMine: isMine,
            ),
          ),
      ],
    );
  }
}

/// "Nega xato?": davomining bitta qadami.
class _LineCard extends StatelessWidget {
  const _LineCard({
    required this.controller,
    required this.now,
    required this.before,
  });

  final CoachController controller;
  final PositionFactors now;
  final PositionFactors before;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    final line = c.punishment!;
    final index = c.lineStep!;
    final side = c.game.side;
    final step = line.steps[index];
    final move = strings.coach.suggestMove(line.before(index), step.move!);
    final mistake = c.mistake!;
    final lost = line.lostBy(side, index);
    final taken = line.lostBy(side.opposite, index);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                GlyphBadge(mistake.glyph, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    mistake.isWarning
                        ? strings.whyWrong
                        : strings.coach.glyphTitle(mistake.glyph),
                    style: text.titleLarge,
                  ),
                ),
                Text(
                  '${index + 1} / ${line.steps.length}',
                  style: text.titleSmall,
                ),
                IconButton(
                  onPressed: c.closeLine,
                  tooltip: strings.close,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (index == 0)
              _Text(strings.lineStart(move))
            else if (step.mover == side)
              _Text(strings.yourBestReply(move))
            else ...[
              // `mat!` dan keyin nuqta ortiqcha.
              _Text(
                (c.friend == null
                        ? strings.coachMoved(move)
                        : strings.strongestReply(move))
                    .replaceFirst('!.', '!'),
              ),
              for (final idea in c.lineIdeas) _Text(strings.coach.myIdea(idea)),
            ],
            if (lost.isNotEmpty || taken.isNotEmpty) ...[
              const SizedBox(height: 10),
              _Pieces(strings.piecesLost, lost, side),
              _Pieces(strings.piecesTaken, taken, side.opposite),
            ],
            if (c.isLineOver) ...[
              const Divider(height: 22),
              Text(
                strings.coach.punishmentResult(
                  line,
                  now.biggestLoss(before, side),
                ),
                style: text.titleMedium,
              ),
              const SizedBox(height: 6),
              _Text(_chanceChange(strings, mistake)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Xatoning davomini doskada ochadi. Asosiy tugma emas, shuning uchun oltin
/// rangda emas.
class _SeeWhy extends StatelessWidget {
  const _SeeWhy(this.onPressed);

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
      ),
      icon: const Icon(Icons.play_circle_outline),
      label: _Label(context.strings.seeWhy),
    );
  }
}

String _chanceChange(Strings strings, CoachVerdict verdict) {
  final side = verdict.previous.position.turn;
  int chance(List<EngineLine> lines) =>
      winPercent(lines.first.score, side).round();
  return strings.chanceChange(chance(verdict.before), chance(verdict.after));
}

/// Olingan donalar rasmi bilan.
class _Pieces extends StatelessWidget {
  const _Pieces(this.label, this.roles, this.color);

  final String label;
  final List<Role> roles;
  final Side color;

  @override
  Widget build(BuildContext context) => roles.isEmpty
      ? const SizedBox.shrink()
      : Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('$label: ', style: Theme.of(context).textTheme.titleSmall),
            for (final role in roles)
              PieceWidget(
                piece: Piece(color: color, role: role),
                size: 30,
                pieceAssets: const ChessboardSettings().pieceAssets,
              ),
          ],
        );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.controller,
    required this.now,
    required this.before,
  });

  final CoachController controller;
  final PositionFactors now;
  final PositionFactors? before;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c.isLineOpen) {
      return _LineCard(controller: c, now: now, before: before!);
    }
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
        [_Text(strings.declinedText(c.costlyMove))],
      ),
      CoachPhase.checking || CoachPhase.replying => (
        null,
        switch (c.friend) {
          final friend? when c.phase == CoachPhase.replying =>
            strings.friendThinking(friend.username),
          _ => strings.coachThinking,
        },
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
              winner != c.game.side
                  ? strings.youLostText
                  : switch (c.friend) {
                      final friend? => strings.friendBeaten(friend.username),
                      null => strings.youWonText,
                    },
          }),
        ],
      ),
      CoachPhase.failed => (
        null,
        switch (c.friend) {
          final friend? => strings.friendStyle(friend.username),
          null => strings.coachGame,
        },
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
            if (c.punishment != null &&
                (c.phase == CoachPhase.warned ||
                    c.phase == CoachPhase.thinking && c.rejected != null)) ...[
              const SizedBox(height: 10),
              _SeeWhy(c.openLine),
            ],
            const SizedBox(height: 10),
            Text(
              [
                c.game.side == Side.white ? strings.youWhite : strings.youBlack,
                if (c.game.warns &&
                    (c.game.warnings.isNotEmpty || c.phase == CoachPhase.over))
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
      if (c.slip case final slip? when c.rejected == null) ...[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GlyphBadge(slip.glyph, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: _Text(
                '${strings.slipNote} ${_chanceChange(strings, slip)}.',
              ),
            ),
          ],
        ),
        if (c.punishment != null) ...[
          const SizedBox(height: 8),
          _SeeWhy(c.openLine),
        ],
        const SizedBox(height: 10),
      ],
      if (c.judged case final judged?
          when c.rejected == null && c.slip == null && c.praised == null) ...[
        Row(
          children: [
            GlyphBadge(judged.glyph, size: 24),
            const SizedBox(width: 8),
            Expanded(child: _Text(strings.coach.glyphTitle(judged.glyph))),
          ],
        ),
        const SizedBox(height: 10),
      ],
      if (c.rejected case final rejected?)
        _Text(
          rejected.isWarning
              ? strings.coach.warning(rejected)
              : '${strings.costlyNote} ${_chanceChange(strings, rejected)}.',
        )
      else if ((c.friend, c.lastReply) case (
        final friend?,
        (final before, final move),
      )) ...[
        _Text(
          strings.friendMoved(
            friend.username,
            strings.coach.suggestMove(before, move),
          ),
        ),
        const SizedBox(height: 4),
        Text(switch (c.replyHistory) {
          (same: 0, all: _) => strings.friendImprovised,
          (:final same, :final all) => strings.friendHistory(same, all),
        }, style: Theme.of(context).textTheme.bodySmall),
      ] else if (c.lastReply case (final before, final move)?) ...[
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
    // Orqaga qaytaradigan tugma doim chapda: qo'l o'rganib qoladi.
    final buttons = switch (c.phase) {
      _ when c.isLineOpen => [
        OutlinedButton(
          onPressed: c.lineStep == 0 ? null : c.previousInLine,
          child: _Label(strings.stepBack),
        ),
        if (c.isLineOver)
          FilledButton(
            onPressed: c.closeLine,
            child: _Label(strings.understood),
          )
        else
          FilledButton(
            onPressed: c.nextInLine,
            child: _Label(strings.nextStep),
          ),
      ],
      CoachPhase.warned => [
        FilledButton(onPressed: c.rethink, child: _Label(strings.rethink)),
        OutlinedButton(onPressed: c.insist, child: _Label(strings.insist)),
      ],
      CoachPhase.declined => [
        FilledButton(
          onPressed: c.returnToCostly,
          child: _Label(strings.goBackThere),
        ),
        OutlinedButton(onPressed: c.playOn, child: _Label(strings.playOn)),
      ],
      CoachPhase.over => [
        takeBack,
        FilledButton(onPressed: onPlayAgain, child: _Label(strings.playAgain)),
      ],
      CoachPhase.failed => [
        FilledButton(onPressed: c.retry, child: _Label(strings.tryAgain)),
      ],
      _ when !c.game.warns => [takeBack],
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
