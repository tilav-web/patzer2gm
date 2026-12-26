import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../app_services.dart';
import '../game_controller.dart';
import '../theme.dart';
import '../widgets/coach_card.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/eval_chart.dart';
import '../widgets/favorite_button.dart';
import '../widgets/game_board.dart';
import '../widgets/legend_sheet.dart';
import '../widgets/move_list.dart';
import '../video/video_encoder.dart';
import '../widgets/prompt_card.dart';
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
  /// Tanlov ilova yopilguncha boshqa o'yinlarda ham saqlanadi.
  static bool _detailed = false;

  late final _controller = GameController(
    game: widget.game,
    userSide: widget.userSide,
    services: widget.services,
  );
  late Side _orientation = widget.userSide;

  /// Tahlil ketayotganda kodlovchi u bilan bir vaqtda ishlamaydi.
  bool get _canMakeVideo =>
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
                const SingleActivator(LogicalKeyboardKey.escape):
                    c.closePreview,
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

  Widget _buildWide(BoxConstraints box) {
    final c = _controller;
    const padding = 16.0;
    final width = box.maxWidth - 2 * padding;
    final height = box.maxHeight - padding;
    final panelWidth = (width * 0.38).clamp(280.0, 480.0);
    // Past ekranda jadval sig'maydi, uning o'rniga tasma.
    final roomy = height >= 560;
    final details = [
      ..._buildStatus(),
      CoachCard(
        controller: c,
        detailed: _detailed,
        onVideo: _canMakeVideo ? _openVideo : null,
      ),
      ..._buildChart(),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(padding, 0, padding, padding),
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
                _buildModeSwitch(),
                const SizedBox(height: 8),
                if (roomy) ...[
                  // Uzun izoh yurishlar jadvalini siqib chiqarmasin.
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: math.max(120, height - 270),
                    ),
                    child: SingleChildScrollView(
                      child: Column(children: details),
                    ),
                  ),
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
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(children: details),
                    ),
                  ),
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

  Widget _buildNarrow(BoxConstraints box) {
    final c = _controller;
    const padding = 12.0;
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
              maxHeight: box.maxHeight * 0.6,
            ),
          ),
        ),
        _buildStrip(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(padding),
            child: Column(
              children: [
                ..._buildStatus(),
                CoachCard(
                  controller: c,
                  detailed: _detailed,
                  onVideo: _canMakeVideo ? _openVideo : null,
                ),
                ..._buildChart(),
                const SizedBox(height: 12),
                _buildModeSwitch(),
              ],
            ),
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

  Widget _buildModeSwitch() => SizedBox(
    width: double.infinity,
    child: SegmentedButton<bool>(
      showSelectedIcon: false,
      segments: [
        ButtonSegment(
          value: false,
          label: Text(context.strings.simpleComments),
        ),
        ButtonSegment(value: true, label: Text(context.strings.fullComments)),
      ],
      selected: {_detailed},
      onSelectionChanged: (value) => setState(() => _detailed = value.first),
    ),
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
        detailed: _detailed,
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
    if (c.canRunDeep) {
      return [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: c.runDeep,
            icon: const Icon(Icons.search),
            label: Text(
              c.deepTime > Duration.zero
                  ? context.strings.deeperAnalysis(c.deepTime)
                  : context.strings.analyseWithStrongEngine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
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
            onPressed: moments.isEmpty ? null : c.goToNextKeyMoment,
            child: Text(
              position >= 0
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
          onPressed: c.ply < c.lastPly ? c.next : null,
        ),
      ],
    );
  }
}
