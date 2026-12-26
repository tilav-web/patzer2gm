import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../batch_analysis.dart';
import '../game_analysis.dart';
import '../l10n/strings.dart';

/// O'yinlar belgilanayotganda ekran pastida turadi.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.selected,
    required this.level,
    required this.onCancel,
    required this.onStart,
  });

  final List<ChessGame> selected;
  final AnalysisLevel level;
  final VoidCallback onCancel;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      shape: Border(top: BorderSide(color: colors.outlineVariant)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              IconButton(
                tooltip: strings.cancel,
                onPressed: onCancel,
                icon: const Icon(Icons.close),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.selected(selected.length, BatchAnalysis.maxGames),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (selected.isNotEmpty)
                      Text(
                        strings.aboutTime(
                          BatchAnalysis.timeFor(selected, level),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: selected.isEmpty ? null : onStart,
                child: Text(strings.analyse),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
