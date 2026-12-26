import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';

/// Video o'lchami, piksel.
enum VideoFormat {
  /// Reels, Shorts va Stories.
  vertical(1080, 1920),

  /// Telegram va oddiy postlar.
  square(1080, 1080);

  const VideoFormat(this.width, this.height);

  final int width;
  final int height;
}

/// Videodagi bitta yurish.
class VideoMove {
  const VideoMove({
    required this.ply,
    required this.before,
    required this.after,
    required this.move,
    required this.to,
    required this.label,
    this.glyph,
    this.title,
    this.caption,
    this.arrows = const [],
    this.whitePercent,
  });

  final int ply;
  final Position before;
  final Position after;
  final Move move;

  /// Belgi qo'yiladigan katak.
  final Square to;

  /// `12. Nf3` yoki `12... Nf6`.
  final String label;
  final MoveGlyph? glyph;

  /// Ta'kidlanganda ko'rinadigan yozuvlar.
  final String? title;
  final String? caption;
  final List<(Square, Square)> arrows;

  /// Yurishdan keyin oqlarning yutish ehtimoli, tahlil bo'lmasa `null`.
  final double? whitePercent;
}

/// Videoda alohida to'xtab ko'rsatishga arziydigan baholar, muhimi birinchi.
const highlightGlyphs = [
  MoveGlyph.brilliant,
  MoveGlyph.great,
  MoveGlyph.blunder,
  MoveGlyph.miss,
  MoveGlyph.mistake,
];

/// Bitta yurishning vaqti, soniyada.
class VideoShot {
  const VideoShot({
    required this.move,
    required this.start,
    required this.slide,
    required this.hold,
    required this.highlighted,
  });

  final VideoMove move;
  final double start;

  /// Dona yurib borguncha.
  final double slide;

  /// Yetib borgandan keyin.
  final double hold;
  final bool highlighted;

  double get end => start + slide + hold;
}

/// Bir lahzada ekranda nima ko'rinishi.
class VideoMoment {
  const VideoMoment({this.shot, this.slide = 1, this.held = 0, this.outro = 0});

  /// Birinchi yurishgacha `null`.
  final VideoShot? shot;

  /// Dona yo'lning qancha qismini bosgan, 0..1.
  final double slide;

  /// Yurish tugaganidan beri o'tgan vaqt. Harakat tugagach o'zgarmaydi.
  final double held;

  /// Yakuniy reklama qanchalik ko'ringan, 0..1.
  final double outro;

  @override
  bool operator ==(Object other) =>
      other is VideoMoment &&
      other.shot == shot &&
      other.slide == slide &&
      other.held == held &&
      other.outro == outro;

  @override
  int get hashCode => Object.hash(shot, slide, held, outro);
}

/// Yurishlar qachon boshlanib, qancha turishi.
class VideoScript {
  VideoScript._(this.shots, this.duration, this.outroStart);

  /// [moves] ketma-ket yurishlar. [main] berilsa, faqat shu yurish
  /// ta'kidlanadi, aks holda eng muhimlari.
  factory VideoScript(List<VideoMove> moves, {int? main}) {
    final highlights = main != null ? {main} : _highlights(moves);
    final emphasised = moves.where((m) => highlights.contains(m.ply)).length;
    // Uzun o'yin ham qisqa videoga sig'sin.
    final isLong = moves.length > _shortClip;
    final slide = isLong ? 0.24 : 0.36;
    final free = _maxPlay - emphasised * _highlightHold;
    final hold = moves.isEmpty
        ? 0.0
        : (free / moves.length - slide).clamp(0.1, isLong ? 0.4 : 0.45);

    final shots = <VideoShot>[];
    var time = _intro;
    for (final move in moves) {
      final highlighted = highlights.contains(move.ply);
      final shot = VideoShot(
        move: move,
        start: time,
        slide: highlighted ? 0.45 : slide,
        hold: move.ply == main
            ? _mainHold
            : highlighted
            ? _highlightHold
            : hold.toDouble(),
        highlighted: highlighted,
      );
      shots.add(shot);
      time = shot.end;
    }
    time += _finalHold;
    return VideoScript._(shots, time + _outro, time);
  }

  static const fps = 30;
  static const _shortClip = 16;
  static const _maxHighlights = 8;

  // Soniyalar.
  static const _intro = 0.7;
  static const _maxPlay = 42.0;
  static const _mainHold = 2.8;
  static const _highlightHold = 1.7;
  static const _finalHold = 0.8;
  static const _outro = 1.6;
  static const _outroFade = 0.35;

  /// Belgi, yozuv va strelkalar shu vaqtda to'liq chiqib bo'ladi.
  static const settleTime = 1.0;

  final List<VideoShot> shots;
  final double duration;

  /// Yakuniy reklama boshlanishi.
  final double outroStart;

  int get frameCount => (duration * fps).round();

  static Set<int> _highlights(List<VideoMove> moves) {
    final found = [
      for (final move in moves)
        if (move.after.isCheckmate) move.ply,
      for (final glyph in highlightGlyphs)
        for (final move in moves)
          if (move.glyph == glyph) move.ply,
    ];
    return found.take(_maxHighlights).toSet();
  }

  VideoMoment at(double time) {
    if (time >= outroStart) {
      return VideoMoment(
        shot: shots.lastOrNull,
        held: settleTime,
        outro: ((time - outroStart) / _outroFade).clamp(0, 1),
      );
    }
    final shot = shots.where((s) => s.start <= time).lastOrNull;
    if (shot == null) return const VideoMoment();
    final local = time - shot.start;
    return VideoMoment(
      shot: shot,
      slide: (local / shot.slide).clamp(0, 1),
      held: (local - shot.slide).clamp(0, settleTime),
    );
  }
}
