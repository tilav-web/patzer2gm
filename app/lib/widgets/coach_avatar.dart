import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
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
  const CoachAvatar(this.mood, {super.key, this.size = 56, this.moment});

  final CoachMood mood;
  final double size;

  /// O'zgarganda (masalan, boshqa yurishga o'tilganda) ustoz bir sakraydi.
  final Object? moment;

  @override
  Widget build(BuildContext context) {
    final figure = ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _CoachPainter(
            mood,
            // Qorong'i kartada logo foni ko'rinmay qoladi.
            Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF28604A)
                : pine,
          ),
        ),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return figure;
    return TweenAnimationBuilder<double>(
      key: ValueKey((moment, mood)),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 450),
      builder: (context, t, child) {
        final swing = math.sin(t * math.pi * 3) * (1 - t);
        return Transform.rotate(
          angle: swing * (mood == CoachMood.shocked ? 0.16 : 0.07),
          child: Transform.scale(scale: 1 - swing * 0.07, child: child),
        );
      },
      child: figure,
    );
  }
}

class _CoachPainter extends CustomPainter {
  const _CoachPainter(this.mood, this.background);

  final CoachMood mood;
  final Color background;

  static const _shade = Color(0xFFE3D8BC);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final fill = Paint()..color = background;
    final box = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 100, 100),
      const Radius.circular(26),
    );
    canvas
      ..drawRRect(box, fill)
      ..save()
      ..clipRRect(box);

    // Piyoda: tana, yoqa va bosh. O'lchamlari logodagidek, boshi kattaroq.
    fill.color = cream;
    canvas
      ..drawPath(
        Path()
          ..moveTo(37, 72)
          ..quadraticBezierTo(35, 88, 21, 101)
          ..lineTo(79, 101)
          ..quadraticBezierTo(65, 88, 63, 72)
          ..close(),
        fill,
      )
      ..drawCircle(const Offset(50, 48), 25, fill);
    fill.color = _shade;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(29, 70, 42, 9),
        const Radius.circular(4.5),
      ),
      fill,
    );

    _cap(canvas, fill);
    _face(canvas);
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
    final ink = Paint()..color = pine;
    final line = Paint()
      ..color = pine
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.2;
    const left = Offset(41, 48), right = Offset(59, 48);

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
            ..drawCircle(eye, 5.6, Paint()..color = Colors.white)
            ..drawCircle(eye, 5.6, line..strokeWidth = 2)
            ..drawCircle(eye, 2.4, ink);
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

  void _exclamation(Canvas canvas, Paint fill) {
    fill.color = gold;
    canvas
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
      old.mood != mood || old.background != background;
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
