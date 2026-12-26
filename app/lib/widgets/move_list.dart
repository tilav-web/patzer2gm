import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import 'glyph_badge.dart';

/// Yurishlar jadvali, keng ekran uchun.
class MoveTable extends StatefulWidget {
  const MoveTable({
    super.key,
    required this.steps,
    required this.ply,
    required this.reviews,
    required this.onSelect,
  });

  final List<GameStep> steps;
  final int ply;
  final List<MoveReview?>? reviews;
  final ValueChanged<int> onSelect;

  @override
  State<MoveTable> createState() => _MoveTableState();
}

class _MoveTableState extends State<MoveTable> {
  static const _rowHeight = 32.0;
  final _scroll = ScrollController();

  /// Qora boshlagan o'yinda birinchi qatorning oq katagi bo'sh qoladi.
  int get _offset => widget.steps.first.position.turn == Side.black ? 1 : 0;

  @override
  void didUpdateWidget(MoveTable old) {
    super.didUpdateWidget(old);
    if (old.ply != widget.ply) {
      // Izoh balandligi o'zgarib, ro'yxat qayta joylashgandan keyin.
      WidgetsBinding.instance.addPostFrameCallback((_) => _showCurrent());
    }
  }

  void _showCurrent() {
    if (mounted && _scroll.hasClients) {
      final position = _scroll.position;
      final row = math.max(0, widget.ply - 1 + _offset) ~/ 2;
      final target = row * _rowHeight - position.viewportDimension / 2;
      _scroll.jumpTo(target.clamp(0, position.maxScrollExtent).toDouble());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cells = widget.steps.length - 1 + _offset;
    final firstNumber = widget.steps.first.position.fullmoves;
    return ListView.builder(
      controller: _scroll,
      itemExtent: _rowHeight,
      itemCount: (cells + 1) ~/ 2,
      itemBuilder: (context, row) => Row(
        children: [
          SizedBox(width: 40, child: Text('${firstNumber + row}.')),
          Expanded(child: _buildMove(row * 2 + 1 - _offset)),
          Expanded(child: _buildMove(row * 2 + 2 - _offset)),
        ],
      ),
    );
  }

  Widget _buildMove(int ply) {
    if (ply < 1 || ply >= widget.steps.length) return const SizedBox.shrink();
    final selected = ply == widget.ply;
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: selected ? colors.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        canRequestFocus: false,
        onTap: () => widget.onSelect(ply),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              Text(
                widget.steps[ply].san!,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.bold : null,
                  color: selected ? colors.onPrimaryContainer : null,
                ),
              ),
              if (widget.reviews?[ply]?.glyph case final glyph?) ...[
                const SizedBox(width: 6),
                GlyphBadge(glyph, size: 20),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Yurishlar tasmasi, telefon uchun: yonga suriladi.
class MoveStrip extends StatefulWidget {
  const MoveStrip({
    super.key,
    required this.steps,
    required this.ply,
    required this.reviews,
    required this.onSelect,
  });

  final List<GameStep> steps;
  final int ply;
  final List<MoveReview?>? reviews;
  final ValueChanged<int> onSelect;

  @override
  State<MoveStrip> createState() => _MoveStripState();
}

class _MoveStripState extends State<MoveStrip> {
  static const _height = 44.0;
  final _scroll = ScrollController();

  double _itemWidth(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(112);

  @override
  void didUpdateWidget(MoveStrip old) {
    super.didUpdateWidget(old);
    if (old.ply == widget.ply || !_scroll.hasClients) return;
    final position = _scroll.position;
    final width = _itemWidth(context);
    final target = (widget.ply - 0.5) * width - position.viewportDimension / 2;
    _scroll.animateTo(
      target.clamp(0, position.maxScrollExtent).toDouble(),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: _height,
      child: ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        itemExtent: _itemWidth(context),
        itemCount: widget.steps.length - 1,
        itemBuilder: (context, i) {
          final ply = i + 1;
          final step = widget.steps[ply];
          final selected = ply == widget.ply;
          final number = widget.steps[i].position.fullmoves;
          return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => widget.onSelect(ply),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? colors.primaryContainer : null,
                borderRadius: BorderRadius.circular(12),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    if (step.mover == Side.white || i == 0)
                      Text(
                        '$number${step.mover == Side.white ? '.' : '...'} ',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    Text(
                      step.san!,
                      style: TextStyle(
                        fontWeight: selected ? FontWeight.bold : null,
                        color: selected ? colors.onPrimaryContainer : null,
                      ),
                    ),
                    if (widget.reviews?[ply]?.glyph case final glyph?) ...[
                      const SizedBox(width: 4),
                      GlyphBadge(glyph, size: 18),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
