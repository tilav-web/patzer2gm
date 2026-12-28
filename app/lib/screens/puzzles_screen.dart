import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../puzzles/puzzle.dart';
import '../widgets/daily_card.dart';
import '../widgets/section_card.dart';
import 'puzzle_screen.dart';

/// Boshqotirmalar: kunlik, keyin mavzu va daraja bo'yicha.
class PuzzlesScreen extends StatelessWidget {
  const PuzzlesScreen({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.puzzles)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([services.settings, services.puzzles]),
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  DailyCard(services: services),
                  _buildTopics(context),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildTopics(BuildContext context) {
    final strings = context.strings;
    final settings = services.settings;
    return SectionCard(
      title: strings.puzzleTopics,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SegmentedButton<PuzzleLevel>(
              showSelectedIcon: false,
              segments: [
                for (final level in PuzzleLevel.values)
                  ButtonSegment(
                    value: level,
                    label: Text(strings.puzzleLevel(level)),
                  ),
              ],
              selected: {settings.puzzleLevel},
              onSelectionChanged: (selected) =>
                  settings.puzzleLevel = selected.single,
            ),
          ),
          for (final theme in PuzzleTheme.values)
            if (services.puzzles.select(theme, settings.puzzleLevel)
                case final puzzles when puzzles.isNotEmpty)
              _Topic(services: services, theme: theme, puzzles: puzzles),
        ],
      ),
    );
  }
}

class _Topic extends StatelessWidget {
  const _Topic({
    required this.services,
    required this.theme,
    required this.puzzles,
  });

  final AppServices services;
  final PuzzleTheme theme;
  final List<Puzzle> puzzles;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = Theme.of(context).colorScheme;
    final (title, text) = strings.puzzleTheme(theme);
    final left = [
      for (final puzzle in puzzles)
        if (!services.puzzles.isSolved(puzzle)) puzzle,
    ];
    final solved = puzzles.length - left.length;
    return ListTile(
      title: Text(title),
      subtitle: Text(text),
      trailing: left.isEmpty
          ? Icon(
              Icons.check_circle,
              color: colors.primary,
              semanticLabel: strings.puzzlesSolved(solved, puzzles.length),
            )
          : Text(
              '$solved/${puzzles.length}',
              semanticsLabel: strings.puzzlesSolved(solved, puzzles.length),
            ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PuzzleScreen(
            services: services,
            title: title,
            // Hammasi yechilgan bo'lsa, boshidan.
            puzzles: left.isEmpty ? puzzles : left,
          ),
        ),
      ),
    );
  }
}
