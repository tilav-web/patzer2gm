import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../formatting.dart';
import '../l10n/strings.dart';
import '../remote/remote_config.dart';
import '../theme.dart';
import '../widgets/empty_page.dart';
import '../widgets/mistake_charts.dart';
import 'endgames_screen.dart';
import 'openings_screen.dart';
import 'puzzles_screen.dart';
import 'training_screen.dart';

/// Mashqlar bosh sahifasi: bugungi ish, keyingi kunlar va mavzu tanlash.
class TrainingHubScreen extends StatelessWidget {
  const TrainingHubScreen({
    super.key,
    required this.services,
    required this.onChooseGames,
  });

  /// Jadvalda alohida ko'rsatiladigan kunlar.
  static const _days = 7;

  final AppServices services;

  /// Tahlil uchun o'yin tanlashga o'tadi.
  final VoidCallback onChooseGames;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.training)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: services.store,
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) =>
              _buildPage(context, wide: box.maxWidth >= wideBreakpoint),
        ),
      ),
    ),
  );

  Widget _buildPage(BuildContext context, {required bool wide}) {
    final store = services.store;
    final all = store.exercises;
    if (all.isEmpty && store.hiddenExercises == 0) {
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          children: [
            // Birinchi qadam past oynada ham ko'rinib tursin.
            EmptyPage(
              icon: Icons.track_changes_rounded,
              title: context.strings.noExercisesTitle,
              text: context.strings.noExercisesText,
              action: context.strings.chooseGames,
              onAction: onChooseGames,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: _buildLessons(context),
              ),
            ),
          ],
        ),
      );
    }
    final today = _buildToday(context, all);
    final lessons = _buildLessons(context);
    final schedule = _buildSchedule(context, all);
    final topics = _buildTopics(context, all);
    final phases = _buildPhases(context, all);
    final time = _buildTimeTrouble(context, all);
    final restore = store.hiddenExercises == 0
        ? null
        : TextButton(
            onPressed: store.restoreExercises,
            child: Text(context.strings.restoreRemoved(store.hiddenExercises)),
          );
    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: children,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Expanded(
                      child: column([today, lessons, ?schedule, ?restore]),
                    ),
                    Expanded(child: column([topics, phases, ?time])),
                  ],
                )
              : column([
                  today,
                  lessons,
                  topics,
                  phases,
                  ?time,
                  ?schedule,
                  ?restore,
                ]),
        ),
      ),
    );
  }

  /// Boshqotirmalar, boshlash va yakunlash darslariga kirish.
  Widget _buildLessons(BuildContext context) {
    final strings = context.strings;
    final settings = services.settings;
    return ListenableBuilder(
      listenable: Listenable.merge([
        settings,
        services.config,
        services.lessonStore,
        services.puzzles,
      ]),
      builder: (context, _) {
        final lessons = services.lessonStore.lessons;
        final openings = [for (final lesson in lessons.openings) lesson.id];
        final endgames = [for (final lesson in lessons.endgames) lesson.id];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (services.config.isOn(Feature.puzzles) &&
                services.puzzles.content.isNotEmpty)
              _LessonsCard(
                icon: Icons.extension_outlined,
                title: strings.puzzles,
                hint: strings.puzzlesHint,
                done: services.puzzles.solvedCount,
                total: services.puzzles.content.length,
                progress: strings.puzzlesSolved,
                screen: () => PuzzlesScreen(services: services),
              ),
            _LessonsCard(
              icon: Icons.school_outlined,
              title: strings.startOfGame,
              hint: strings.startOfGameHint,
              progress: strings.startOfGameProgress,
              done: openings.where(settings.learnedOpenings.contains).length,
              total: openings.length,
              screen: () => OpeningsScreen(services: services),
            ),
            if (services.config.isOn(Feature.endgames))
              _LessonsCard(
                icon: Icons.flag_outlined,
                title: strings.endgames,
                hint: strings.endgamesCardHint,
                progress: strings.startOfGameProgress,
                done: endgames.where(settings.learnedEndgames.contains).length,
                total: endgames.length,
                screen: () => EndgamesScreen(services: services),
              ),
          ],
        );
      },
    );
  }

  void _train(BuildContext context, List<Exercise> exercises) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              TrainingScreen(services: services, exercises: exercises),
        ),
      );

  Widget _buildToday(BuildContext context, List<Exercise> all) {
    final strings = context.strings;
    final due = services.store.dueExercises(DateTime.now());
    final repeats = due.where((e) => e.due != null).length;
    final learned = all.where((e) => e.isLearned).length;
    const muted = TextStyle(color: creamMuted, fontSize: 14);
    return Material(
      color: pine,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              due.isEmpty
                  ? strings.trainingCardDone
                  : strings.trainingCardDue(due.length),
              style: const TextStyle(
                color: gold,
                fontSize: 23,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (due.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                strings.dueParts(repeats: repeats, fresh: due.length - repeats),
                style: muted,
              ),
            ],
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: all.isEmpty ? 0 : learned / all.length,
              color: gold,
              backgroundColor: const Color(0xFF1C4C3A),
            ),
            const SizedBox(height: 6),
            Text(strings.learned(learned, all.length), style: muted),
            const SizedBox(height: 4),
            Text(strings.learnedHint(Exercise.learnedBox), style: muted),
            const SizedBox(height: 14),
            if (due.isNotEmpty)
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TrainingScreen(services: services),
                  ),
                ),
                child: Text(strings.startTraining),
              )
            else if (all.isNotEmpty)
              FilledButton(
                onPressed: () =>
                    _train(context, services.store.exercisesWhere((_) => true)),
                child: Text(strings.practiceAnyway),
              ),
          ],
        ),
      ),
    );
  }

  /// Takrorlash qaysi kunga belgilangani.
  Widget? _buildSchedule(BuildContext context, List<Exercise> all) {
    final strings = context.strings;
    final now = DateTime.now();
    final days = <int, int>{};
    var later = 0;
    for (final exercise in all) {
      final due = exercise.due;
      if (due == null || exercise.isLearned || exercise.isDue(now)) continue;
      final day = daysBetween(now, due);
      day > _days ? later++ : days[day] = (days[day] ?? 0) + 1;
    }
    if (days.isEmpty && later == 0) return null;
    final rows = [
      for (final day in days.keys.toList()..sort())
        (
          strings.dayAhead(DateTime(now.year, now.month, now.day + day), day),
          days[day]!,
        ),
      if (later > 0) (strings.laterDays, later),
    ];
    return _section(
      context,
      title: strings.scheduleTitle,
      hint: strings.scheduleHint,
      rows: [for (final (label, count) in rows) (label, count, null)],
    );
  }

  Widget _buildTopics(BuildContext context, List<Exercise> all) {
    final strings = context.strings;
    final counts = <ReasonKind, int>{};
    for (final exercise in all) {
      final kind = exercise.review.reason!.kind;
      counts[kind] = (counts[kind] ?? 0) + 1;
    }
    final kinds = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return _topics(
      context,
      title: strings.topicsTitle,
      hint: strings.topicsHint,
      topics: [
        for (final kind in kinds)
          (
            strings.coach.mistakeKind(kind),
            (e) => e.review.reason!.kind == kind,
          ),
      ],
    );
  }

  /// Vaqti oz qolganda qilinganlari. Bunday xato bo'lmasa, ko'rinmaydi.
  Widget? _buildTimeTrouble(BuildContext context, List<Exercise> all) =>
      !all.any((e) => e.lowOnTime)
      ? null
      : _topics(
          context,
          title: context.strings.byTime,
          topics: [(context.strings.timeTrouble, (e) => e.lowOnTime)],
        );

  Widget _buildPhases(BuildContext context, List<Exercise> all) {
    final strings = context.strings;
    return _topics(
      context,
      title: strings.phases,
      topics: [
        for (final phase in GamePhase.values)
          (strings.phase(phase), (e) => GamePhase.of(e.position) == phase),
      ],
    );
  }

  /// Mavzular va har birida nechta mashq borligi. Bo'shlari ko'rinmaydi.
  Widget _topics(
    BuildContext context, {
    required String title,
    String? hint,
    required List<(String, bool Function(Exercise))> topics,
  }) => _section(
    context,
    title: title,
    hint: hint,
    rows: [
      for (final (label, matches) in topics)
        if (services.store.exercisesWhere(matches) case final found
            when found.isNotEmpty)
          (label, found.length, () => _train(context, found)),
    ],
  );

  Widget _section(
    BuildContext context, {
    required String title,
    String? hint,
    required List<(String, int, VoidCallback?)> rows,
  }) {
    final theme = Theme.of(context);
    final max = rows.fold(1, (max, row) => row.$2 > max ? row.$2 : max);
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
            if (hint != null)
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
            for (final (label, count, onTap) in rows)
              BarRow(
                label: label,
                value: '$count',
                fraction: count / max,
                onTap: onTap,
              ),
          ],
        ),
      ),
    );
  }
}

/// Darslar bo'limiga olib kiradigan karta.
class _LessonsCard extends StatelessWidget {
  const _LessonsCard({
    required this.icon,
    required this.title,
    required this.hint,
    required this.done,
    required this.total,
    required this.progress,
    required this.screen,
  });

  final IconData icon;
  final String title;
  final String hint;
  final int done;
  final int total;
  final String Function(int done, int total) progress;
  final Widget Function() screen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => screen())),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, size: 32, color: theme.colorScheme.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    Text(hint, style: muted),
                    if (done > 0) Text(progress(done, total), style: muted),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
