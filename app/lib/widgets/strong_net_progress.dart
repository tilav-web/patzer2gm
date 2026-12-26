import 'package:material_ui/material_ui.dart';

import '../strong_net.dart';

/// Kuchli dvijokni yuklash holati: xato, jarayon va tugma.
class StrongNetProgress extends StatelessWidget {
  const StrongNetProgress({
    super.key,
    required this.net,
    required this.onDownload,
  });

  final StrongNet net;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: net,
    builder: (context, _) {
      final percent = '${(net.progress * 100).floor()}%';
      if (net.state == StrongNetState.downloading) {
        return Row(
          children: [
            Expanded(child: LinearProgressIndicator(value: net.progress)),
            const SizedBox(width: 10),
            Text(percent),
            TextButton(onPressed: net.cancel, child: const Text("To'xtatish")),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (net.error case final error?)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          FilledButton.icon(
            onPressed: onDownload,
            icon: const Icon(Icons.download),
            label: Text(
              net.progress > 0 ? 'Davom ettirish ($percent)' : 'Yuklash',
            ),
          ),
        ],
      );
    },
  );
}
