import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import 'glyph_badge.dart';

/// Ikkala tomonning aniqligi va xatolari soni.
class AnalysisSummary extends StatelessWidget {
  const AnalysisSummary(this.summary, {super.key});

  final GameSummary summary;

  static const _shown = [
    MoveGlyph.brilliant,
    MoveGlyph.great,
    MoveGlyph.best,
    MoveGlyph.excellent,
    MoveGlyph.inaccuracy,
    MoveGlyph.miss,
    MoveGlyph.mistake,
    MoveGlyph.blunder,
  ];

  @override
  Widget build(BuildContext context) {
    final header = Theme.of(context).textTheme.labelSmall;
    TableRow row(String name, SideSummary side) => TableRow(
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(name),
        ),
        Text(
          side.accuracy == null ? '–' : '${side.accuracy!.round()}%',
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        for (final glyph in _shown)
          Text('${side.count(glyph)}', textAlign: TextAlign.center),
      ],
    );
    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {0: FlexColumnWidth(1.6), 1: FlexColumnWidth(1.6)},
      children: [
        TableRow(
          children: [
            const SizedBox.shrink(),
            // Kichik telefonda uzun so'z kesilmasin.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(context.strings.accuracy, style: header),
            ),
            for (final glyph in _shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Center(child: GlyphBadge(glyph, size: 20)),
              ),
          ],
        ),
        row(context.strings.white, summary.white),
        row(context.strings.black, summary.black),
      ],
    );
  }
}
