import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import 'glyph_badge.dart';

/// Yurish nega yaxshi: har bir maqsad alohida qatorda.
class IdeaTexts extends StatelessWidget {
  const IdeaTexts(
    this.ideas, {
    super.key,
    required this.mine,
    this.color = ideaColor,
  });

  final List<MoveIdea> ideas;

  /// Yurishni foydalanuvchi qilganmi.
  final bool mine;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final idea in ideas)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lightbulb, size: 22, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.strings.coach.idea(idea, mine: mine),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
