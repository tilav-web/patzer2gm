import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/widgets/drawing_board.dart';

const _border = 18.0;

void main() {
  var drawn = <Shape>{};

  Future<void> open(
    WidgetTester tester, {
    Side orientation = Side.white,
    String fen = kInitialFEN,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Center(
        child: DrawingBoard(
          orientation: orientation,
          position: fen,
          border: _border,
          builder: (shapes) {
            drawn = shapes;
            return StaticChessboard(
              size: 400,
              orientation: orientation,
              fen: fen,
              shapes: shapes,
              settings: const StaticChessboardSettings(
                border: BoardBorder(color: Colors.black, width: _border),
              ),
            );
          },
        ),
      ),
    ),
  );

  Offset at(WidgetTester tester, String name, [Side side = Side.white]) {
    final grid = tester.getRect(find.byKey(const ValueKey('board-container')));
    final square = Square.fromName(name);
    final cell = grid.width / 8;
    final (x, y) = side == Side.white
        ? (square.file + 0.5, 7.5 - square.rank)
        : (7.5 - square.file, square.rank + 0.5);
    return grid.topLeft + Offset(x * cell, y * cell);
  }

  Future<void> drag(
    WidgetTester tester,
    Offset from,
    Offset to, {
    PointerDeviceKind kind = PointerDeviceKind.mouse,
    int buttons = kSecondaryMouseButton,
  }) async {
    final gesture = await tester.startGesture(
      from,
      kind: kind,
      buttons: buttons,
    );
    await gesture.moveTo(to);
    await gesture.up();
    await tester.pump();
  }

  Future<void> draw(WidgetTester tester, String from, String to) =>
      drag(tester, at(tester, from), at(tester, to));

  Arrow arrow(Color color, Square from, Square to) =>
      Arrow(color: color, orig: from, dest: to);

  testWidgets("o'ng tugma chiziq va doira chizadi", (tester) async {
    await open(tester);
    await draw(tester, 'a1', 'h8');
    await draw(tester, 'h1', 'h1');
    expect(drawn, {
      arrow(drawGreen, Square.a1, Square.h8),
      const Circle(color: drawGreen, orig: Square.h1),
    });
    // Takrorlansa, faqat o'sha shakl o'chadi.
    await draw(tester, 'a1', 'h8');
    expect(drawn, {const Circle(color: drawGreen, orig: Square.h1)});
    // Chap tugma hammasini tozalaydi.
    await drag(
      tester,
      at(tester, 'd4'),
      at(tester, 'd4'),
      buttons: kPrimaryButton,
    );
    expect(drawn, isEmpty);
  });

  testWidgets('tugma bosib turilganda ham chiziq ko\'rinadi', (tester) async {
    await open(tester);
    final gesture = await tester.startGesture(
      at(tester, 'e2'),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await gesture.moveTo(at(tester, 'e4'));
    await tester.pump();
    expect(drawn, {arrow(drawGreen, Square.e2, Square.e4)});
    // Doskadan tashqarida qo'yib yuborilsa, bekor bo'ladi.
    await gesture.moveTo(Offset.zero);
    await gesture.up();
    await tester.pump();
    expect(drawn, isEmpty);
  });

  testWidgets('klavishlar rangni almashtiradi', (tester) async {
    await open(tester);
    for (final (keys, color) in [
      ([LogicalKeyboardKey.shiftLeft], drawRed),
      ([LogicalKeyboardKey.controlLeft], drawRed),
      ([LogicalKeyboardKey.altLeft], drawBlue),
      ([LogicalKeyboardKey.shiftLeft, LogicalKeyboardKey.altLeft], drawYellow),
    ]) {
      await draw(tester, 'g1', 'f3');
      for (final key in keys) {
        await tester.sendKeyDownEvent(key);
      }
      await draw(tester, 'g1', 'f3');
      for (final key in keys) {
        await tester.sendKeyUpEvent(key);
      }
      // Yangi rang eskisining o'rnini oladi.
      expect(drawn, {arrow(color, Square.g1, Square.f3)});
      await drag(
        tester,
        at(tester, 'a1'),
        at(tester, 'a1'),
        buttons: kPrimaryButton,
      );
    }
  });

  testWidgets("holat o'zgarsa tozalanadi, doska aylansa qoladi", (
    tester,
  ) async {
    await open(tester);
    await draw(tester, 'e2', 'e4');
    await open(tester, orientation: Side.black);
    expect(drawn, {arrow(drawGreen, Square.e2, Square.e4)});
    await drag(
      tester,
      at(tester, 'b8', Side.black),
      at(tester, 'c6', Side.black),
    );
    expect(drawn, contains(arrow(drawGreen, Square.b8, Square.c6)));
    await open(tester, fen: '4k3/8/8/8/8/8/8/4K3 w - - 0 1');
    expect(drawn, isEmpty);
  });

  testWidgets('barmoq bilan chizilmaydi', (tester) async {
    await open(tester);
    await drag(
      tester,
      at(tester, 'e2'),
      at(tester, 'e4'),
      kind: PointerDeviceKind.touch,
      buttons: kPrimaryButton,
    );
    expect(drawn, isEmpty);
  });
}
