import 'package:material_ui/material_ui.dart';

import '../friend.dart';
import '../friend_studies.dart';
import '../l10n/strings.dart';

/// Do'stning kuchi o'rganilayotgani. Tugagan bo'lsa, hech narsa ko'rinmaydi.
class StudyProgress extends StatelessWidget {
  const StudyProgress({
    super.key,
    required this.friend,
    required this.studies,
    this.explains = false,
  });

  final Friend friend;
  final FriendStudies studies;

  /// Hozir nima tayyorligini aytish va to'xtaganini davom ettirish.
  final bool explains;

  @override
  Widget build(BuildContext context) {
    final state = studies.stateOf(friend);
    if (state == null) return const SizedBox.shrink();
    final strings = context.strings;
    final progress = studies.progressOf(friend);
    final stopped =
        state == StudyState.failed || state == StudyState.lowBattery;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(switch (state) {
            StudyState.running => strings.studying((progress * 100).round()),
            StudyState.waiting => strings.studyWaiting,
            StudyState.lowBattery => strings.studyLowBattery,
            StudyState.failed => strings.studyFailed,
          }),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: progress),
          if (explains) ...[
            const SizedBox(height: 6),
            if (friend.skill == null)
              Text(
                strings.studyingNote,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (stopped)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: studies.resume,
                  child: Text(strings.continueStudy),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
