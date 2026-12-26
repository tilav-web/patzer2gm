import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// Foydalanuvchi va raqib ranglari: xaritada ham, ko'rsatkichlarda ham.
const yourColor = Color(0xFF1E88E5);
const theirColor = Color(0xFFE53935);

/// Doska foni ustiga, donalar ostiga hududlarni bo'yaydi.
ChessboardColorScheme territoryColors(
  ChessboardColorScheme colors, {
  required Side side,
  required BoardControl control,
  required bool showsMap,
  required SquareSet lost,
}) {
  if (!showsMap && lost.isEmpty) return colors;
  ChessboardBackground paint(ChessboardBackground base) => _Territory(
    base: base,
    side: side,
    yours: showsMap ? control[side] : SquareSet.empty,
    theirs: showsMap ? control[side.opposite] : SquareSet.empty,
    lost: lost,
  );
  return colors.copyWith(
    background: paint(colors.background),
    whiteCoordBackground: paint(colors.whiteCoordBackground),
    blackCoordBackground: paint(colors.blackCoordBackground),
  );
}

class _Territory extends ChessboardBackground {
  _Territory({
    required this.base,
    required this.side,
    required this.yours,
    required this.theirs,
    required this.lost,
  }) : super(
         coordinates: base.coordinates,
         orientation: base.orientation,
         lightSquare: base.lightSquare,
         darkSquare: base.darkSquare,
       );

  final ChessboardBackground base;

  /// Doska shu tomondan ko'rinadi.
  final Side side;
  final SquareSet yours;
  final SquareSet theirs;
  final SquareSet lost;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _TerritoryPainter(side, yours, theirs, lost),
    child: base,
  );
}

class _TerritoryPainter extends CustomPainter {
  const _TerritoryPainter(this.side, this.yours, this.theirs, this.lost);

  final Side side;
  final SquareSet yours;
  final SquareSet theirs;
  final SquareSet lost;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 8;
    Rect at(Square square) {
      final (x, y) = side == Side.white
          ? (square.file, 7 - square.rank)
          : (7 - square.file, square.rank as int);
      return Rect.fromLTWH(x * cell, y * cell, cell, cell);
    }

    void fill(SquareSet squares, Color color, double alpha) {
      final paint = Paint()..color = color.withValues(alpha: alpha);
      for (final square in squares.squares) {
        canvas.drawRect(at(square), paint);
      }
    }

    // Jigarrang doskada ko'k tez so'nadi, shuning uchun u quyuqroq.
    fill(yours, yourColor, 0.52);
    fill(theirs.diff(lost), theirColor, 0.4);
    for (final square in lost.squares) {
      _paintLost(canvas, at(square));
    }
  }

  @override
  bool shouldRepaint(_TerritoryPainter old) =>
      old.side != side ||
      old.yours != yours ||
      old.theirs != theirs ||
      old.lost != lost;
}

/// Rang ajratmaydiganlarga ham ko'rinsin: chiziqli va hoshiyali.
void _paintLost(Canvas canvas, Rect rect) {
  final cell = rect.width;
  final line = Paint()
    ..color = theirColor.withValues(alpha: 0.75)
    ..style = PaintingStyle.stroke
    ..strokeWidth = cell * 0.05;
  canvas
    ..save()
    ..clipRect(rect)
    ..drawRect(rect, Paint()..color = theirColor.withValues(alpha: 0.4));
  for (var x = -cell; x < cell; x += cell / 3.5) {
    canvas.drawLine(
      rect.bottomLeft + Offset(x, 0),
      rect.topLeft + Offset(x + cell, 0),
      line,
    );
  }
  canvas
    ..drawRect(rect.deflate(line.strokeWidth / 2), line)
    ..restore();
}

class _LostSwatch extends CustomPainter {
  const _LostSwatch();

  @override
  void paint(Canvas canvas, Size size) =>
      _paintLost(canvas, Offset.zero & size);

  @override
  bool shouldRepaint(_LostSwatch old) => false;
}

/// Xaritadagi ranglar nimani bildirishi.
class TerritoryLegend extends StatelessWidget {
  const TerritoryLegend({
    super.key,
    required this.showsMap,
    required this.showsLost,
    this.isMine = true,
  });

  final bool showsMap;
  final bool showsLost;

  /// Raqib ustozning o'zimi. Aks holda "men" deb yozilmaydi.
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    Widget item(Widget swatch, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(dimension: 16, child: swatch),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        if (showsMap) ...[
          item(const ColoredBox(color: yourColor), strings.yourSquares),
          item(
            const ColoredBox(color: theirColor),
            isMine ? strings.mySquares : strings.opponentTitle,
          ),
        ],
        if (showsLost)
          item(const CustomPaint(painter: _LostSwatch()), strings.lostSquares),
      ],
    );
  }
}
