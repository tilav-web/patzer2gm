import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../openings/opening_lessons.dart';
import '../theme.dart';
import '../widgets/lesson_parts.dart';
import '../widgets/section_card.dart';
import 'opening_lesson_screen.dart';
import 'opening_rules_screen.dart';

/// O'yinni qanday boshlash: asosiy qoidalar va mashhur debyutlar.
class OpeningsScreen extends StatelessWidget {
  const OpeningsScreen({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.startOfGame)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: services.settings,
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
            LessonRow(
              fen: lesson.face.fen,
              side: lesson.side,
              name: context.strings.openingTexts[lesson]!.name,
              text: context.strings.openingTexts[lesson]!.why,
              isLearned: services.settings.learnedOpenings.contains(lesson),
              onTap: () => _open(
                context,
                OpeningLessonScreen(lesson: lesson, services: services),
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
