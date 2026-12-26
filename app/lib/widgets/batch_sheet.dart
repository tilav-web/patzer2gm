import 'package:material_ui/material_ui.dart';

import '../batch_analysis.dart';
import '../l10n/strings.dart';

/// Qaysi o'yinlar tahlil qilinadi.
enum BatchChoice { latest, losses, manual }

Future<BatchChoice?> showBatchSheet(BuildContext context) =>
    showModalBottomSheet<BatchChoice>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (context) {
        final strings = context.strings;
        final text = Theme.of(context).textTheme;
        const count = BatchAnalysis.maxGames;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(strings.batchTitle, style: text.titleLarge),
                ),
                for (final (choice, icon, title, subtitle) in [
                  (
                    BatchChoice.latest,
                    Icons.history,
                    strings.latestGames(count),
                    strings.latestGamesText,
                  ),
                  (
                    BatchChoice.losses,
                    Icons.trending_down,
                    strings.latestLosses(count),
                    strings.latestLossesText,
                  ),
                  (
                    BatchChoice.manual,
                    Icons.checklist,
                    strings.chooseManually,
                    strings.chooseManuallyText(count),
                  ),
                ])
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    leading: Icon(icon),
                    title: Text(title, style: text.titleMedium),
                    subtitle: Text(subtitle),
                    onTap: () => Navigator.of(context).pop(choice),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(strings.batchNote, style: text.bodySmall),
                ),
              ],
            ),
          ),
        );
      },
    );
