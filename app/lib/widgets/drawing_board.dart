import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Foydalanuvchi chizadigan ranglar, Lichess'dagidek.
const drawGreen = Color(0xCC15781B);
const drawRed = Color(0xCC882020);
const drawBlue = Color(0xCC003088);
const drawYellow = Color(0xCCE68F00);

/// Sichqonchaning o'ng tugmasi bilan doskaga chiziq va doira chizish.
///
/// Bosib tortilsa chiziq, bir katakda bosilsa doira. Shift yoki Ctrl qizil,
/// Alt ko'k, ikkalasi birga sariq. Xuddi shu shakl qayta chizilsa o'chadi,
/// chap tugma hammasini tozalaydi.
class DrawingBoard extends StatefulWidget {
  const DrawingBoard({
    super.key,
    required this.orientation,
    required this.position,
    required this.builder,
    this.border = 0,
  });

  final Side orientation;

  /// Ko'rsatilayotgan holat. O'zgarsa, chizilganlar tozalanadi.
  final String position;

  /// Doska atrofidagi ramka qalinligi.
  final double border;

  /// Chizilgan shakllar bilan doskani yasaydi.
  final Widget Function(Set<Shape> drawn) builder;

  @override
  State<DrawingBoard> createState() => _DrawingBoardState();
}

class _DrawingBoardState extends State<DrawingBoard> {
  Set<Shape> _drawn = const {};

  /// Hozir chizilayotgan shakl boshlangan katak va uning rangi.
  Square? _from;
  Color _color = drawGreen;

  /// Kursor turgan katak, doskadan tashqarida `null`.
  Square? _to;

  @override
  void didUpdateWidget(DrawingBoard old) {
    super.didUpdateWidget(old);
    if (old.position != widget.position) {
      _drawn = const {};
      _from = null;
    }
  }

  Square? _squareAt(Offset point) {
    final width = (context.findRenderObject()! as RenderBox).size.width;
    final cell = (width - 2 * widget.border) / 8;
    final x = ((point.dx - widget.border) / cell).floor();
    final y = ((point.dy - widget.border) / cell).floor();
    if (x < 0 || x > 7 || y < 0 || y > 7) return null;
    return widget.orientation == Side.white
        ? Square.fromCoords(File(x), Rank(7 - y))
        : Square.fromCoords(File(7 - x), Rank(y));
  }

  static Color _pressedColor() {
    final keys = HardwareKeyboard.instance;
    final red = keys.isShiftPressed || keys.isControlPressed;
    final blue = keys.isAltPressed;
    if (red && blue) return drawYellow;
    if (red) return drawRed;
    return blue ? drawBlue : drawGreen;
  }

  static Shape _shape(Square from, Square to, Color color) => from == to
      ? Circle(color: color, orig: from)
      : Arrow(color: color, orig: from, dest: to);

  void _onDown(PointerDownEvent event) {
    if (event.buttons == kPrimaryButton) {
      if (_drawn.isNotEmpty) setState(() => _drawn = const {});
      return;
    }
    if (event.kind != PointerDeviceKind.mouse ||
        event.buttons != kSecondaryMouseButton) {
      return;
    }
    final square = _squareAt(event.localPosition);
    if (square == null) return;
    setState(() {
      _from = _to = square;
      _color = _pressedColor();
    });
  }

  void _onMove(PointerMoveEvent event) {
    if (_from == null) return;
    final square = _squareAt(event.localPosition);
    if (square != _to) setState(() => _to = square);
  }

  void _onUp(PointerUpEvent event) {
    final from = _from;
    if (from == null) return;
    final to = _squareAt(event.localPosition);
    setState(() {
      _from = null;
      if (to == null) return;
      final shape = _shape(from, to, _color);
      // Boshqa rangda qayta chizilsa, eskisining o'rnini oladi.
      _drawn = {
        for (final old in _drawn)
          if (!_samePlace(old, shape)) old,
        if (!_drawn.contains(shape)) shape,
      };
    });
  }

  static bool _samePlace(Shape a, Shape b) => switch ((a, b)) {
    (Circle a, Circle b) => a.orig == b.orig,
    (Arrow a, Arrow b) => a.orig == b.orig && a.dest == b.dest,
    _ => false,
  };

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _onDown,
    onPointerMove: _onMove,
    onPointerUp: _onUp,
    onPointerCancel: (_) {
      if (_from != null) setState(() => _from = null);
    },
    child: widget.builder({
      ..._drawn,
      if ((_from, _to) case (final from?, final to?)) _shape(from, to, _color),
    }),
  );
}
