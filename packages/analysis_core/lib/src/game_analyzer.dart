import 'package:dartchess/dartchess.dart';

import 'engine.dart';
import 'evaluation.dart';
import 'game_replay.dart';
import 'game_summary.dart';
import 'move_review.dart';

/// Tahlilning joriy holati. Hisoblanmagan qismlar `null`.
class GameAnalysis {
  const GameAnalysis({
    required this.lines,
    required this.reviews,
    required this.done,
    this.summary,
  });

  /// Har bir pozitsiya uchun dvijok natijasi.
  final List<List<EngineLine>?> lines;

  /// `reviews[i]` `i`-yurish bahosi, `reviews[0]` doim `null`.
  final List<MoveReview?> reviews;

  /// Shu bosqichda hisoblangan pozitsiyalar soni.
  final int done;

  /// Hamma pozitsiya kamida bir marta ko'rilgandan keyin.
  final GameSummary? summary;

  Score? scoreAt(int ply) => lines[ply]?.first.score;
}

/// Chuqur tahlilda bitta pozitsiyaga ketadigan vaqt.
class DeepTime {
  const DeepTime({required this.critical, required this.rest});

  /// Xulosani hal qiladigan pozitsiyalar: xato yoki alohida maqtalgan
  /// yurishdan oldingi va keyingi holat.
  final Duration critical;
  final Duration rest;
}

/// Chuqur tahlil bitta yurish haqidagi xulosani o'zgartirgan.
class ReviewChange {
  const ReviewChange({
    required this.ply,
    required this.before,
    required this.after,
  });

  final int ply;
  final MoveGlyph before;

  /// [before] bilan bir xil bo'lsa, faqat tavsiya qilingan yurish o'zgargan.
  final MoveGlyph after;

  bool get isErrorCancelled => before.isError && !after.isError;
  bool get isErrorFound => !before.isError && after.isError;
}

/// O'yinni pozitsiyama-pozitsiya tahlil qiladi.
class GameAnalyzer {
  GameAnalyzer({
    required this.steps,
    Set<String> book = const {},
    Map<String, dynamic>? saved,
  }) : _lines = List.filled(steps.length, null),
       _spent = List.filled(steps.length, 0),
       _reviews = List.filled(steps.length, null) {
    // Nazariyadan chiqqandan keyin tasodifan qaytish hisobga olinmaydi.
    if (steps.first.position.fen == Chess.initial.fen) {
      while (_bookPlies + 1 < steps.length &&
          book.contains(bookKey(steps[_bookPlies + 1].position))) {
        _bookPlies++;
      }
    }
    if (saved != null) _restore(saved);
    for (var i = 0; i < steps.length; i++) {
      if (finalLines(steps[i].position) case final lines?) {
        _lines[i] = lines;
        _spent[i] = _finished;
      }
    }
    for (var i = 1; i < steps.length; i++) {
      _review(i);
    }
  }

  /// Oddiy Stockfish tushunadigan variantlar.
  static const supportedVariants = {'standard', 'fromPosition', 'chess960'};

  static const _formatVersion = 1;

  /// Tugagan pozitsiyaga dvijok kerak emas.
  static const _finished = 1 << 30;

  final List<GameStep> steps;
  final List<List<EngineLine>?> _lines;

  /// Har pozitsiyaga sarflangan vaqt, millisekund.
  final List<int> _spent;
  final List<MoveReview?> _reviews;
  int _bookPlies = 0;

  /// Birinchi chuqur tahlildan oldingi baholar va tavsiya qilingan yurishlar.
  List<({MoveGlyph glyph, String? best, double lost})?>? _beforeDeep;

  /// Shundan ko'p yo'qotilgan (foiz punkti) yurish chuqurroq tekshiriladi.
  /// Mayda noaniqliklar ham kirsa, vaqt ikki baravar ko'payadi.
  static const _criticalLoss = 10.0;

  /// Bundan kichik farq dvijok bahosining odatdagi tebranishi.
  static const _clearDifference = 5.0;

  GameAnalysis get current => _snapshot(steps.length);

  /// Hali [moveTime] davomida ko'rilmagan pozitsiyalar soni.
  int remaining(Duration moveTime) =>
      _spent.where((ms) => ms < moveTime.inMilliseconds).length;

  /// Har pozitsiyaga [moveTime] sarflab, har qadamdan keyin holatni beradi.
  ///
  /// Shuncha yoki ko'proq vaqt sarflangan pozitsiyalar qayta hisoblanmaydi,
  /// shuning uchun to'xtatilgan tahlil qolgan joyidan davom etadi.
  Stream<GameAnalysis> run(ChessEngine engine, Duration moveTime) async* {
    final moves = <String>[];
    for (var i = 0; i < steps.length; i++) {
      if (steps[i].move case final move?) {
        moves.add(steps[i - 1].position.normalizeMove(move).uci);
      }
      if (_spent[i] >= moveTime.inMilliseconds) continue;
      _lines[i] = await engine.analyse(
        initialFen: steps.first.position.fen,
        moves: List.of(moves),
        turn: steps[i].position.turn,
        moveTime: moveTime,
      );
      _spent[i] = moveTime.inMilliseconds;
      _review(i);
      _review(i + 1);
      // Uning bahosi raqib xatosiga bog'liq, u esa hozir o'zgargan bo'lishi mumkin.
      _review(i + 2);
      yield _snapshot(steps.length - remaining(moveTime));
    }
  }

  /// Chuqur tahlilga (yoki uning qolgan qismiga) ketadigan vaqt.
  ///
  /// Yangi xato topilsa yoki eskisi bekor bo'lsa, yo'l-yo'lakay o'zgaradi.
  Duration deepRemaining(DeepTime time) {
    var sum = Duration.zero;
    for (var i = 0; i < steps.length; i++) {
      final target = _deepTarget(i, time);
      if (_spent[i] < target.inMilliseconds) sum += target;
    }
    return sum;
  }

  /// Vaqtning ko'pini hal qiluvchi pozitsiyalarga beradi. Avval ular ko'riladi:
  /// to'xtatilsa ham, foydaning asosiy qismi qoladi.
  Stream<GameAnalysis> runDeep(ChessEngine engine, DeepTime time) async* {
    _beforeDeep ??= [
      for (final review in _reviews)
        review == null
            ? null
            : (
                glyph: review.glyph,
                best: review.bestMove?.uci,
                lost: review.lostPercent,
              ),
    ];
    final moves = [
      for (var i = 1; i < steps.length; i++)
        steps[i - 1].position.normalizeMove(steps[i].move!).uci,
    ];
    while (true) {
      int? next;
      for (var i = 0; i < steps.length; i++) {
        final target = _deepTarget(i, time);
        if (_spent[i] >= target.inMilliseconds) continue;
        next ??= i;
        if (target != time.critical) continue;
        next = i;
        break;
      }
      if (next == null) return;
      final i = next, moveTime = _deepTarget(i, time);
      _lines[i] = await engine.analyse(
        initialFen: steps.first.position.fen,
        moves: moves.sublist(0, i),
        turn: steps[i].position.turn,
        moveTime: moveTime,
      );
      _spent[i] = moveTime.inMilliseconds;
      _review(i);
      _review(i + 1);
      _review(i + 2);
      yield current;
    }
  }

  Duration _deepTarget(int i, DeepTime time) {
    if (_spent[i] == _finished) return Duration.zero;
    if (_isCritical(i) || _isCritical(i + 1)) return time.critical;
    // Nazariyadagi yurishlar bahosi baribir "kitob".
    return i < _bookPlies ? Duration.zero : time.rest;
  }

  bool _isCritical(int ply) {
    if (ply < 1 || ply >= steps.length) return false;
    final review = _reviews[ply];
    return switch (review?.glyph) {
      null || MoveGlyph.book => false,
      MoveGlyph.brilliant || MoveGlyph.great => true,
      _ => review!.lostPercent > _criticalLoss,
    };
  }

  /// Chuqur tahlil o'zgartirgan xulosalar. Hali qilinmagan bo'lsa `null`.
  ///
  /// Faqat jiddiy xatolarga tegishli, sezilarli o'zgarishlar: chegaradagi
  /// "noaniqlik" goh "yaxshi", goh "xato" bo'lib turadi.
  List<ReviewChange>? get deepChanges {
    final before = _beforeDeep;
    if (before == null) return null;
    final changes = <ReviewChange>[];
    for (var i = 1; i < steps.length; i++) {
      final old = before[i], now = _reviews[i];
      if (old == null || now == null) continue;
      final wasSerious = _isSerious(old.glyph),
          isSerious = _isSerious(now.glyph);
      final regraded =
          old.glyph != now.glyph &&
          (old.lost - now.lostPercent).abs() >= _clearDifference;
      final sameBest = old.best == now.bestMove?.uci;
      if (!(regraded && (wasSerious || isSerious)) &&
          !(wasSerious && isSerious && !sameBest)) {
        continue;
      }
      changes.add(ReviewChange(ply: i, before: old.glyph, after: now.glyph));
    }
    return changes;
  }

  static bool _isSerious(MoveGlyph glyph) => switch (glyph) {
    MoveGlyph.miss || MoveGlyph.mistake || MoveGlyph.blunder => true,
    _ => false,
  };

  /// Saqlash uchun: faqat dvijok natijalari. Yurish baholari ulardan qayta
  /// hisoblanadi, shuning uchun qoidalar o'zgarsa ham saqlangani yaroqli.
  Map<String, Object?> toJson() => {
    'version': _formatVersion,
    'positions': [
      for (var i = 0; i < steps.length; i++)
        if (_lines[i] == null || _spent[i] == _finished)
          null
        else
          {
            'ms': _spent[i],
            'lines': [for (final line in _lines[i]!) line.toJson()],
          },
    ],
    if (_beforeDeep case final before?)
      'beforeDeep': [
        for (final review in before)
          review == null ? null : [review.glyph.name, review.best, review.lost],
      ],
  };

  /// Mos kelmaydigan yoki buzilgan yozuv e'tiborsiz qoldiriladi.
  void _restore(Map<String, dynamic> saved) {
    if (saved['version'] != _formatVersion) return;
    final positions = saved['positions'];
    if (positions is! List || positions.length != steps.length) return;
    for (var i = 0; i < steps.length; i++) {
      if (positions[i] case {'ms': final int ms, 'lines': final List lines}) {
        final parsed = [for (final line in lines) ?EngineLine.tryParse(line)];
        if (parsed.isEmpty || parsed.length != lines.length) continue;
        _lines[i] = parsed;
        _spent[i] = ms;
      }
    }
    if (saved['beforeDeep'] case final List before
        when before.length == steps.length) {
      final glyphs = MoveGlyph.values.asNameMap();
      _beforeDeep = [
        for (final review in before)
          switch (review) {
            [final String glyph, final String? best, final num lost]
                when glyphs.containsKey(glyph) =>
              (glyph: glyphs[glyph]!, best: best, lost: lost.toDouble()),
            _ => null,
          },
      ];
    }
  }

  void _review(int i) {
    if (i < 1 || i >= steps.length) return;
    final before = _lines[i - 1], after = _lines[i];
    if (before == null || after == null) return;
    _reviews[i] = reviewMove(
      previous: steps[i - 1],
      current: steps[i],
      before: before,
      after: after,
      opponentGlyph: _reviews[i - 1]?.glyph,
      inBook: i <= _bookPlies,
    );
  }

  GameAnalysis _snapshot(int done) {
    final scores = [for (final l in _lines) ?l?.first.score];
    final accuracy = scores.length == steps.length
        ? gameAccuracy(scores, firstMover: steps.first.position.turn)
        : null;
    SideSummary side(Side side, double? accuracy) {
      final counts = <MoveGlyph, int>{};
      for (var i = 1; i < steps.length; i++) {
        if (steps[i].mover != side) continue;
        if (_reviews[i]?.glyph case final glyph?) {
          counts[glyph] = (counts[glyph] ?? 0) + 1;
        }
      }
      return SideSummary(accuracy: accuracy, counts: counts);
    }

    return GameAnalysis(
      lines: List.of(_lines),
      reviews: List.of(_reviews),
      done: done,
      summary: accuracy == null
          ? null
          : GameSummary(
              white: side(Side.white, accuracy.white),
              black: side(Side.black, accuracy.black),
            ),
    );
  }
}

/// O'yin tugagan pozitsiya natijasi: u dvijokka berilmaydi. Aks holda `null`.
List<EngineLine>? finalLines(Position position) {
  if (!position.isGameOver) return null;
  final winner = position.outcome?.winner;
  final score = winner == null
      ? const Score.cp(0)
      : Score.checkmate(winner: winner);
  return [EngineLine(score: score, depth: 0, pv: const [])];
}
