import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../widgets/mistake_charts.dart';
import 'training_screen.dart';

/// Tahlil qilingan o'yinlardagi xatolar: qaysi turi ko'p va qachon.
///
/// Yangi o'yinlarni tahlil qilish tanlansa, `true` bilan yopiladi.
class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key, required this.services});

  /// Bundan kam yurishda xatolar ulushi tasodifiy bo'ladi.
  static const _minPhaseMoves = 30;

  final AppServices services;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.stats)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: services.store,
        builder: (context, _) {
          final stats = services.store.stats;
          return stats.games.isEmpty
              ? _buildEmpty(context)
              : _buildStats(context, stats);
        },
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
                onPressed: () => Navigator.of(context).pop(true),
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
    final games = _Section(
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
                        Expanded(child: _column([?kinds, games])),
                      ],
                    )
                  else
                    _column([weakness, numbers, ?kinds, phases, games]),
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
      return _Section(title: strings.noMistakes, child: const SizedBox());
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
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TrainingScreen(services: services, kind: kind),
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
    return _Section(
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
    return _Section(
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

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.hint});

  final String title;
  final String? hint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(title, style: theme.textTheme.titleMedium),
            ),
            if (hint case final hint?)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
                child: Text(
                  hint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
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
