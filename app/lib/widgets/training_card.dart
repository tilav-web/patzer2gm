import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../app_services.dart';
import '../screens/training_hub_screen.dart';
import '../screens/training_screen.dart';
import '../theme.dart';

/// Ro'yxat tepasidagi mashg'ulotga kirish.
class TrainingCard extends StatelessWidget {
  const TrainingCard({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final store = services.store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final all = store.exercises;
        final due = store.dueExercises(DateTime.now()).length;
        final text = all.isEmpty
            ? context.strings.trainingCardEmpty
            : due == 0
            ? context.strings.trainingCardDone
            : context.strings.trainingCardDue(due);
        return Material(
          color: pine,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => all.isEmpty
                    ? TrainingScreen(services: services)
                    : TrainingHubScreen(services: services),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.strings.training,
                          style: const TextStyle(
                            color: cream,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          text,
                          style: const TextStyle(
                            color: creamMuted,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: due > 0 ? gold : const Color(0xFF1C4C3A),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      size: 30,
                      color: due > 0 ? pine : cream,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
