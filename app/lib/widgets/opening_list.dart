import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// Bir rangdagi debyutlar, ko'p o'ynalgani tepada.
class OpeningList extends StatefulWidget {
  const OpeningList({
    super.key,
    required this.side,
    required this.records,
    required this.onSelect,
  });

  final Side side;
  final List<OpeningRecord> records;
  final ValueChanged<OpeningRecord> onSelect;

  @override
  State<OpeningList> createState() => _OpeningListState();
}

class _OpeningListState extends State<OpeningList> {
  static const _shown = 6;

  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final records = widget.records;
    final visible = _all || records.length <= _shown + 1
        ? records
        : records.take(_shown).toList();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                strings.openingsAs(widget.side),
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 6),
            if (records.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(strings.noGames),
              ),
            for (final record in visible) _buildRow(context, record),
            if (visible.length < records.length)
              TextButton(
                onPressed: () => setState(() => _all = true),
                child: Text(strings.showMore(records.length - visible.length)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, OpeningRecord record) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final details = record.isReliable
        ? strings.openingDetails(record.accuracy, record.firstMistake)
        : strings.littleData;
    return InkWell(
      onTap: () => widget.onSelect(record),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    record.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${record.games.length}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: theme.colorScheme.secondary,
                ),
              ],
            ),
            const SizedBox(height: 6),
            _ResultBar(record),
            const SizedBox(height: 4),
            Text(
              strings.openingResults(
                wins: record.wins,
                draws: record.draws,
                losses: record.losses,
              ),
              style: muted,
            ),
            if (details.isNotEmpty) Text(details, style: muted),
          ],
        ),
      ),
    );
  }
}

/// G'alaba, durang va mag'lubiyat ulushi. Sonlari ostida yozilgan.
class _ResultBar extends StatelessWidget {
  const _ResultBar(this.record);

  final OpeningRecord record;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Row(
          spacing: 2,
          children: [
            for (final (count, color) in [
              (record.wins, colors.primary),
              (record.draws, colors.outline),
              (record.losses, colors.error),
            ])
              if (count > 0)
                Expanded(
                  flex: count,
                  child: Container(height: 8, color: color),
                ),
          ],
        ),
      ),
    );
  }
}
