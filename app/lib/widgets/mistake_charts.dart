import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// Nomi, qiymati va ustunchasi. Eng kattasi to'liq kenglikda.
class BarRow extends StatelessWidget {
  const BarRow({
    super.key,
    required this.label,
    required this.value,
    required this.fraction,
    this.onTap,
  });

  final String label;
  final String value;
  final double fraction;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label)),
                const SizedBox(width: 12),
                Text(
                  value,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (onTap != null)
                  Icon(Icons.chevron_right, size: 20, color: colors.secondary),
              ],
            ),
            const SizedBox(height: 6),
            Container(
              height: 8,
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(4),
              ),
              child: FractionallySizedBox(
                widthFactor: fraction,
                child: Container(
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Oxirgi o'yinlardagi xatolar soni. Ustun bosilsa, tafsiloti chiqadi.
class GameMistakesChart extends StatefulWidget {
  const GameMistakesChart({super.key, required this.stats});

  final MistakeStats stats;

  @override
  State<GameMistakesChart> createState() => _GameMistakesChartState();
}

class _GameMistakesChartState extends State<GameMistakesChart> {
  static const _shown = 20;
  static const _height = 96.0;

  /// Xatosiz o'yin ham ko'rinib turadi.
  static const _emptyHeight = 3.0;
  static const _maxBarWidth = 24.0;

  String? _selected;

  @override
  Widget build(BuildContext context) {
    final stats = widget.stats;
    final strings = context.strings;
    final colors = Theme.of(context).colorScheme;
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: colors.onSurfaceVariant);
    final games = stats.games.sublist(math.max(0, stats.games.length - _shown));
    final max = games.map(stats.mistakesIn).fold(1, math.max);
    final selected = games.firstWhere(
      (g) => g.id == _selected,
      orElse: () => games.last,
    );
    String describe(PlayedGame game) =>
        strings.gameStats(game.playedAt, stats.mistakesIn(game), game.accuracy);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(describe(selected)),
          const SizedBox(height: 12),
          SizedBox(
            height: _height,
            child: Row(
              children: [
                for (final game in games)
                  Expanded(
                    child: Semantics(
                      button: true,
                      label: describe(game),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        onEnter: (_) => setState(() => _selected = game.id),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _selected = game.id),
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: _maxBarWidth,
                              height: math.max(
                                _emptyHeight,
                                _height * stats.mistakesIn(game) / max,
                              ),
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              decoration: BoxDecoration(
                                color: game == selected
                                    ? colors.primary
                                    : colors.primary.withValues(alpha: 0.45),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.outlineVariant),
          const SizedBox(height: 4),
          if (games.length > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(strings.older, style: muted),
                Text(strings.newer, style: muted),
              ],
            ),
        ],
      ),
    );
  }
}
