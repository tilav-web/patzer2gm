import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../endgames/endgame_lessons.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../widgets/lesson_parts.dart';
import '../widgets/section_card.dart';
import 'endgame_lesson_screen.dart';

/// Endshpil darslari, maqsadi bo'yicha.
class EndgamesScreen extends StatelessWidget {
  const EndgamesScreen({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return Scaffold(
      appBar: AppBar(title: Text(strings.endgames)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            services.settings,
            services.lessonStore,
          ]),
          builder: (context, _) => LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= wideBreakpoint;
              Widget goals(List<EndgameGoal> goals) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [for (final goal in goals) _lessons(context, goal)],
              );
              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [
                        Text(strings.endgamesHint),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 12,
                            children: [
                              Expanded(
                                child: goals(const [
                                  EndgameGoal.mate,
                                  EndgameGoal.draw,
                                ]),
                              ),
                              Expanded(child: goals(const [EndgameGoal.win])),
                            ],
                          )
                        else
                          goals(EndgameGoal.values),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _lessons(BuildContext context, EndgameGoal goal) {
    final strings = context.strings;
    return SectionCard(
      title: strings.endgameGoal(goal),
      child: Column(
        children: [
          for (final lesson in services.lessonStore.lessons.endgames)
            if (lesson.goal == goal)
              LessonRow(
                fen: lesson.fen,
                side: lesson.side,
                name: lesson.name.of(strings),
                text: lesson.why.of(strings),
                isLearned: services.settings.learnedEndgames.contains(
                  lesson.id,
                ),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        EndgameLessonScreen(lesson: lesson, services: services),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
