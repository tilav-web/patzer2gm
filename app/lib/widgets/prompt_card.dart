import 'package:material_ui/material_ui.dart';

import '../app_store.dart';
import '../formatting.dart';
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
    final (icon, title, text, action, skip) = switch (prompt) {
      AnalysisPrompt.lowBattery => (
        Icons.battery_alert,
        'Zaryad kam: ${c.device.battery}%',
        "Tahlil batareyani tez sarflaydi. Quvvatlagichga ulab, keyin davom "
            'ettirgan yaxshi.',
        null,
        'Baribir davom etish',
      ),
      AnalysisPrompt.lowStorage => (
        Icons.sd_card_alert,
        'Qurilmada joy kam: ${formatBytes(c.device.freeBytes ?? 0)} qoldi',
        old.isEmpty
            ? 'Tahlil saqlanmay qolishi mumkin. Keraksiz fayllardan joy '
                  "bo'shating."
            : '${old.length} ta eski tahlilni tozalab, '
                  "${formatBytes(old.fold(0, (sum, a) => sum + a.bytes))} bo'shatish "
                  'mumkin. Oxirgi ${AppStore.recentCount} tasi va sevimlilar qoladi.',
        old.isEmpty
            ? null
            : FilledButton.icon(
                onPressed: c.cleanOldAndContinue,
                icon: const Icon(Icons.cleaning_services_outlined),
                label: const Text('Eskilarini tozalab, boshlash'),
              ),
        'Baribir boshlash',
      ),
      AnalysisPrompt.strongOffer => (
        Icons.memory,
        'Kuchliroq dvijok kerakmi?',
        'Nozik xatolarni aniqroq topadi. ${formatBytes(c.strongNet.size)} bir '
            'marta yuklanadi, Wi-Fi tavsiya qilinadi.',
        StrongNetProgress(net: c.strongNet, onDownload: c.downloadStrongNet),
        'Hozirgisi bilan davom etish',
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
                  tooltip: 'Yopish',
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
