import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../remote/remote_config.dart';

import '../app_services.dart';
import '../game_controller.dart';
import '../theme.dart';
import '../widgets/coach_card.dart';
import '../widgets/coach_pager.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/deep_result_card.dart';
import '../widgets/eval_chart.dart';
import '../widgets/favorite_button.dart';
import '../widgets/game_board.dart';
import '../widgets/legend_sheet.dart';
import '../widgets/move_list.dart';
import '../video/video_encoder.dart';
import '../widgets/prompt_card.dart';
import '../widgets/app_shell.dart';
import 'coach_screen.dart';
import 'video_screen.dart';

/// Bitta o'yinni ko'rish va tahlil qilish.
class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.game,
    required this.userSide,
    required this.services,
  });

  final ChessGame game;
  final Side userSide;
  final AppServices services;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final _controller = GameController(
    game: widget.game,
    userSide: widget.userSide,
    services: widget.services,
  );
  late Side _orientation = widget.userSide;

  /// Tahlil ketayotganda kodlovchi u bilan bir vaqtda ishlamaydi.
  bool get _canMakeVideo =>
      widget.services.config.isOn(Feature.video) &&
      PlatformVideoEncoder.isSupported &&
      widget.game.isFinished &&
      _controller.lastPly > 0 &&
      !_controller.isRunning;

  void _openVideo() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          VideoScreen(controller: _controller, orientation: _orientation),
    ),
  );

  /// Faqat tugagan o'yin: davom etayotganida bu halol bo'lmaydi.
  bool get _canPlayWithCoach =>
      widget.services.config.isOn(Feature.coach) &&
      widget.game.isFinished &&
      _controller.steps.isNotEmpty &&
      GameAnalyzer.supportedVariants.contains(widget.game.variant);

  /// [ply] dan keyingi pozitsiyadan.
  Future<void> _playWithCoach(int ply) async {
    await _controller.releaseEngine();
    if (!mounted) return;
    await openCoach(
      context,
      services: widget.services,
      game: CoachGame(
        side: widget.userSide,
        start: _controller.steps.sublist(0, ply + 1),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.game.openingName ?? context.strings.game,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 17),
        ),
        actions: [
          FavoriteButton(store: widget.services.store, game: widget.game),
          IconButton(
            tooltip: context.strings.legendTooltip,
            icon: const Icon(Icons.help_outline),
            onPressed: () => showLegend(context),
          ),
          PopupMenuButton<VoidCallback>(
            tooltip: context.strings.more,
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              if (PlatformVideoEncoder.isSupported)
                PopupMenuItem(
                  enabled: _canMakeVideo,
                  value: _openVideo,
                  child: Text(context.strings.videoTitle),
                ),
              PopupMenuItem(
                value: () =>
                    setState(() => _orientation = _orientation.opposite),
                child: Text(context.strings.flipBoard),
              ),
              if (_canPlayWithCoach)
                PopupMenuItem(
                  enabled: !c.isRunning && !c.step.position.isGameOver,
                  value: () => _playWithCoach(c.ply),
                  child: Text(context.strings.playFromHere),
                ),
              if (c.canRunDeep)
                PopupMenuItem(value: c.runDeep, child: Text(_deeperLabel)),
              PopupMenuItem(
                enabled: c.canClear,
                value: () async {
                  if (await confirmClearAnalysis(context)) await c.clear();
                },
                child: Text(context.strings.clearAnalysis),
              ),
            ],
          ),
        ],
      ),
      body: c.steps.isEmpty
          ? Center(child: Text(context.strings.unreadableGame))
          : CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowLeft): c.previous,
                const SingleActivator(LogicalKeyboardKey.arrowRight): c.next,
                const SingleActivator(LogicalKeyboardKey.home): () => c.goTo(0),
                const SingleActivator(LogicalKeyboardKey.end): () =>
                    c.goTo(c.lastPly),
                const SingleActivator(
                  LogicalKeyboardKey.escape,
                  includeRepeats: false,
                ): () => c.preview == null
                    ? AppShell.goBack(context)
                    : c.closePreview(),
              },
              child: Focus(
                autofocus: true,
                child: SafeArea(
                  child: LayoutBuilder(
                    builder: (context, box) => ListenableBuilder(
                      listenable: c,
                      // Telefon yonboshlaganda ham yonma-yon joylashadi.
                      builder: (context, _) =>
                          box.maxWidth >= wideBreakpoint ||
                              box.maxWidth > box.maxHeight * 1.2
                          ? _buildWide(box)
                          : _buildNarrow(box),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  /// Izoh ostidagi grafik, jadvalning kamida uch qatori va tugmalar.
  static const _belowDetails = 260.0;

  Widget _buildWide(BoxConstraints box) {
    final c = _controller;
    const padding = 16.0;
    // Past ekranda jadval sig'maydi, uning o'rniga tasma.
    final roomy = box.maxHeight >= 576;
    // Tepadagi sarlavhaga yopishib turmasin.
    final top = roomy ? 12.0 : 4.0;
    final width = box.maxWidth - 2 * padding;
    final height = box.maxHeight - top - (roomy ? padding : 8);
    final panelWidth = (width * 0.38).clamp(280.0, 480.0);
    return Padding(
      padding: EdgeInsets.fromLTRB(padding, top, padding, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GameBoard(
            controller: c,
            orientation: _orientation,
            maxWidth: width - panelWidth - padding,
            maxHeight: height,
          ),
          const SizedBox(width: padding),
          SizedBox(
            width: panelWidth,
            height: height,
            child: Column(
              children: [
                if (roomy) ...[
                  // Izoh to'liq ko'rinadi, qolgan joy jadvalniki. Faqat juda
                  // uzun izoh jadvalni butunlay siqib chiqarmaydi.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: height - _belowDetails,
                    ),
                    child: _buildDetails(const []),
                  ),
                  ..._buildChart(),
                  const SizedBox(height: 8),
                  Expanded(
                    child: MoveTable(
                      steps: c.steps,
                      ply: c.ply,
                      reviews: c.analysis?.reviews,
                      onSelect: c.goTo,
                    ),
                  ),
                ] else ...[
                  Expanded(child: _buildDetails(_buildChart())),
                  _buildStrip(),
                ],
                const SizedBox(height: 8),
                _Controls(controller: c),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Holat, izoh va [more]. Boshqa yurishga o'tilsa, boshidan ko'rinadi.
  Widget _buildDetails(List<Widget> more, {EdgeInsets? padding}) {
    final c = _controller;
    return SingleChildScrollView(
      key: ValueKey((c.ply, c.preview?.index)),
      padding: padding,
      child: Column(
        children: [
          ..._buildStatus(),
          CoachCard(
            controller: c,
            onVideo: _canMakeVideo ? _openVideo : null,
            onPlay: _canPlayWithCoach && !c.isRunning
                // Xato yurishdan oldingi joydan.
                ? () => _playWithCoach(c.ply - 1)
                : null,
          ),
          ..._buildDeepResult(),
          if (c.ply == 0) ..._buildDeeper(),
          ...more,
        ],
      ),
    );
  }

  /// Yurishlar tasmasi va pastdagi tugmalar.
  static const _narrowControls = 104.0;

  /// Izoh sahifasi bir qarashda ko'rinadigan balandlik.
  static const _pagerHeight = 206.0;

  Widget _buildNarrow(BoxConstraints box) {
    final c = _controller;
    const padding = 12.0;
    // Boshlanish holatida doskada ko'radigan narsa yo'q: joy xulosaniki.
    final overview =
        c.ply == 0 && c.analysis?.summary != null && box.maxHeight < 850;
    final boardHeight = overview
        ? box.maxHeight * 0.42
        : math.max(
            box.maxHeight * 0.48,
            box.maxHeight - _narrowControls - _pagerHeight,
          );
    // Savol yoki natija kartasi chiqqanda sahifalar o'rniga oddiy ustun.
    final paged =
        c.review != null &&
        c.preview == null &&
        c.notice == null &&
        c.prompt == null &&
        !c.canStart &&
        c.deepResult == null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: padding),
          child: Center(
            child: GameBoard(
              controller: c,
              orientation: _orientation,
              maxWidth: box.maxWidth - 2 * padding,
              // Izohga doim joy qoladi.
              maxHeight: math.min(boardHeight, box.maxHeight * 0.62),
            ),
          ),
        ),
        _buildStrip(),
        if (paged) ...[
          if (c.isDeep)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: padding),
              child: Column(children: _buildStatus()),
            )
          else if (c.isRunning)
            LinearProgressIndicator(value: c.progress, minHeight: 3),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(padding, 6, padding, 4),
              child: CoachPager(
                key: ValueKey(c.ply),
                controller: c,
                onVideo: _canMakeVideo ? _openVideo : null,
                onPlay: _canPlayWithCoach && !c.isRunning
                    ? () => _playWithCoach(c.ply - 1)
                    : null,
              ),
            ),
          ),
        ] else
          Expanded(
            child: _buildDetails(
              _buildChart(),
              padding: const EdgeInsets.all(padding),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(padding, 4, padding, 8),
          child: _Controls(controller: c),
        ),
      ],
    );
  }

  Widget _buildStrip() => MoveStrip(
    steps: _controller.steps,
    ply: _controller.ply,
    reviews: _controller.analysis?.reviews,
    onSelect: _controller.goTo,
  );

  List<Widget> _buildChart() {
    final analysis = _controller.analysis;
    if (analysis == null) return const [];
    return [
      const SizedBox(height: 12),
      EvalChart(
        analysis: analysis,
        steps: _controller.steps,
        ply: _controller.ply,
        onSelect: _controller.goTo,
        userSide: widget.userSide,
      ),
    ];
  }

  static String _noticeText(Strings strings, GameNotice notice) =>
      switch (notice) {
        GameNotice.unfinished => strings.gameUnfinished,
        GameNotice.unsupportedVariant => strings.variantUnsupported,
        GameNotice.engineMissing => strings.engineMissing,
        GameNotice.engineFailed => strings.engineFailed,
      };

  List<Widget> _buildDeepResult() {
    final c = _controller;
    final changes = c.deepResult;
    if (changes == null) return const [];
    return [
      const SizedBox(height: 8),
      DeepResultCard(
        changes: changes,
        steps: c.steps,
        onSelect: c.goTo,
        onClose: c.canCloseDeepResult ? c.closeDeepResult : null,
      ),
    ];
  }

  /// Kam kerak bo'ladigan amal: har yurishda ko'z oldida turmaydi.
  List<Widget> _buildDeeper() {
    final c = _controller;
    if (!c.canRunDeep) return const [];
    return [
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: c.runDeep,
          icon: const Icon(Icons.search),
          label: Text(
            _deeperLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    ];
  }

  String get _deeperLabel => _controller.deepTime > Duration.zero
      ? context.strings.deeperAnalysis(_controller.deepTime)
      : context.strings.analyseWithStrongEngine;

  List<Widget> _buildStatus() {
    final c = _controller;
    if (c.notice case final notice?) {
      return [
        SizedBox(
          width: double.infinity,
          child: Text(_noticeText(context.strings, notice)),
        ),
        const SizedBox(height: 8),
      ];
    }
    if (c.prompt case final prompt?) {
      return [
        PromptCard(controller: c, prompt: prompt),
        const SizedBox(height: 8),
      ];
    }
    if (c.canStart) {
      return [
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: c.start,
            icon: const Icon(Icons.play_arrow),
            label: Text(context.strings.startAnalysis(c.startTime)),
          ),
        ),
        const SizedBox(height: 8),
      ];
    }
    if (!c.isRunning) return const [];
    return [
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.strings.analysisLeft(
                    c.remainingTime,
                    strong: c.usesStrongEngine,
                    deep: c.isDeep,
                  ),
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: c.progress),
              ],
            ),
          ),
          if (c.isDeep) ...[
            const SizedBox(width: 10),
            TextButton(
              onPressed: c.isStopping ? null : c.stop,
              child: Text(
                c.isStopping ? context.strings.stopping : context.strings.stop,
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 8),
    ];
  }
}

/// Yurishlar bo'ylab harakat va keyingi muhim lahza.
class _Controls extends StatelessWidget {
  const _Controls({required this.controller});

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final moments = c.keyMoments;
    final position = moments.indexOf(c.ply);
    final preview = c.preview;
    return Row(
      children: [
        IconButton.filledTonal(
          tooltip: context.strings.previousMove,
          iconSize: 28,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.chevron_left),
          onPressed: c.ply > 0 ? c.previous : null,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton(
            onPressed: preview != null
                ? (preview.isFinished ? c.closePreview : c.next)
                : moments.isEmpty
                ? null
                : c.goToNextKeyMoment,
            child: Text(
              preview != null
                  ? (preview.isFinished
                        ? context.strings.backToGame
                        : context.strings.nextMove)
                  : position >= 0
                  ? context.strings.nextMoment(position + 1, moments.length)
                  : context.strings.keyMoments(moments.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: context.strings.nextMove,
          iconSize: 28,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.chevron_right),
          onPressed: (preview == null ? c.ply < c.lastPly : !preview.isFinished)
              ? c.next
              : null,
        ),
      ],
    );
  }
}
