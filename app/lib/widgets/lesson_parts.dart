import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme.dart';

/// Darsning nechanchi qadami.
class LessonProgress extends StatelessWidget {
  const LessonProgress({super.key, required this.done, required this.count});

  final int done;
  final int count;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: LinearProgressIndicator(value: done / count)),
      const SizedBox(width: 12),
      Text('$done/$count', style: const TextStyle(fontWeight: FontWeight.w700)),
    ],
  );
}

/// Doska yonidagi izoh: sarlavha va matn juftliklari.
class LessonInfo extends StatelessWidget {
  const LessonInfo(this.sections, {super.key});

  final List<(String, String)> sections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, (title, body)) in sections.indexed) ...[
              if (i > 0) const SizedBox(height: 14),
              Text(title, style: theme.titleLarge),
              const SizedBox(height: 6),
              Text(body, style: theme.bodyLarge),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pastdagi bitta yoki ikkita tugma.
class LessonActions extends StatelessWidget {
  const LessonActions({super.key, this.secondary, required this.primary});

  final (String, VoidCallback?)? secondary;
  final (String, VoidCallback?) primary;

  @override
  Widget build(BuildContext context) {
    Widget label(String text) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(text));
    return Row(
      spacing: 10,
      children: [
        if (secondary case final action?)
          Expanded(
            child: OutlinedButton(
              onPressed: action.$2,
              child: label(action.$1),
            ),
          ),
        Expanded(
          child: FilledButton(onPressed: primary.$2, child: label(primary.$1)),
        ),
      ],
    );
  }
}

/// Ro'yxatdagi dars: kichik doska, nomi va qisqa izohi.
class LessonRow extends StatelessWidget {
  const LessonRow({
    super.key,
    required this.fen,
    required this.side,
    required this.name,
    required this.text,
    required this.isLearned,
    required this.onTap,
  });

  final String fen;
  final Side side;
  final String name;
  final String text;
  final bool isLearned;
  final VoidCallback onTap;

  static const _boardSize = 72.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            ExcludeSemantics(
              child: StaticChessboard(
                size: _boardSize,
                orientation: side,
                fen: fen,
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
                  Text(name, style: theme.textTheme.titleMedium),
                  Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isLearned ? Icons.check_circle : Icons.chevron_right,
              color: isLearned ? colors.primary : colors.onSurfaceVariant,
              semanticLabel: isLearned ? context.strings.openingLearned : null,
            ),
          ],
        ),
      ),
    );
  }
}
