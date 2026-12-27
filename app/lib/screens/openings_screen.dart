import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../l10n/strings.dart';
import '../openings/opening_lessons.dart';
import '../theme.dart';
import '../widgets/section_card.dart';
import 'opening_lesson_screen.dart';
import 'opening_rules_screen.dart';

/// O'yinni qanday boshlash: asosiy qoidalar va mashhur debyutlar.
class OpeningsScreen extends StatelessWidget {
  const OpeningsScreen({super.key, required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.startOfGame)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) =>
              _buildPage(context, wide: box.maxWidth >= wideBreakpoint),
        ),
      ),
    ),
  );

  Widget _buildPage(BuildContext context, {required bool wide}) {
    final strings = context.strings;
    final rules = _RulesCard(
      onOpen: () => _open(context, const OpeningRulesScreen()),
    );
    final white = _lessons(context, strings.withWhite, Side.white);
    final black = _lessons(context, strings.withBlack, Side.black);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              rules,
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Expanded(child: white),
                    Expanded(child: black),
                  ],
                )
              else ...[
                white,
                black,
              ],
            ],
          ),
        ),
      ),
    );
  }

  static void _open(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  Widget _lessons(BuildContext context, String title, Side side) => SectionCard(
    title: title,
    child: Column(
      children: [
        for (final lesson in OpeningLesson.values)
          if (lesson.side == side)
            _LessonRow(
              lesson: lesson,
              isLearned: settings.learnedOpenings.contains(lesson),
              onTap: () => _open(
                context,
                OpeningLessonScreen(lesson: lesson, settings: settings),
              ),
            ),
      ],
    ),
  );
}

class _RulesCard extends StatelessWidget {
  const _RulesCard({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Material(
      color: pine,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.openingRulesTitle,
              style: const TextStyle(
                color: gold,
                fontSize: 23,
                height: 1.2,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              strings.openingRulesHint,
              style: const TextStyle(color: creamMuted, fontSize: 14),
            ),
            const SizedBox(height: 12),
            for (final rule in OpeningRule.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${rule.index + 1}. ${strings.openingRules[rule]!.title}',
                  style: const TextStyle(color: cream, fontSize: 15),
                ),
              ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: onOpen,
              child: Text(strings.openingRulesOpen),
            ),
          ],
        ),
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({
    required this.lesson,
    required this.isLearned,
    required this.onTap,
  });

  final OpeningLesson lesson;
  final bool isLearned;
  final VoidCallback onTap;

  static const _boardSize = 72.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = context.strings;
    final text = strings.openingTexts[lesson]!;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            ExcludeSemantics(
              child: StaticChessboard(
                size: _boardSize,
                orientation: lesson.side,
                fen: lesson.face.fen,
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
                  Text(text.name, style: theme.textTheme.titleMedium),
                  Text(
                    text.why,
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
              semanticLabel: isLearned ? strings.openingLearned : null,
            ),
          ],
        ),
      ),
    );
  }
}
