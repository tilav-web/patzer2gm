import 'package:chessground/chessground.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../remote/remote_config.dart';
import '../screens/puzzle_screen.dart';
import '../theme.dart';

/// Kun boshqotirmasi: holati ko'rinib turadi, bosilsa ochiladi.
class DailyCard extends StatelessWidget {
  const DailyCard({super.key, required this.services});

  static const _boardSize = 88.0;

  final AppServices services;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([services.puzzles, services.config]),
    builder: (context, _) {
      final now = DateTime.now();
      final puzzle = services.puzzles.daily(now);
      if (puzzle == null || !services.config.isOn(Feature.puzzles)) {
        return const SizedBox.shrink();
      }
      final strings = context.strings;
      final theme = Theme.of(context);
      final solved = services.puzzles.isDailySolved(now);
      return Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => PuzzleScreen(
                services: services,
                title: strings.dailyPuzzle,
                puzzles: [puzzle],
                day: now,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: StaticChessboard(
                    size: _boardSize,
                    orientation: puzzle.side,
                    fen: puzzle.positionAt(0).fen,
                    settings: StaticChessboardSettings(
                      colorScheme: context.boardTheme.colors,
                      borderRadius: const BorderRadius.all(Radius.circular(6)),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        strings.dailyPuzzle,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        solved
                            ? strings.dailyPuzzleDone
                            : '${strings.sideToMove(puzzle.side)}. '
                                  '${strings.puzzleRating(puzzle.rating)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  solved ? Icons.check_circle : Icons.chevron_right,
                  color: solved ? theme.colorScheme.primary : null,
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
