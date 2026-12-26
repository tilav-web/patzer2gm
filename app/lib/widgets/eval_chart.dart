import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import 'glyph_badge.dart';

import '../l10n/coach_strings.dart';
import '../l10n/strings.dart';

/// Foydalanuvchining yutish ehtimoli yurishlar bo'yicha. Bosilsa, shu yurishga o'tadi.
class EvalChart extends StatefulWidget {
  const EvalChart({
    super.key,
    required this.analysis,
    required this.steps,
    required this.ply,
    required this.onSelect,
    required this.userSide,
    required this.detailed,
  });

  final GameAnalysis analysis;
  final List<GameStep> steps;
  final int ply;
  final ValueChanged<int> onSelect;

  /// Pastki qism shu tomonning yutqazishini bildiradi.
  final Side userSide;
  final bool detailed;

  @override
  State<EvalChart> createState() => _EvalChartState();
}

class _EvalChartState extends State<EvalChart> {
  int? _hovered;

  int get _last => widget.steps.length - 1;

  int _plyAt(double x, double width) =>
      (x / width * _last).round().clamp(0, _last);

  String _label(int ply) {
    final step = widget.steps[ply];
    final value = widget.analysis.scoreAt(ply);
    if (!widget.detailed) {
      return value == null
          ? '...'
          : context.strings.coach.advantage(
              Advantage.of(value, widget.userSide),
            );
    }
    final score = value?.text ?? '...';
    if (step.san == null) return '${context.strings.gameStart}  $score';
    final number = widget.steps[ply - 1].position.fullmoves;
    final dots = step.mover == Side.white ? '.' : '...';
    final glyph = widget.analysis.reviews[ply]?.glyph.symbol ?? '';
    return '$number$dots ${step.san}$glyph  $score';
  }

  /// Foydalanuvchining maqtovga yoki e'tiborga loyiq yurishlari.
  Map<int, Color> _moments() => {
    for (final (i, review) in widget.analysis.reviews.indexed)
      if (review != null && widget.steps[i].mover == widget.userSide)
        if (review.glyph
            case MoveGlyph.brilliant ||
                MoveGlyph.great ||
                MoveGlyph.miss ||
                MoveGlyph.mistake ||
                MoveGlyph.blunder)
          i: glyphColor(review.glyph),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.strings.chartTitle,
                style: theme.textTheme.labelSmall,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              _label(_hovered ?? widget.ply),
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 64,
          child: LayoutBuilder(
            builder: (context, box) => MouseRegion(
              cursor: SystemMouseCursors.click,
              onHover: (e) => setState(
                () => _hovered = _plyAt(e.localPosition.dx, box.maxWidth),
              ),
              onExit: (_) => setState(() => _hovered = null),
              child: GestureDetector(
                onTapDown: (e) =>
                    widget.onSelect(_plyAt(e.localPosition.dx, box.maxWidth)),
                onHorizontalDragUpdate: (e) =>
                    widget.onSelect(_plyAt(e.localPosition.dx, box.maxWidth)),
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _EvalPainter(
                    analysis: widget.analysis,
                    userSide: widget.userSide,
                    ply: widget.ply,
                    hovered: _hovered,
                    moments: _moments(),
                    line: colors.primary,
                    fill: colors.primary.withValues(alpha: 0.12),
                    grid: colors.outlineVariant,
                    surface: colors.surface,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EvalPainter extends CustomPainter {
  _EvalPainter({
    required this.analysis,
    required this.userSide,
    required this.ply,
    required this.hovered,
    required this.moments,
    required this.line,
    required this.fill,
    required this.grid,
    required this.surface,
  });

  final GameAnalysis analysis;
  final Side userSide;
  final int ply;
  final int? hovered;

  /// Muhim yurishlar va ularning belgisi rangi.
  final Map<int, Color> moments;
  final Color line;
  final Color fill;
  final Color grid;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final last = analysis.lines.length - 1;
    double x(int i) => last == 0 ? 0 : i / last * size.width;
    double? y(int i) {
      final score = analysis.scoreAt(i);
      if (score == null) return null;
      return size.height * (1 - winPercent(score, userSide) / 100);
    }

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final level in [0.0, 0.5, 1.0]) {
      final dy = size.height * level;
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), gridPaint);
    }

    // Birinchi bosqichda faqat hisoblangan qismi chiziladi.
    final points = <Offset>[];
    for (var i = 0; i <= last; i++) {
      final dy = y(i);
      if (dy == null) break;
      points.add(Offset(x(i), dy));
    }
    if (points.length > 1) {
      final path = Path()..addPolygon(points, false);
      final area = Path.from(path)
        ..lineTo(points.last.dx, size.height / 2)
        ..lineTo(points.first.dx, size.height / 2)
        ..close();
      canvas
        ..drawPath(area, Paint()..color = fill)
        ..drawPath(
          path,
          Paint()
            ..color = line
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round,
        );
    }

    for (final MapEntry(key: i, value: color) in moments.entries) {
      if (y(i) case final dy?) {
        final center = Offset(x(i), dy.clamp(4, size.height - 4));
        canvas
          ..drawCircle(center, 5, Paint()..color = surface)
          ..drawCircle(center, 3.5, Paint()..color = color);
      }
    }
    if (hovered case final i?) {
      canvas.drawLine(Offset(x(i), 0), Offset(x(i), size.height), gridPaint);
    }
    final dy = y(ply);
    if (dy != null) {
      canvas
        ..drawCircle(Offset(x(ply), dy), 7, Paint()..color = surface)
        ..drawCircle(Offset(x(ply), dy), 5, Paint()..color = line);
    }
  }

  @override
  bool shouldRepaint(_EvalPainter old) =>
      old.analysis != analysis ||
      old.ply != ply ||
      old.hovered != hovered ||
      old.line != line;
}
