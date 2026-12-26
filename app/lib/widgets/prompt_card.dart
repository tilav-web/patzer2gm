import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../app_store.dart';
import '../game_controller.dart';
import 'strong_net_progress.dart';

/// Tahlildan oldingi ogohlantirish yoki taklif.
class PromptCard extends StatelessWidget {
  const PromptCard({super.key, required this.controller, required this.prompt});

  final GameController controller;
  final AnalysisPrompt prompt;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final old = c.oldAnalyses;
    final strings = context.strings;
    final (icon, title, text, action, skip) = switch (prompt) {
      AnalysisPrompt.lowBattery => (
        Icons.battery_alert,
        strings.lowBatteryTitle(c.device.battery ?? 0),
        strings.lowBatteryText,
        null,
        strings.continueAnyway,
      ),
      AnalysisPrompt.lowStorage => (
        Icons.sd_card_alert,
        strings.lowStorageTitle(c.device.freeBytes ?? 0),
        old.isEmpty
            ? strings.lowStorageText
            : strings.lowStorageClean(
                count: old.length,
                bytes: old.fold(0, (sum, a) => sum + a.bytes),
                kept: AppStore.recentCount,
              ),
        old.isEmpty
            ? null
            : FilledButton.icon(
                onPressed: c.cleanOldAndContinue,
                icon: const Icon(Icons.cleaning_services_outlined),
                label: Text(strings.cleanAndStart),
              ),
        strings.startAnyway,
      ),
      AnalysisPrompt.strongOffer => (
        Icons.memory,
        strings.strongOfferTitle,
        strings.strongOfferText(c.strongNet.size),
        StrongNetProgress(net: c.strongNet, onDownload: c.downloadStrongNet),
        strings.continueWithCurrent,
      ),
    };
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: strings.close,
                  onPressed: c.dismissPrompt,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(text),
            ),
            const SizedBox(height: 8),
            ?action,
            TextButton(onPressed: c.skipPrompt, child: Text(skip)),
          ],
        ),
      ),
    );
  }
}
