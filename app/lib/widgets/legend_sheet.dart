import 'package:analysis_core/analysis_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import 'glyph_badge.dart';

/// Belgilar va chiziqlar nimani bildirishini tushuntiradi.
Future<void> showLegend(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (context) => const _Legend(),
);

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final strings = context.strings;
    Widget row(Widget leading, String title, String meaning) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 40, child: Center(child: leading)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall),
                Text(meaning, style: text.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.legendTitle, style: text.titleLarge),
            const SizedBox(height: 8),
            row(
              const Icon(Icons.arrow_forward, color: ideaColor, size: 30),
              strings.goldLine,
              strings.goldLineText,
            ),
            row(
              const Icon(Icons.arrow_forward, color: betterMoveColor, size: 30),
              strings.greenLine,
              strings.greenLineText,
            ),
            row(
              const Icon(Icons.arrow_forward, color: replyMoveColor, size: 30),
              strings.blueLine,
              strings.blueLineText,
            ),
            row(
              const Icon(Icons.arrow_forward, color: playedMoveColor, size: 30),
              strings.orangeLine,
              strings.orangeLineText,
            ),
            // Telefonda sichqoncha yo'q.
            if (defaultTargetPlatform == TargetPlatform.windows)
              row(
                const Icon(Icons.mouse_outlined, size: 28),
                strings.drawingTitle,
                strings.drawingText,
              ),
            const Divider(),
            for (final glyph in MoveGlyph.values)
              row(
                GlyphBadge(glyph, size: 28),
                strings.coach.glyphTitle(glyph),
                strings.coach.glyphMeaning(glyph),
              ),
          ],
        ),
      ),
    );
  }
}
