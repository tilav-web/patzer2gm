import 'package:material_ui/material_ui.dart';

import '../batch_analysis.dart';
import '../l10n/strings.dart';
import 'sheet.dart';

/// Qaysi o'yinlar tahlil qilinadi.
enum BatchChoice { latest, losses, manual }

Future<BatchChoice?> showBatchSheet(
  BuildContext context, {
  required bool continuesInBackground,
}) => showSheet(context, (context) {
  final strings = context.strings;
  final text = Theme.of(context).textTheme;
  const count = BatchAnalysis.maxGames;
  return SheetBody(
    title: strings.batchTitle,
    padding: 8,
    children: [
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
        child: Text(
          strings.batchNote(continues: continuesInBackground),
          style: text.bodySmall,
        ),
      ),
    ],
  );
});
