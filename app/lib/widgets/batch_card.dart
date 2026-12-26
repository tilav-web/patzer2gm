import 'package:material_ui/material_ui.dart';

import '../batch_analysis.dart';
import '../l10n/strings.dart';

/// Bir nechta o'yin tahlilining borishi, natijasi yoki to'xtash sababi.
class BatchCard extends StatelessWidget {
  const BatchCard({super.key, required this.batch, required this.onShowStats});

  final BatchAnalysis batch;
  final VoidCallback onShowStats;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final b = batch;
    return switch (b.state) {
      BatchState.idle => const SizedBox.shrink(),
      BatchState.running => _buildRunning(context),
      BatchState.paused => _Message(
        icon: Icons.pause_circle_outline,
        title: strings.batchPaused(b.done, b.total),
        text: strings.batchPausedText,
        action: strings.continueBatch(b.total - b.done),
        onAction: b.resume,
        onClose: b.close,
      ),
      BatchState.finished => _Message(
        icon: Icons.check_circle_outline,
        title: strings.batchDone(b.total),
        text: strings.batchDoneText,
        action: strings.showStats,
        onAction: () {
          b.close();
          onShowStats();
        },
        onClose: b.close,
      ),
      BatchState.lowBattery => _Message(
        icon: Icons.battery_alert,
        title: strings.lowBatteryTitle(b.device.battery ?? 0),
        text: strings.lowBatteryText,
        action: strings.continueAnyway,
        onAction: b.resume,
        onClose: b.close,
      ),
      BatchState.lowStorage => _Message(
        icon: Icons.sd_card_alert,
        title: strings.lowStorageTitle(b.device.freeBytes ?? 0),
        text: strings.lowStorageText,
        action: strings.startAnyway,
        onAction: b.resume,
        onClose: b.close,
      ),
      BatchState.engineMissing => _Message(
        icon: Icons.error_outline,
        title: strings.batchFailed,
        text: strings.engineMissing,
        onClose: b.close,
      ),
      BatchState.engineFailed => _Message(
        icon: Icons.error_outline,
        title: strings.batchFailed,
        text: strings.batchFailedText(b.done, b.total),
        action: strings.tryAgain,
        onAction: b.resume,
        onClose: b.close,
      ),
    };
  }

  Widget _buildRunning(BuildContext context) {
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    strings.batchProgress(batch.done, batch.total),
                    style: text.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: batch.isStopping ? null : batch.stop,
                  child: Text(
                    batch.isStopping ? strings.stopping : strings.stop,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(value: batch.progress),
                  const SizedBox(height: 8),
                  Text(
                    batch.isWaiting
                        ? strings.batchWaiting
                        : strings.batchLeft(batch.remainingTime),
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    required this.onClose,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Card(
    color: Theme.of(context).colorScheme.secondaryContainer,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 14),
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
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: context.strings.close,
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Padding(padding: const EdgeInsets.only(right: 8), child: Text(text)),
          if (action case final action?) ...[
            const SizedBox(height: 10),
            FilledButton(onPressed: onAction, child: Text(action)),
          ],
        ],
      ),
    ),
  );
}
