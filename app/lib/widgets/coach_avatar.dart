import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// Ustozning kayfiyati. Doim foydalanuvchi tomonida: raqib adashsa xursand.
enum CoachMood {
  /// Ajoyib yurish yoki raqibning qo'pol xatosi.
  proud,
  happy,
  calm,
  worried,
  shocked,
  thinking;

  factory CoachMood.of(MoveGlyph glyph, {required bool mine}) =>
      switch (glyph) {
        MoveGlyph.brilliant || MoveGlyph.great => mine ? proud : calm,
        MoveGlyph.best || MoveGlyph.excellent => mine ? happy : calm,
        MoveGlyph.good ||
        MoveGlyph.book ||
        MoveGlyph.interesting => mine ? happy : calm,
        MoveGlyph.inaccuracy => mine ? worried : calm,
        MoveGlyph.miss || MoveGlyph.mistake => mine ? worried : happy,
        MoveGlyph.blunder => mine ? shocked : proud,
      };
}

/// Ustoz: logodagi piyoda, faqat yuzi va ustoz qalpog'i bor. Jiddiy
/// daqiqalarda yonida logodagi undov chiqadi.
///
/// Bezak: ma'no yonidagi matnda, shuning uchun ekran o'quvchiga aytilmaydi.
class CoachAvatar extends StatelessWidget {
  const CoachAvatar(
    this.mood, {
    super.key,
    required this.side,
    this.size = 56,
    this.moment,
  });

  final CoachMood mood;

  /// Foydalanuvchi o'ynagan rang: ustoz ham shu rangdagi piyoda.
  final Side side;
  final double size;

  /// O'zgarganda (masalan, boshqa yurishga o'tilganda) harakat qaytariladi.
  final Object? moment;

  @override
  Widget build(BuildContext context) {
    final look = side == Side.black
        ? _Look.black
        : Theme.of(context).brightness == Brightness.dark
        ? _Look.whiteOnDark
        : _Look.white;
    Widget figure(double t) => ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _CoachPainter(mood, look, t)),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return figure(1);
    // Harakat tugaydi: cheksiz animatsiya chalg'itadi va batareyani yeydi.
    return TweenAnimationBuilder<double>(
      key: ValueKey((moment, mood)),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1600),
      builder: (context, t, _) => figure(t),
    );
  }
}

/// Piyoda va fon ranglari.
class _Look {
  const _Look({
    required this.background,
    required this.body,
    required this.collar,
    required this.ink,
    required this.mark,
  });

  static const white = _Look(
    background: pine,
    body: cream,
    collar: Color(0xFFE3D8BC),
    ink: pine,
    mark: gold,
  );

  /// Qorong'i kartada logo foni ko'rinmay qoladi.
  static const whiteOnDark = _Look(
    background: Color(0xFF28604A),
    body: cream,
    collar: Color(0xFFE3D8BC),
    ink: pine,
    mark: gold,
  );
  static const black = _Look(
    background: creamMuted,
    body: Color(0xFF1C2622),
    collar: Color(0xFF3C4A43),
    ink: cream,
    mark: Color(0xFF9A5B00),
  );

  final Color background;
  final Color body;
  final Color collar;

  /// Ko'z va og'iz.
  final Color ink;

  /// Undov belgisi.
  final Color mark;
}

class _CoachPainter extends CustomPainter {
  const _CoachPainter(this.mood, this.look, this.t);

  final CoachMood mood;
  final _Look look;

  /// Harakat vaqti, 0..1. Oxirida ustoz tinch turadi.
  final double t;

  /// So'nib boradigan tebranish.
  double _swing(double times) => math.sin(t * math.pi * 2 * times) * (1 - t);

  /// Bosh va qalpoqning siljishi: har kayfiyat o'zicha harakatlanadi.
  Offset get _move => switch (mood) {
    CoachMood.proud => Offset(0, -7 * _swing(1.5).abs()),
    CoachMood.happy => Offset(0, -4 * _swing(1).abs()),
    CoachMood.calm => Offset(0, 1.5 * _swing(1)),
    CoachMood.worried => Offset(4 * _swing(2), 0),
    CoachMood.shocked => Offset(5 * _swing(4), 0),
    CoachMood.thinking => Offset(2 * _swing(1), 0),
  };

  double get _tilt => switch (mood) {
    CoachMood.proud => 0.14 * _swing(1.5),
    CoachMood.happy => 0.1 * _swing(1),
    CoachMood.thinking => 0.12 * _swing(0.5),
    _ => 0,
  };

  bool get _blinks => (t > 0.5 && t < 0.57) || (t > 0.68 && t < 0.75);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final fill = Paint()..color = look.background;
    final box = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 100, 100),
      const Radius.circular(26),
    );
    canvas
      ..drawRRect(box, fill)
      ..save()
      ..clipRRect(box);

    // Piyoda: tana, yoqa va bosh. O'lchamlari logodagidek, boshi kattaroq.
    fill.color = look.body;
    canvas.drawPath(
      Path()
        ..moveTo(37, 72)
        ..quadraticBezierTo(35, 88, 21, 101)
        ..lineTo(79, 101)
        ..quadraticBezierTo(65, 88, 63, 72)
        ..close(),
      fill,
    );
    fill.color = look.collar;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(29, 70, 42, 9),
        const Radius.circular(4.5),
      ),
      fill,
    );

    final move = _move;
    canvas
      ..save()
      ..translate(50 + move.dx, 70 + move.dy)
      ..rotate(_tilt)
      ..translate(-50, -70);
    fill.color = look.body;
    canvas.drawCircle(const Offset(50, 48), 25, fill);
    _cap(canvas, fill);
    _face(canvas);
    canvas.restore();
    if (mood == CoachMood.shocked || mood == CoachMood.proud) {
      _exclamation(canvas, fill);
    }
    canvas.restore();
  }

  void _cap(Canvas canvas, Paint fill) {
    fill.color = const Color(0xFFD99A17);
    canvas.drawPath(
      Path()
        ..moveTo(33, 22)
        ..lineTo(33, 32)
        ..quadraticBezierTo(50, 38, 67, 32)
        ..lineTo(67, 22)
        ..close(),
      fill,
    );
    fill.color = gold;
    canvas.drawPath(
      Path()
        ..moveTo(50, 8)
        ..lineTo(80, 20)
        ..lineTo(50, 32)
        ..lineTo(20, 20)
        ..close(),
      fill,
    );
    final cord = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    canvas.drawLine(const Offset(24, 21.5), const Offset(22, 36), cord);
    canvas.drawCircle(const Offset(22, 38), 3.4, fill);
  }

  void _face(Canvas canvas) {
    final ink = Paint()..color = look.ink;
    final line = Paint()
      ..color = look.ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.2;
    const left = Offset(41, 48), right = Offset(59, 48);

    if (_blinks && mood != CoachMood.proud) {
      for (final eye in [left, right]) {
        canvas.drawLine(eye.translate(-4, 0), eye.translate(4, 0), line);
      }
    } else {
      _eyes(canvas, left, right, ink, line);
    }

    if (mood == CoachMood.worried) {
      canvas
        ..drawLine(const Offset(36, 42), const Offset(44, 39), line)
        ..drawLine(const Offset(64, 42), const Offset(56, 39), line);
    }

    switch (mood) {
      case CoachMood.proud:
        canvas.drawPath(
          Path()
            ..moveTo(41, 56)
            ..quadraticBezierTo(50, 71, 59, 56)
            ..close(),
          ink,
        );
      case CoachMood.happy:
        canvas.drawPath(
          Path()
            ..moveTo(42, 57)
            ..quadraticBezierTo(50, 65, 58, 57),
          line,
        );
      case CoachMood.calm:
        canvas.drawPath(
          Path()
            ..moveTo(44, 59)
            ..quadraticBezierTo(50, 62, 56, 59),
          line,
        );
      case CoachMood.worried:
        canvas.drawPath(
          Path()
            ..moveTo(43, 62)
            ..quadraticBezierTo(50, 56, 57, 62),
          line,
        );
      case CoachMood.shocked:
        canvas.drawOval(
          Rect.fromCenter(center: const Offset(50, 62.5), width: 8, height: 10),
          ink,
        );
      case CoachMood.thinking:
        canvas.drawLine(const Offset(47, 60.5), const Offset(56, 59), line);
    }
  }

  void _eyes(Canvas canvas, Offset left, Offset right, Paint ink, Paint line) {
    switch (mood) {
      case CoachMood.proud:
        // Kulgidan qisilgan ko'zlar.
        for (final eye in [left, right]) {
          canvas.drawPath(
            Path()
              ..moveTo(eye.dx - 4.5, eye.dy + 1.5)
              ..quadraticBezierTo(
                eye.dx,
                eye.dy - 6,
                eye.dx + 4.5,
                eye.dy + 1.5,
              ),
            line,
          );
        }
      case CoachMood.shocked:
        for (final eye in [left, right]) {
          canvas
            ..drawCircle(eye, 5.6, Paint()..color = const Color(0xFFFFFFFF))
            ..drawCircle(eye, 5.6, line..strokeWidth = 2)
            ..drawCircle(eye, 2.4, Paint()..color = pine);
        }
        line.strokeWidth = 3.2;
      case CoachMood.thinking:
        // Yuqoriga qarab o'ylayapti.
        for (final eye in [left, right]) {
          canvas.drawCircle(eye.translate(2, -2), 3.2, ink);
        }
      case _:
        for (final eye in [left, right]) {
          canvas.drawCircle(eye, 3.4, ink);
        }
    }
  }

  void _exclamation(Canvas canvas, Paint fill) {
    // Bir oz kechikib, sakrab chiqadi.
    final scale = Curves.elasticOut.transform((t * 2.2 - 0.2).clamp(0, 1));
    fill.color = look.mark;
    canvas
      ..translate(87.5, 72)
      ..scale(scale)
      ..translate(-87.5, -72)
      ..drawPath(
        Path()
          ..moveTo(82, 40)
          ..lineTo(93, 40)
          ..lineTo(90.5, 60)
          ..lineTo(84.5, 60)
          ..close(),
        fill,
      )
      ..drawCircle(const Offset(87.5, 67.5), 4.8, fill);
  }

  @override
  bool shouldRepaint(_CoachPainter old) =>
      old.mood != mood || old.look != look || old.t != t;
}

/// Ustozning gapi: burchagi yuqoridagi [CoachAvatar] ga qaragan pufak.
class CoachBubble extends StatelessWidget {
  const CoachBubble({
    super.key,
    required this.color,
    required this.child,
    this.tail = 28,
  });

  final Color color;

  /// Uchining chapdan masofasi: avatarning o'rtasi.
  final double tail;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BubblePainter(color, tail),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        12,
        _BubblePainter.height + 10,
        12,
        12,
      ),
      child: child,
    ),
  );
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.color, this.tail);

  static const height = 8.0;

  final Color color;
  final double tail;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Path()
      ..addRRect(
        RRect.fromLTRBR(
          0,
          height,
          size.width,
          size.height,
          const Radius.circular(14),
        ),
      );
    final tip = Path()
      ..moveTo(tail - 9, height + 1)
      ..lineTo(tail, 0)
      ..lineTo(tail + 9, height + 1)
      ..close();
    canvas.drawPath(
      Path.combine(PathOperation.union, body, tip),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.color != color || old.tail != tail;
}
