import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../openings/opening_lessons.dart';
import '../theme.dart';
import '../widgets/board_layout.dart';
import '../widgets/glyph_badge.dart';

/// Har qanday debyutga tegishli qoidalar, bittalab.
class OpeningRulesScreen extends StatefulWidget {
  const OpeningRulesScreen({super.key, this.start = OpeningRule.centre});

  final OpeningRule start;

  @override
  State<OpeningRulesScreen> createState() => _OpeningRulesScreenState();
}

class _OpeningRulesScreenState extends State<OpeningRulesScreen> {
  static const _rules = OpeningRule.values;
  late var _index = widget.start.index;

  void _go(int step) {
    final index = _index + step;
    if (index >= 0 && index < _rules.length) setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context).textTheme;
    final rule = _rules[_index];
    final text = strings.openingRules[rule]!;
    final isLast = _index == _rules.length - 1;
    return Scaffold(
      appBar: AppBar(title: Text(strings.openingRulesTitle)),
      body: SafeArea(
        child: BoardLayout(
          top: Row(
            children: [
              Expanded(
                child: LinearProgressIndicator(
                  value: (_index + 1) / _rules.length,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${_index + 1}/${_rules.length}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          board: (size) => GestureDetector(
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity != 0) _go(velocity < 0 ? 1 : -1);
            },
            child: StaticChessboard(
              size: size,
              orientation: Side.white,
              fen: rule.fen,
              shapes: {
                for (final (from, to) in rule.arrows)
                  Arrow(
                    color: ideaColor.withValues(alpha: 0.85),
                    orig: from,
                    dest: to,
                  ),
              },
              settings: StaticChessboardSettings(
                colorScheme: context.boardTheme.colors,
                enableCoordinates: true,
                borderRadius: const BorderRadius.all(Radius.circular(8)),
              ),
            ),
          ),
          info: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Text(text.title, style: theme.titleLarge),
                  Text(text.text, style: theme.bodyLarge),
                ],
              ),
            ),
          ),
          actions: Row(
            spacing: 10,
            children: [
              if (_index > 0)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _go(-1),
                    child: Text(strings.previous),
                  ),
                ),
              Expanded(
                child: FilledButton(
                  onPressed: isLast
                      ? () => Navigator.of(context).pop()
                      : () => _go(1),
                  child: Text(isLast ? strings.finish : strings.next),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
