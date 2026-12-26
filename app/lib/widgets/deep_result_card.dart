import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../video/video_moves.dart' show moveLabel;
import 'glyph_badge.dart';

/// Chuqur tahlil nimani o'zgartirgani. Yurish bosilsa, o'sha joyga o'tadi.
class DeepResultCard extends StatefulWidget {
  const DeepResultCard({
    super.key,
    required this.changes,
    required this.steps,
    required this.onSelect,
    this.onClose,
  });

  final List<ReviewChange> changes;
  final List<GameStep> steps;
  final ValueChanged<int> onSelect;
  final VoidCallback? onClose;

  @override
  State<DeepResultCard> createState() => _DeepResultCardState();
}

class _DeepResultCardState extends State<DeepResultCard> {
  static const _shown = 3;

  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final changes = widget.changes;
    final cancelled = changes.where((c) => c.isErrorCancelled).length;
    final found = changes.where((c) => c.isErrorFound).length;
    // Bittagina ortiqchasi uchun "yana 1 ta" tugmasi kerak emas.
    final visible = _all || changes.length <= _shown + 1
        ? changes
        : changes.take(_shown).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.deepResultTitle,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          changes.isEmpty
                              ? strings.deepResultSame
                              : strings.deepResultSummary(
                                  cancelled: cancelled,
                                  found: found,
                                  changed: changes.length - cancelled - found,
                                ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.onClose case final onClose?)
                    IconButton(
                      tooltip: strings.close,
                      onPressed: onClose,
                      icon: const Icon(Icons.close),
                    ),
                ],
              ),
            ),
            for (final change in visible) _buildChange(strings, change),
            if (visible.length < changes.length)
              TextButton(
                onPressed: () => setState(() => _all = true),
                child: Text(strings.showMore(changes.length - visible.length)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildChange(Strings strings, ReviewChange change) {
    final step = widget.steps[change.ply];
    final regraded = change.before != change.after;
    return InkWell(
      onTap: () => widget.onSelect(change.ply),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            GlyphBadge(change.before),
            if (regraded) ...[
              const Icon(Icons.arrow_right_alt, size: 20),
              GlyphBadge(change.after),
            ],
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: moveLabel(
                        widget.steps[change.ply - 1].position,
                        step.san!,
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    TextSpan(
                      text:
                          ' · ${change.isErrorCancelled
                              ? strings.reviewCancelled
                              : change.isErrorFound
                              ? strings.reviewFound
                              : regraded
                              ? strings.reviewRegraded
                              : strings.reviewNewBest}',
                    ),
                  ],
                ),
              ),
            ),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}
