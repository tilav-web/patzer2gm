import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// Qidiruv maydoni, filtr tugmasi va tanlangan shartlar.
class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.controller,
    required this.filter,
    required this.found,
    required this.total,
    required this.onQuery,
    required this.onChanged,
    required this.onOptions,
  });

  final TextEditingController controller;
  final GameFilter filter;

  /// [total] ta yuklangan o'yindan nechtasi mos.
  final int found;
  final int total;
  final ValueChanged<String> onQuery;
  final ValueChanged<GameFilter> onChanged;
  final VoidCallback onOptions;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onQuery,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                decoration: InputDecoration(
                  hintText: strings.searchHint,
                  prefixIcon: const Icon(Icons.search),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  suffixIcon: ValueListenableBuilder(
                    valueListenable: controller,
                    builder: (_, value, _) => value.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            tooltip: strings.clearSearch,
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              controller.clear();
                              onQuery('');
                            },
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            IconButton.outlined(
              tooltip: strings.filterTooltip,
              isSelected: filter.hasOptions,
              onPressed: onOptions,
              style: IconButton.styleFrom(
                fixedSize: const Size(50, 50),
                backgroundColor: filter.hasOptions
                    ? colors.primaryContainer
                    : colors.surfaceContainer,
                foregroundColor: filter.hasOptions
                    ? colors.onPrimaryContainer
                    : colors.onSurface,
                side: BorderSide(color: colors.outline),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.tune),
            ),
          ],
        ),
        if (filter.hasOptions) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (filter.sort != GameSort.newest)
                _chip(
                  context,
                  strings.gameSort(filter.sort),
                  filter.copyWith(sort: GameSort.newest),
                ),
              if (filter.result case final result?)
                _chip(
                  context,
                  strings.gameResult(result),
                  filter.copyWith(result: () => null),
                ),
              if (filter.side case final side?)
                _chip(
                  context,
                  strings.playedSide(side),
                  filter.copyWith(side: () => null),
                ),
              if (filter.speed case final speed?)
                _chip(
                  context,
                  strings.speed(speed),
                  filter.copyWith(speed: () => null),
                ),
              if (filter.analysed case final analysed?)
                _chip(
                  context,
                  strings.analysedState(analysed),
                  filter.copyWith(analysed: () => null),
                ),
            ],
          ),
        ],
        if (filter.isActive) ...[
          const SizedBox(height: 10),
          Text(
            strings.foundGames(found, total),
            style: TextStyle(color: colors.onSurfaceVariant),
          ),
        ],
      ],
    );
  }

  Widget _chip(BuildContext context, String label, GameFilter without) =>
      InputChip(
        label: Text(label),
        deleteButtonTooltipMessage: context.strings.removeFilter,
        onDeleted: () => onChanged(without),
        onPressed: () => onChanged(without),
      );
}

/// Shartlar va tartibni tanlash. Bekor qilinsa `null`.
Future<GameFilter?> showFilterSheet(
  BuildContext context, {
  required GameFilter filter,
  required ChessSite site,
}) => showModalBottomSheet<GameFilter>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (_) => _FilterSheet(filter: filter, site: site),
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.filter, required this.site});

  final GameFilter filter;
  final ChessSite site;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late GameFilter _filter = widget.filter;

  /// Saytda bor vaqt turlari.
  List<String> get _speeds => switch (widget.site) {
    ChessSite.lichess => const [
      'ultraBullet', 'bullet', 'blitz', 'rapid', 'classical', //
      'correspondence',
    ],
    ChessSite.chessCom => const ['bullet', 'blitz', 'rapid', 'correspondence'],
  };

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _group(
                    strings.sortTitle,
                    GameSort.values,
                    _filter.sort,
                    strings.gameSort,
                    (sort) => _filter.copyWith(sort: sort ?? GameSort.newest),
                  ),
                  _group(
                    strings.resultTitle,
                    GameResult.values,
                    _filter.result,
                    strings.gameResult,
                    (result) => _filter.copyWith(result: () => result),
                  ),
                  _group(
                    strings.sideTitle,
                    Side.values,
                    _filter.side,
                    strings.playedSide,
                    (side) => _filter.copyWith(side: () => side),
                  ),
                  _group(
                    strings.speedTitle,
                    _speeds,
                    _filter.speed,
                    strings.speed,
                    (speed) => _filter.copyWith(speed: () => speed),
                  ),
                  _group(
                    strings.analysisTitle,
                    const [true, false],
                    _filter.analysed,
                    strings.analysedState,
                    (analysed) => _filter.copyWith(analysed: () => analysed),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _filter.hasOptions
                        ? () => setState(
                            () => _filter = GameFilter(query: _filter.query),
                          )
                        : null,
                    child: Text(strings.clearFilter),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_filter),
                    child: Text(strings.applyFilter),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Tanlangani qayta bosilsa, shart olib tashlanadi.
  Widget _group<T extends Object>(
    String title,
    List<T> values,
    T? selected,
    String Function(T) label,
    GameFilter Function(T?) change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final value in values)
              ChoiceChip(
                label: Text(label(value)),
                selected: value == selected,
                onSelected: (on) =>
                    setState(() => _filter = change(on ? value : null)),
              ),
          ],
        ),
      ],
    ),
  );
}
