import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import 'territory.dart';

IconData _icon(Factor factor) => switch (factor) {
  Factor.material => Icons.balance,
  Factor.territory => Icons.grid_on,
  Factor.center => Icons.center_focus_strong,
  Factor.activity => Icons.open_with,
  Factor.kingDanger => Icons.shield_outlined,
};

/// Ustunlik nimalardan yig'ilgani: har ko'rsatkich qaysi tomonga og'gani va
/// qancha o'zgargani. Ko'k foydalanuvchi, qizil raqib.
class FactorPanel extends StatelessWidget {
  const FactorPanel({
    super.key,
    required this.now,
    required this.before,
    required this.side,
    required this.note,
    this.isMine = true,
  });

  final PositionFactors now;

  /// O'zgarish shunga nisbatan. Bo'lmasa, o'zgarish ko'rsatilmaydi.
  final PositionFactors? before;
  final Side side;

  /// O'zgarish nimaga nisbatan ekani.
  final String note;

  /// Raqib ustozning o'zimi. Aks holda "men" deb yozilmaydi.
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.strings.youTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: _readable(yourColor, theme),
                    ),
                  ),
                ),
                Text(
                  isMine
                      ? context.strings.meTitle
                      : context.strings.opponentTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: _readable(theirColor, theme),
                  ),
                ),
                const SizedBox(width: _changeWidth),
              ],
            ),
            for (final factor in now.factors) _row(context, factor),
            if (before != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  note,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static const _changeWidth = 46.0;

  static Color _readable(Color color, ThemeData theme) => Color.lerp(
    color,
    theme.colorScheme.onSurface,
    theme.brightness == Brightness.light ? 0.25 : 0.35,
  )!;

  Widget _row(BuildContext context, Factor factor) {
    final theme = Theme.of(context);
    final strings = context.strings;
    final change = switch (before?.margin(factor, side)) {
      final was? => now.margin(factor, side)! - was,
      null => 0,
    };
    final number = theme.textTheme.titleSmall;
    return Tooltip(
      message: strings.factorMeaning(factor),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _icon(factor),
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(strings.factor(factor), style: theme.textTheme.bodyMedium),
              ],
            ),
            Row(
              children: [
                SizedBox(
                  width: 28,
                  child: Text('${now.value(factor, side)}', style: number),
                ),
                Expanded(child: _Balance(now.lead(factor, side)!)),
                SizedBox(
                  width: 28,
                  child: Text(
                    '${now.value(factor, side.opposite)}',
                    textAlign: TextAlign.end,
                    style: number,
                  ),
                ),
                SizedBox(
                  width: _changeWidth,
                  child: change == 0
                      ? null
                      : _Change(
                          change,
                          _readable(change > 0 ? yourColor : theirColor, theme),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Change extends StatelessWidget {
  const _Change(this.change, this.color);

  final int change;
  final Color color;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerRight,
    child: Row(
      children: [
        Icon(
          change > 0 ? Icons.arrow_drop_up : Icons.arrow_drop_down,
          size: 22,
          color: color,
        ),
        Text(
          '${change.abs()}',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
        ),
      ],
    ),
  );
}

/// O'rtadan ustun tomonga qarab to'ladigan chiziq.
class _Balance extends StatelessWidget {
  const _Balance(this.lead);

  final double lead;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    Widget half({required bool yours}) => Expanded(
      child: Align(
        alignment: yours ? Alignment.centerRight : Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 250),
          widthFactor: (yours ? lead : -lead).clamp(0.0, 1.0),
          heightFactor: 1,
          child: ColoredBox(color: yours ? yourColor : theirColor),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Container(
        height: 10,
        color: colors.surfaceContainerHighest,
        child: Row(
          children: [
            half(yours: true),
            Container(width: 2, color: colors.outline),
            half(yours: false),
          ],
        ),
      ),
    );
  }
}

/// Shaxmatda ustunlik nimadan iborat ekanini tushuntiradi.
Future<void> showAboutAdvantage(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (context) => const _About(),
    );

class _About extends StatelessWidget {
  const _About();

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    Widget row(IconData icon, String title, String meaning) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 26, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall),
                Text(meaning, style: text.bodyMedium),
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
            Text(strings.aboutAdvantage, style: text.titleLarge),
            const SizedBox(height: 8),
            Text(strings.advantageIntro, style: text.bodyLarge),
            const SizedBox(height: 8),
            row(Icons.align_vertical_bottom, strings.barTitle, strings.barText),
            const Divider(),
            for (final factor in Factor.values)
              row(
                _icon(factor),
                strings.factor(factor),
                strings.factorMeaning(factor),
              ),
            const Divider(),
            row(
              Icons.map_outlined,
              strings.territoryMap,
              strings.territoryMapText,
            ),
          ],
        ),
      ),
    );
  }
}
