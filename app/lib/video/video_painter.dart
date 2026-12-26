import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../widgets/glyph_badge.dart';
import 'video_script.dart';

/// Video uchun oldindan yuklangan rasmlar.
class VideoImages {
  const VideoImages({required this.pieces, required this.mark});

  static Future<VideoImages> load() async {
    // Eng katta nusxasi olinadi: katak ekrandagidan yirik.
    const config = ImageConfiguration(devicePixelRatio: 4);
    Future<ui.Image> image(ImageProvider provider) {
      final result = Completer<ui.Image>();
      final stream = provider.resolve(config);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (info, _) {
          result.complete(info.image.clone());
          info.dispose();
          stream.removeListener(listener);
        },
        onError: (error, stack) {
          result.completeError(error, stack);
          stream.removeListener(listener);
        },
      );
      stream.addListener(listener);
      return result.future;
    }

    final assets = PieceSet.cburnettAssets.entries.toList();
    final images = await Future.wait([
      for (final entry in assets) image(entry.value),
      image(const AssetImage('assets/mark.png')),
    ]);
    return VideoImages(
      pieces: {for (final (i, entry) in assets.indexed) entry.key: images[i]},
      mark: images.last,
    );
  }

  final Map<PieceKind, ui.Image> pieces;
  final ui.Image mark;

  void dispose() {
    for (final image in pieces.values) {
      image.dispose();
    }
    mark.dispose();
  }
}

/// Videodagi o'zgarmas narsalar.
class VideoScene {
  const VideoScene({
    required this.script,
    required this.start,
    required this.orientation,
    required this.white,
    required this.black,
    required this.slogan,
    required this.images,
    this.startWhitePercent,
    this.board = BoardTheme.pine,
  });

  final VideoScript script;

  /// Birinchi yurishgacha turadigan pozitsiya.
  final Position start;
  final Side orientation;

  /// O'yinchilarning ismi va reytingi.
  final String white;
  final String black;
  final String slogan;
  final VideoImages images;
  final double? startWhitePercent;
  final BoardTheme board;

  bool get hasEval =>
      startWhitePercent != null ||
      script.shots.any((s) => s.move.whitePercent != null);
}

/// Ikki pozitsiya orasida doskada nima o'zgargani.
@visibleForTesting
({
  Map<Square, Piece> still,
  List<(Piece, Square, Square)> moving,
  Map<Square, Piece> captured,
})
boardChange(Board before, Board after) {
  final still = <Square, Piece>{};
  final left = <Square, Piece>{};
  final arrived = <Square, Piece>{};
  for (final square in Square.values) {
    final was = before.pieceAt(square);
    final now = after.pieceAt(square);
    if (was == now) {
      if (now != null) still[square] = now;
      continue;
    }
    if (was != null) left[square] = was;
    if (now != null) arrived[square] = now;
  }
  final moving = <(Piece, Square, Square)>[];
  arrived.forEach((to, piece) {
    // Avval aynan shu dona, keyin aylangan piyoda qidiriladi.
    final from =
        left.keys.where((s) => left[s] == piece).firstOrNull ??
        left.keys
            .where((s) => left[s] == Piece(color: piece.color, role: Role.pawn))
            .firstOrNull;
    if (from == null) {
      still[to] = piece;
      return;
    }
    moving.add((left.remove(from)!, from, to));
  });
  return (still: still, moving: moving, captured: left);
}

/// Sahna joylashuvi, 1080 piksel kenglikda.
class _Layout {
  const _Layout({
    required this.brand,
    required this.top,
    required this.board,
    required this.bottom,
    required this.caption,
    required this.scale,
  });

  factory _Layout.of(VideoFormat format) => switch (format) {
    // Tepa va pastini Reels va Shorts tugmalari yopadi.
    VideoFormat.vertical => const _Layout(
      brand: Rect.fromLTWH(40, 170, 1000, 100),
      top: Rect.fromLTWH(80, 296, 960, 64),
      board: Rect.fromLTWH(80, 368, 960, 960),
      bottom: Rect.fromLTWH(80, 1336, 960, 64),
      caption: Rect.fromLTWH(60, 1424, 960, 250),
      scale: 1,
    ),
    VideoFormat.square => const _Layout(
      brand: Rect.fromLTWH(740, 906, 280, 100),
      top: Rect.fromLTWH(180, 16, 760, 52),
      board: Rect.fromLTWH(180, 70, 760, 760),
      bottom: Rect.fromLTWH(180, 834, 760, 52),
      caption: Rect.fromLTWH(60, 900, 660, 140),
      scale: 0.72,
    ),
  };

  final Rect brand;
  final Rect top;
  final Rect board;
  final Rect bottom;
  final Rect caption;

  /// Yozuvlar o'lchami.
  final double scale;
}

/// Bir lahzani chizadi. Ekrandagi ko'rinish va video fayl shu yerdan chiqadi.
class VideoPainter extends CustomPainter {
  VideoPainter({required this.scene, required this.format, required this.time})
    : super(repaint: time);

  final VideoScene scene;
  final VideoFormat format;
  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(size.width / format.width, size.height / format.height);
    paintMoment(canvas, scene, format, scene.script.at(time.value));
    canvas.restore();
  }

  @override
  bool shouldRepaint(VideoPainter old) =>
      old.scene != scene || old.format != format || old.time != time;
}

void paintMoment(
  Canvas canvas,
  VideoScene scene,
  VideoFormat format,
  VideoMoment moment,
) => _Painter(canvas, scene, format, moment).paint();

class _Painter {
  _Painter(this.canvas, this.scene, this.format, this.moment)
    : layout = _Layout.of(format),
      shot = moment.shot;

  final Canvas canvas;
  final VideoScene scene;
  final VideoFormat format;
  final VideoMoment moment;
  final _Layout layout;
  final VideoShot? shot;

  Rect get _screen =>
      Rect.fromLTWH(0, 0, format.width.toDouble(), format.height.toDouble());
  double get _cell => layout.board.width / 8;

  /// Belgi va yozuvning chiqishi, 0..1.
  double _appear(double delay, double length) =>
      ((moment.held - delay) / length).clamp(0.0, 1.0);

  void paint() {
    _background();
    if (moment.outro < 1) {
      _brand();
      _player(layout.top, scene.orientation.opposite);
      _player(layout.bottom, scene.orientation);
      if (scene.hasEval) _evalBar();
      _board();
      _caption();
    }
    if (moment.outro > 0) _outro();
  }

  void _background({double opacity = 1}) {
    final shader = ui.Gradient.radial(
      _screen.center,
      _screen.longestSide * 0.7,
      [
        const Color(0xFF17503C).withValues(alpha: opacity),
        const Color(0xFF0A2A1F).withValues(alpha: opacity),
      ],
    );
    canvas.drawRect(_screen, Paint()..shader = shader);
  }

  void _image(ui.Image image, Rect target, {double opacity = 1}) =>
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        target,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Color.fromRGBO(0, 0, 0, opacity),
      );

  TextPainter _text(
    String text, {
    required double size,
    Color color = cream,
    FontWeight weight = FontWeight.w700,
    double maxWidth = double.infinity,
    int maxLines = 1,
    TextAlign align = TextAlign.left,
    double height = 1.2,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Figtree',
        fontFamilyFallback: fontFallback,
        fontSize: size,
        color: color,
        fontWeight: weight,
        height: height,
      ),
    ),
    textDirection: TextDirection.ltr,
    textAlign: align,
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);

  void _brand() {
    final area = layout.brand;
    final name = _text('Patzer2GM', size: 60 * layout.scale, maxWidth: 400);
    final mark = area.height;
    const gap = 14.0;
    final left = area.center.dx - (mark + gap + name.width) / 2;
    _image(scene.images.mark, Rect.fromLTWH(left, area.top, mark, mark));
    name.paint(
      canvas,
      Offset(left + mark + gap, area.center.dy - name.height / 2),
    );
    name.dispose();
  }

  void _player(Rect area, Side side) {
    final height = area.height;
    final dot = Rect.fromCenter(
      center: Offset(area.left + height * 0.26, area.center.dy),
      width: height * 0.4,
      height: height * 0.4,
    );
    final shape = RRect.fromRectAndRadius(dot, const Radius.circular(6));
    canvas
      ..drawRRect(
        shape,
        Paint()
          ..color = side == Side.white ? Colors.white : const Color(0xFF1B1B1B),
      )
      ..drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = creamMuted,
      );
    final name = _text(
      side == Side.white ? scene.white : scene.black,
      size: height * 0.6,
      maxWidth: area.width - height * 0.7,
    );
    name.paint(
      canvas,
      Offset(area.left + height * 0.7, area.center.dy - name.height / 2),
    );
    name.dispose();
  }

  void _evalBar() {
    final shots = scene.script.shots;
    final index = shot == null ? -1 : shots.indexOf(shot!);
    var from = scene.startWhitePercent ?? 50;
    for (var i = 0; i < index; i++) {
      from = shots[i].move.whitePercent ?? from;
    }
    final to = shot?.move.whitePercent ?? from;
    final white = ui.lerpDouble(from, to, Curves.easeInOut.transform(_slide))!;
    final board = layout.board;
    final bar = Rect.fromLTWH(board.left - 40, board.top, 26, board.height);
    final edge = scene.orientation == Side.white
        ? bar.bottom - bar.height * white / 100
        : bar.top + bar.height * white / 100;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(bar, const Radius.circular(13)))
      ..drawRect(bar, Paint()..color = const Color(0xFF26302B))
      ..drawRect(
        scene.orientation == Side.white
            ? Rect.fromLTRB(bar.left, edge, bar.right, bar.bottom)
            : Rect.fromLTRB(bar.left, bar.top, bar.right, edge),
        Paint()..color = const Color(0xFFF7F7F7),
      )
      ..restore();
  }

  double get _slide => moment.slide;

  Rect _cellOf(Square square) {
    final flipped = scene.orientation == Side.black;
    final column = flipped ? 7 - square.file : square.file.value;
    final row = flipped ? square.rank.value : 7 - square.rank;
    return layout.board.topLeft + Offset(column * _cell, row * _cell) &
        Size.square(_cell);
  }

  void _piece(Piece piece, Rect target, {double opacity = 1}) {
    if (scene.images.pieces[piece.kind] case final image?) {
      _image(image, target, opacity: opacity);
    }
  }

  void _board() {
    final board = layout.board;
    canvas
      ..save()
      ..clipRRect(RRect.fromRectAndRadius(board, const Radius.circular(18)));
    for (final square in Square.values) {
      canvas.drawRect(
        _cellOf(square),
        Paint()
          ..isAntiAlias = false
          ..color = (square.file + square.rank).isEven
              ? scene.board.dark
              : scene.board.light,
      );
    }
    final shot = this.shot;
    if (shot == null) {
      for (final (square, piece) in scene.start.board.pieces) {
        _piece(piece, _cellOf(square));
      }
    } else {
      final change = boardChange(shot.move.before.board, shot.move.after.board);
      for (final (_, from, to) in change.moving) {
        final color = Paint()..color = lastMoveColor;
        canvas
          ..drawRect(_cellOf(from), color)
          ..drawRect(_cellOf(to), color);
      }
      change.still.forEach((square, piece) => _piece(piece, _cellOf(square)));
      final gone = ((_slide - 0.6) / 0.4).clamp(0.0, 1.0);
      if (gone < 1) {
        change.captured.forEach(
          (square, piece) => _piece(piece, _cellOf(square), opacity: 1 - gone),
        );
      }
      final way = Curves.easeInOutCubic.transform(_slide);
      for (final (piece, from, to) in change.moving) {
        final arrived = _slide == 1 ? shot.move.after.board.pieceAt(to) : null;
        _piece(arrived ?? piece, Rect.lerp(_cellOf(from), _cellOf(to), way)!);
      }
      if (shot.highlighted) _arrows(shot.move);
    }
    canvas.restore();
    // Burchak kataklarida belgi doskadan chiqib turadi.
    if (shot != null && moment.held > 0) _badge(shot);
  }

  void _arrows(VideoMove move) {
    final shown = Curves.easeOut.transform(_appear(0.45, 0.4));
    if (shown == 0) return;
    final paint = Paint()..color = ideaColor.withValues(alpha: 0.85 * shown);
    for (final (from, to) in move.arrows) {
      final start = _cellOf(from).center;
      final end = Offset.lerp(start, _cellOf(to).center, shown)!;
      final way = end - start;
      if (way.distance < _cell * 0.5) continue;
      final unit = way / way.distance;
      final side = Offset(-unit.dy, unit.dx);
      final neck = end - unit * _cell * 0.36;
      canvas.drawPath(
        Path()..addPolygon([
          start + side * _cell * 0.08,
          neck + side * _cell * 0.08,
          neck + side * _cell * 0.22,
          end,
          neck - side * _cell * 0.22,
          neck - side * _cell * 0.08,
          start - side * _cell * 0.08,
        ], true),
        paint,
      );
    }
  }

  void _badge(VideoShot shot) {
    final glyph = shot.move.glyph;
    if (glyph == null) return;
    final cell = _cellOf(shot.move.to);
    final size = _cell * (shot.highlighted ? 0.6 : 0.42);
    final board = layout.board;
    // Doska chetidan ko'pi bilan yarmi chiqadi.
    final center = Offset(
      (cell.right - size * 0.15).clamp(board.left, board.right),
      math.max(cell.top + size * 0.15, board.top),
    );
    final pop = Curves.easeOutBack.transform(_appear(0, 0.35));
    if (shot.highlighted) {
      final wave = _appear(0.05, 0.8);
      if (wave > 0 && wave < 1) {
        final fade = 1 - wave;
        final color = glyphColor(glyph).withValues(alpha: fade);
        final reach = _cell * (0.3 + 1.2 * Curves.easeOut.transform(wave));
        canvas.drawCircle(
          cell.center,
          reach,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 10 * fade + 2
            ..color = color,
        );
        if (!glyph.isError) {
          for (var i = 0; i < 12; i++) {
            final angle = i * math.pi / 6;
            canvas.drawCircle(
              cell.center +
                  Offset(math.cos(angle), math.sin(angle)) *
                      reach *
                      (i.isEven ? 1.25 : 1.05),
              (i.isEven ? 8 : 5) * fade,
              Paint()..color = gold.withValues(alpha: fade),
            );
          }
        }
      }
    }
    if (pop <= 0) return;
    final radius = size / 2 * pop;
    canvas
      ..drawCircle(
        center + const Offset(0, 3),
        radius,
        Paint()..color = const Color(0x55000000),
      )
      ..drawCircle(center, radius, Paint()..color = glyphColor(glyph));
    final icon = glyphIcon(glyph);
    final symbol = TextPainter(
      text: TextSpan(
        text: icon == null ? glyph.symbol : String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon?.fontFamily ?? 'Figtree',
          fontSize: radius * (icon == null ? 1.15 : 1.3),
          height: 1,
          fontWeight: icon == null ? FontWeight.w800 : null,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    symbol
      ..paint(canvas, center - Offset(symbol.width / 2, symbol.height / 2))
      ..dispose();
  }

  void _caption() {
    final shot = this.shot;
    if (shot == null) return;
    final area = layout.caption;
    final scale = layout.scale;
    final centered = format == VideoFormat.vertical;
    var top = area.top;
    void line(TextPainter text, {double opacity = 1}) {
      final at = Offset(
        centered ? area.center.dx - text.width / 2 : area.left,
        top,
      );
      if (opacity < 1) {
        canvas.saveLayer(
          area.inflate(10),
          Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
        );
      }
      text.paint(canvas, at);
      if (opacity < 1) canvas.restore();
      top += text.height;
      text.dispose();
    }

    final move = shot.move;
    final shown = shot.highlighted ? _appear(0.1, 0.3) : 0.0;
    if (move.title == null || shown == 0) {
      line(_text(move.label, size: 56 * scale, color: creamMuted));
      return;
    }
    line(
      _text(
        '${move.title} · ${move.label}',
        size: 60 * scale,
        color: (move.glyph?.isError ?? false) ? const Color(0xFFFFA59B) : gold,
        weight: FontWeight.w800,
        maxWidth: area.width,
      ),
      opacity: shown,
    );
    if (move.caption case final caption?) {
      top += 10 * scale;
      line(
        _text(
          caption,
          size: 44 * scale,
          weight: FontWeight.w500,
          maxWidth: area.width,
          maxLines: centered ? 3 : 2,
          align: centered ? TextAlign.center : TextAlign.left,
          height: 1.25,
        ),
        opacity: shown,
      );
    }
  }

  void _outro() {
    final shown = Curves.easeOut.transform(moment.outro);
    canvas.saveLayer(_screen, Paint()..color = Color.fromRGBO(0, 0, 0, shown));
    _background();
    final center = _screen.center;
    final mark = 340 * (0.85 + 0.15 * shown);
    _image(
      scene.images.mark,
      Rect.fromCenter(
        center: center - const Offset(0, 140),
        width: mark,
        height: mark,
      ),
    );
    final name = _text('Patzer2GM', size: 110, weight: FontWeight.w800);
    name.paint(canvas, Offset(center.dx - name.width / 2, center.dy + 60));
    final slogan = _text(
      scene.slogan,
      size: 46,
      color: gold,
      maxWidth: 960,
      maxLines: 2,
      align: TextAlign.center,
    );
    slogan.paint(
      canvas,
      Offset(center.dx - slogan.width / 2, center.dy + 60 + name.height + 14),
    );
    name.dispose();
    slogan.dispose();
    canvas.restore();
  }
}
