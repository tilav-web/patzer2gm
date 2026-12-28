import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../game_analysis.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../widgets/game_window.dart';
import '../widgets/mistake_charts.dart';
import '../widgets/opening_list.dart';
import '../widgets/section_card.dart';
import 'opening_games_screen.dart';
import 'training_screen.dart';

/// Ikki bo'lim: tahlil qilingan o'yinlardagi xatolar va o'ynalgan debyutlar.
class StatsScreen extends StatelessWidget {
  const StatsScreen({
    super.key,
    required this.services,
    required this.user,
    required this.recentGames,
    required this.onChooseGames,
    this.gamesVersion,
  });

  /// Bundan kam yurishda xatolar ulushi tasodifiy bo'ladi.
  static const _minPhaseMoves = 30;

  final AppServices services;
  final ChessProfile user;

  /// Debyutlar uchun oxirgi o'yinlar. Yuklab bo'lmasa, borini beradi.
  final Future<List<ChessGame>> Function() recentGames;

  /// O'zgarsa, debyutlar qayta hisoblanadi.
  final Object? gamesVersion;

  /// Tahlil uchun o'yin tanlashga o'tadi.
  final VoidCallback onChooseGames;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Scaffold(
      appBar: AppBar(
        title: Text(context.strings.statsTileTitle),
        bottom: TabBar(
          labelColor: gold,
          unselectedLabelColor: creamMuted,
          indicatorColor: gold,
          dividerColor: Colors.transparent,
          tabs: [
            Tab(text: context.strings.mistakesTab),
            Tab(text: context.strings.openingsTab),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          children: [
            ListenableBuilder(
              listenable: services.store,
              builder: (context, _) {
                final stats = services.store.stats;
                return stats.games.isEmpty
                    ? _buildEmpty(context)
                    : _buildStats(context, stats);
              },
            ),
            _Openings(
              key: ValueKey((gamesVersion, services.store.stats.games.length)),
              services: services,
              user: user,
              recentGames: recentGames,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildEmpty(BuildContext context) {
    final strings = context.strings;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: pine,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  size: 60,
                  color: gold,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                strings.noStatsTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(strings.noStatsText, textAlign: TextAlign.center),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: onChooseGames,
                child: Text(strings.chooseGames),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStats(BuildContext context, MistakeStats stats) {
    final strings = context.strings;
    final weakness = _buildWeakness(context, stats);
    final numbers = _buildNumbers(context, stats);
    final kinds = stats.kinds.isEmpty ? null : _buildKinds(context, stats);
    final phases = _buildPhases(context, stats);
    final time = _buildTime(context, stats);
    final longThinks = _buildLongThinks(context, stats);
    final games = SectionCard(
      title: strings.mistakesByGame,
      child: GameMistakesChart(stats: stats),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= wideBreakpoint;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildBasis(context, stats),
                  const SizedBox(height: 12),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _column([weakness, numbers, phases])),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _column([?kinds, ?time, ?longThinks, games]),
                        ),
                      ],
                    )
                  else
                    _column([
                      weakness,
                      numbers,
                      ?kinds,
                      phases,
                      ?time,
                      ?longThinks,
                      games,
                    ]),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: children,
  );

  /// Raqamlar nimaga asoslangani va ularga qanchalik ishonish mumkinligi.
  Widget _buildBasis(BuildContext context, MistakeStats stats) {
    final strings = context.strings;
    final notes = [
      if (!stats.isReliable) strings.fewGames(MistakeStats.reliableGames),
      if (stats.isMostlyLosses)
        strings.mostlyLosses(stats.losses, stats.games.length),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.statsBasis(stats.games.length, stats.mistakes.length)),
        for (final note in notes)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  size: 20,
                  color: Theme.of(context).colorScheme.secondary,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(note)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildWeakness(BuildContext context, MistakeStats stats) {
    final strings = context.strings;
    final kind = stats.mainWeakness ?? stats.kinds.firstOrNull?.kind;
    if (kind == null) {
      return SectionCard(title: strings.noMistakes, child: const SizedBox());
    }
    final count = stats.kinds.firstWhere((k) => k.kind == kind).count;
    final exercises = services.store.exercisesOfKind(kind).length;
    const body = TextStyle(color: cream, fontSize: 15, height: 1.4);
    return Material(
      color: pine,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.mainWeakness,
              style: const TextStyle(color: creamMuted, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(
              strings.coach.mistakeKind(kind),
              style: const TextStyle(
                color: gold,
                fontSize: 23,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              strings.mistakesOfTotal(count, stats.mistakes.length),
              style: const TextStyle(color: creamMuted, fontSize: 14),
            ),
            const SizedBox(height: 12),
            Text(strings.coach.mistakeAdvice(kind), style: body),
            if (exercises > 0) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () => _practise(context, kind),
                child: Text(strings.practiceKind(exercises)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _practise(BuildContext context, ReasonKind kind) =>
      _train(context, services.store.exercisesOfKind(kind));

  void _train(BuildContext context, List<Exercise> exercises) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              TrainingScreen(services: services, exercises: exercises),
        ),
      );

  Widget _buildNumbers(BuildContext context, MistakeStats stats) {
    final strings = context.strings;
    final progress = stats.progress;
    final now = progress?.now ?? stats.overall;
    final before = progress?.before;
    String previous(String value) =>
        strings.before(value, MistakeStats.periodGames);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (progress != null) ...[
              Text(
                strings.lastGames(MistakeStats.periodGames),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
            ],
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (now.accuracy case final accuracy?)
                  Expanded(
                    child: _Number(
                      label: strings.averageAccuracy,
                      value: strings.percent(accuracy),
                      note: switch (before?.accuracy) {
                        final old? => previous(strings.percent(old)),
                        null => null,
                      },
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Number(
                    label: strings.mistakesPerGame,
                    value: strings.perGame(now.mistakesPerGame),
                    note: before == null
                        ? null
                        : previous(strings.perGame(before.mistakesPerGame)),
                  ),
                ),
              ],
            ),
            if (before == null) ...[
              const SizedBox(height: 8),
              Text(
                strings.progressLater(2 * MistakeStats.periodGames),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildKinds(BuildContext context, MistakeStats stats) {
    final strings = context.strings;
    final max = stats.kinds.first.count;
    return SectionCard(
      title: strings.mistakeKinds,
      hint: strings.mistakeKindsHint,
      child: Column(
        children: [
          for (final (:kind, :count) in stats.kinds)
            BarRow(
              label: strings.coach.mistakeKind(kind),
              value: '$count',
              fraction: count / max,
              onTap: services.store.exercisesOfKind(kind).isEmpty
                  ? null
                  : () => _practise(context, kind),
            ),
        ],
      ),
    );
  }

  /// Soatli yurish kam bo'lsa, ko'rinmaydi.
  Widget? _buildTime(BuildContext context, MistakeStats stats) {
    final strings = context.strings;
    final rates = {
      for (final pace in Pace.values) pace: stats.mistakeRate(pace),
    };
    if (rates[Pace.normal] == null) return null;
    final max = rates.values.nonNulls.fold(0.0, math.max);
    final rushed = stats.byPace[Pace.rushed]!.mistakes;
    return SectionCard(
      title: strings.timeUse,
      hint: strings.timeUseHint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final MapEntry(key: pace, value: rate) in rates.entries)
            BarRow(
              label: strings.pace(pace),
              value: rate == null ? strings.littleData : strings.perGame(rate),
              fraction: rate == null || max == 0 ? 0 : rate / max,
              onTap: switch (services.store.exercisesWhere(
                (e) => stats.paceOf(e) == pace,
              )) {
                [] => null,
                final exercises => () => _train(context, exercises),
              },
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              [
                if (rushed > 0)
                  strings.rushedMistakes(rushed, stats.timedMistakes),
                strings.paceAdvice(stats.worstPace),
              ].join(' '),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _buildLongThinks(BuildContext context, MistakeStats stats) {
    final thinks = stats.longThinks();
    if (thinks.isEmpty) return null;
    final strings = context.strings;
    return SectionCard(
      title: strings.longThinks,
      hint: strings.longThinksHint,
      child: Column(
        children: [
          for (final think in thinks)
            ListTile(
              title: Text(
                strings.longThink(
                  think.game.playedAt,
                  think.move.number,
                  think.move.san,
                ),
              ),
              subtitle: Text(
                strings.longThinkNote(
                  share: think.share,
                  isMistake: think.isMistake,
                  ranLow: think.ranLow,
                ),
              ),
              trailing: Text(
                strings.thinkTime(think.move.spent),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              onTap: () => _openGame(context, think.game.id),
            ),
        ],
      ),
    );
  }

  /// O'yin yurishlari statistikada yo'q: ro'yxatdan yoki saytdan olinadi.
  Future<void> _openGame(BuildContext context, String id) async {
    final known = [...services.store.imported, ...await recentGames()];
    var game = known.where((g) => g.id == id).firstOrNull;
    if (game == null && !ChessGame.isImportedId(id)) {
      try {
        final found = await services.clientOf(user.site).gamesByIds([id]);
        game = found.where((g) => g.id == id).firstOrNull;
      } on Exception {
        // Pastda aytiladi.
      }
    }
    if (!context.mounted) return;
    if (game == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.strings.gameNotLoaded)));
      return;
    }
    openGame(
      context,
      game: game,
      userSide: game.sideOf(user.username),
      services: services,
    );
  }

  Widget _buildPhases(BuildContext context, MistakeStats stats) {
    final strings = context.strings;
    final rates = {
      for (final phase in GamePhase.values)
        phase: switch (stats.inPhase(phase)) {
          (:final moves, :final mistakes) when moves >= _minPhaseMoves =>
            100 * mistakes / moves,
          _ => null,
        },
    };
    final max = rates.values.nonNulls.fold(0.0, math.max);
    return SectionCard(
      title: strings.phases,
      hint: strings.phasesHint,
      child: Column(
        children: [
          for (final MapEntry(key: phase, value: rate) in rates.entries)
            BarRow(
              label: strings.phase(phase),
              value: rate == null ? strings.littleData : strings.perGame(rate),
              fraction: rate == null || max == 0 ? 0 : rate / max,
            ),
        ],
      ),
    );
  }
}

class _Openings extends StatefulWidget {
  const _Openings({
    super.key,
    required this.services,
    required this.user,
    required this.recentGames,
  });

  final AppServices services;
  final ChessProfile user;
  final Future<List<ChessGame>> Function() recentGames;

  @override
  State<_Openings> createState() => _OpeningsState();
}

class _OpeningsState extends State<_Openings>
    with AutomaticKeepAliveClientMixin {
  OpeningStats? _stats;
  bool _hasImported = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final names = await loadOpeningNames();
    final games = await widget.recentGames();
    if (!mounted) return;
    setState(() {
      _hasImported = games.any((g) => ChessGame.isImportedId(g.id));
      _stats = OpeningStats(
        games: games,
        sideOf: (game) => game.sideOf(widget.user.username),
        names: names,
        analysed: widget.services.store.stats,
      );
    });
  }

  void _open(OpeningRecord record) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OpeningGamesScreen(
        services: widget.services,
        user: widget.user,
        record: record,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final strings = context.strings;
    final stats = _stats;
    if (stats == null) return const Center(child: CircularProgressIndicator());
    if (stats.games == 0) return Center(child: Text(strings.noOpeningsTitle));
    final lists = [
      for (final side in Side.values)
        OpeningList(side: side, records: stats.of(side), onSelect: _open),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= wideBreakpoint;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Text(
                    strings.openingsBasis(stats.games, imported: _hasImported),
                  ),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 12,
                      children: [
                        for (final list in lists) Expanded(child: list),
                      ],
                    )
                  else
                    ...lists,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({required this.label, required this.value, this.note});

  final String label;
  final String value;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: muted),
        Text(
          value,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
        if (note case final note?) Text(note, style: muted),
      ],
    );
  }
}
