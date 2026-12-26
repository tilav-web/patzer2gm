import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'chess_game.dart';
import 'chess_profile.dart';
import 'engine.dart';
import 'evaluation.dart';
import 'exercise.dart';
import 'game_analyzer.dart';
import 'game_replay.dart';
import 'move_ideas.dart';
import 'move_review.dart';

/// O'yin nima bilan tugadi.
enum CoachEnd { checkmate, stalemate, repetition, fiftyMoves, bareKings }

/// Foydalanuvchining kompyuter javob berishidan oldin tekshirilgan yurishi.
class CoachVerdict {
  CoachVerdict({
    required this.ply,
    required this.previous,
    required this.current,
    required this.before,
    required this.after,
    this.end,
    this.inBook = false,
  });

  /// Yurishning tartib raqami, [CoachGame.steps] bo'yicha.
  final int ply;
  final GameStep previous;
  final GameStep current;

  /// Yurishdan oldingi va keyingi pozitsiyalarning dvijok natijalari.
  final List<EngineLine> before;
  final List<EngineLine> after;

  /// Yurish o'yinni tugatgan bo'lsa.
  final CoachEnd? end;

  /// Debyut kitobidagi yurishmi.
  final bool inBook;

  late final MoveReview review = reviewMove(
    previous: previous,
    current: current,
    before: before,
    after: after,
    inBook: inBook,
    explainAlways: true,
  );

  /// Xavf yo'q, faqat yutuqli yurish ko'rilmadi.
  bool get isChance => switch (review.reason?.kind) {
    _ when end != null => false,
    ReasonKind.mateMissed => true,
    ReasonKind.materialMissed => threats.isEmpty,
    _ => false,
  };

  /// Belgisi. Foiz deyarli o'zgarmasa ham dona yo'qotish xato bo'lib turadi.
  /// Shubhali noaniqlik esa aytilmaydi: bekorga ayblagandan ko'ra jim turgan
  /// yaxshi.
  MoveGlyph get glyph => switch (review.glyph) {
    final glyph when isWarning => _isError ? glyph : MoveGlyph.mistake,
    MoveGlyph.inaccuracy when end == null && _lost < _clearLoss =>
      MoveGlyph.good,
    final glyph => glyph,
  };

  /// Yutib turib durangga yo'l qo'yildi.
  bool get throwsWin =>
      end != null && end != CoachEnd.checkmate && _isError && _lost >= 10;

  /// Kompyuter yurishdan oldin to'xtatib, ogohlantirishi kerakmi.
  ///
  /// Foizdan tashqari mat va dona yo'qotish ham qaraladi: yutqazayotgan
  /// tomonda foiz deyarli o'zgarmaydi, lekin farzin berib qo'yish baribir xato.
  late final bool isWarning = switch (review.reason) {
    _ when end != null => throwsWin,
    null => false,
    MoveReason(kind: ReasonKind.mateMissed, :final mateIn?) =>
      _isError && (mateIn <= _visibleMate || _lost >= 10),
    MoveReason(kind: ReasonKind.mateAllowed, :final mateIn?) =>
      !before.first.score.isMateFor(_side.opposite) &&
          (_isError || mateIn <= _visibleMate),
    final reason => _isError || _losesPiece(reason),
  };

  /// Xulosa chegaraga yaqin: aytishdan oldin uzoqroq tekshirgan ma'qul.
  late final bool isBorderline =
      end == null && (isWarning ? _isWeakWarning : _isUnsure);

  bool get _isWeakWarning =>
      review.reason?.kind != ReasonKind.mateAllowed &&
      review.reason?.kind != ReasonKind.mateMissed &&
      (_isError ? _lost < 15 : _centipawnLoss < 400);

  /// Maqtov ham, noaniqlik ham qisqa hisobda adashishi mumkin. Noaniqlik 5
  /// punktdan boshlanadi, unga yaqinlashgan yaxshi yurish ham tekshiriladi.
  bool get _isUnsure => switch (review.glyph) {
    MoveGlyph.book => false,
    MoveGlyph.brilliant ||
    MoveGlyph.great ||
    MoveGlyph.interesting ||
    MoveGlyph.inaccuracy => true,
    _ => _lost >= 3,
  };

  /// Uzoq tekshiruvdan keyin ham shundan kam yo'qotish aniq emas.
  static const _clearLoss = 6.0;

  /// Kompyuterning javobi nima qiladi. Sokin maqsadlar tahdid emas.
  late final List<MoveIdea> threats = switch (review.replyMove) {
    final reply? => [
      for (final idea in findIdeas(
        current.position,
        reply,
        recaptures: current.isCaptureAfter(previous),
      ))
        if (!idea.kind.isQuiet && !_isMinor(idea)) idea,
    ],
    null => const [],
  };

  /// Dona olinayotganda yana nimaga hujum qilingani gapni chalg'itadi,
  /// piyodaga hujum esa xavf emas.
  bool _isMinor(MoveIdea idea) =>
      idea.kind == IdeaKind.attack &&
      (review.reason?.kind == ReasonKind.pieceLost ||
          idea.targets.first == Role.pawn);

  /// Bundan uzoq matni boshlovchi baribir ko'ra olmaydi.
  static const _visibleMate = 5;

  Side get _side => previous.position.turn;
  double get _lost => review.lostPercent;

  bool get _isError => switch (review.glyph) {
    MoveGlyph.miss || MoveGlyph.mistake || MoveGlyph.blunder => true,
    _ => false,
  };

  int get _centipawnLoss {
    final was = before.first.score.cp, now = after.first.score.cp;
    if (was == null || now == null) return 0;
    return _side == Side.white ? was - now : now - was;
  }

  /// Sababdagi material mutlaq: eng yaxshi yurishda ham ketadigan bo'lishi
  /// mumkin. Baho ham tushganigina haqiqiy yo'qotish.
  bool _losesPiece(MoveReason reason) =>
      switch (reason.kind) {
        ReasonKind.pieceLost ||
        ReasonKind.fork ||
        ReasonKind.materialLost => reason.material >= 3,
        _ => false,
      } &&
      _centipawnLoss >= 200;
}

/// Ustoz bilan o'yin: kompyuter to'liq kuchda o'ynaydi, lekin xatoni
/// jazolashdan oldin aytadi va yurishni qaytarishga ruxsat beradi.
///
/// Faqat qoidalar: dvijokni chaqirish va kutish ekran tomonda.
class CoachGame {
  CoachGame({
    required this.side,
    List<GameStep>? start,
    DateTime? createdAt,
    this.friend,
    this.warns = true,
  }) : steps = [
         ...start ?? const [GameStep(position: Chess.initial)],
       ],
       startPly = (start?.length ?? 1) - 1,
       createdAt = createdAt ?? DateTime.now().toUtc();

  static const _formatVersion = 1;

  /// Raqib shu odam uslubida o'ynaydi. `null` bo'lsa, to'liq kuchdagi ustoz.
  final ChessProfile? friend;

  /// Xatolar aytiladimi. Ustozning o'zi bilan o'yinda doim aytiladi.
  final bool warns;

  /// Raqibning o'yinlar ro'yxatidagi nomi. Haqiqiy odam emasligi ko'rinsin.
  String get opponent => friend == null ? 'Stockfish' : botName(friend!);
  static String botName(ChessProfile friend) => '${friend.username} (bot)';

  /// Shu sharoitda yana bir o'yin.
  CoachGame again() => CoachGame(
    side: side,
    start: steps.sublist(0, startPly + 1),
    friend: friend,
    warns: warns,
  );

  final DateTime createdAt;
  late final String id =
      '${ChessGame.coachPrefix}${createdAt.millisecondsSinceEpoch}';

  /// Foydalanuvchi tomoni.
  final Side side;

  /// Debyut kitobidagi pozitsiyalar kalitlari, yuklangan bo'lsa.
  Set<String> book = const {};

  /// Boshlang'ich va har bir yurishdan keyingi pozitsiya.
  final List<GameStep> steps;

  /// O'yin shu pozitsiyadan boshlangan, undan orqaga qaytib bo'lmaydi.
  final int startPly;

  /// Ogohlantirilgan yurishlar, qaytarib olinganlari ham. Mashq ko'rinishida
  /// saqlanadi. Qaytarilgan o'yinda bitta yurish raqami takrorlanishi mumkin,
  /// shuning uchun [Exercise.ply] bu yerda ogohlantirish raqami.
  final List<Exercise> warnings = [];

  /// Mashq uchun: bir pozitsiyadagi ikki xil xatoga bitta mashq yetadi.
  List<Exercise> get exercises {
    final seen = <String>{};
    return [
      for (final warning in warnings)
        if (seen.add(warning.positionKey)) warning,
    ];
  }

  /// Ogohlantirishga qaramay qilingan yurishlar tartib raqami.
  final Set<int> insisted = {};

  /// Foydalanuvchi yuradigan pozitsiyalarda uning yutish ehtimoli.
  final Map<int, double> _chances = {};
  double? _chance;
  bool _declineTold = false;

  /// Shundan pasti "yomonlashdi", yuqorisi "kuchlar teng".
  static const _badChance = 40.0;
  static const _evenChance = 45.0;

  /// Sekin yomonlashish shuncha oxirgi navbat ichida qidiriladi.
  static const _recentTurns = 4;
  static const _visibleDecline = 12.0;

  int get ply => steps.length - 1;
  Position get position => steps.last.position;
  bool get isMyTurn => position.turn == side && end == null;

  /// Dvijokka beriladigan yurishlar: takrorlashni ham hisobga olsin.
  List<String> get moves => [for (final s in steps.skip(1)) s.move!.uci];
  String get initialFen => steps.first.position.fen;

  late CoachEnd? _end = _endOf(steps);
  CoachEnd? get end => _end;

  /// Mat qilgan tomon, durangda va tugamagan o'yinda `null`.
  Side? get winner => end == CoachEnd.checkmate ? position.turn.opposite : null;

  /// [move] ni hali o'ynamasdan, undan keyingi holat.
  ({GameStep step, CoachEnd? end}) preview(Move move) {
    final step = _step(move);
    return (step: step, end: _endOf([...steps, step]));
  }

  /// Foydalanuvchi yurishini baholaydi. [before] hozirgi pozitsiya natijasi,
  /// [after] yurishdan keyingisi. Yurish o'yinni tugatsa, [after] kerak emas.
  CoachVerdict judge(
    Move move, {
    required List<EngineLine> before,
    List<EngineLine>? after,
  }) {
    final (:step, :end) = preview(move);
    return CoachVerdict(
      ply: steps.length,
      previous: steps.last,
      current: step,
      before: before,
      after:
          finalLines(step.position) ??
          (end != null
              ? const [EngineLine(score: Score.cp(0), depth: 0, pv: [])]
              : after!),
      end: end,
      inBook: book.contains(bookKey(step.position)),
    );
  }

  /// Ogohlantirilgan yurish mashq uchun eslab qolinadi, bir marta.
  void remember(CoachVerdict verdict) {
    final CoachVerdict(:previous, :current) = verdict;
    final fen = previous.position.fen, move = current.move!;
    if (warnings.any((w) => w.fen == fen && w.playedMove == move)) return;
    warnings.add(
      Exercise(
        gameId: id,
        ply: warnings.length + 1,
        opponent: '',
        playedAt: createdAt,
        fen: fen,
        previousMove: previous.move,
        playedMove: move,
        before: verdict.before,
        after: verdict.after,
        opponentGlyph: null,
        recaptures:
            verdict.ply > 1 && previous.isCaptureAfter(steps[verdict.ply - 2]),
      ),
    );
  }

  /// Foydalanuvchi yurishini qabul qiladi.
  void accept(CoachVerdict verdict) {
    assert(verdict.ply == steps.length, 'Yurish boshqa pozitsiyaniki');
    final before = winPercent(verdict.before.first.score, side);
    _chances[ply] = before;
    if (before >= _evenChance) _declineTold = false;
    _chance = winPercent(verdict.after.first.score, side);
    if (verdict.isWarning) insisted.add(steps.length);
    _add(verdict.current);
  }

  /// Raqib yurishi yoki foydalanuvchining tekshirilmagan yurishi.
  void reply(Move move) => _add(_step(move));

  /// [ply] yurishdan keyingi pozitsiyaga qaytadi.
  void takeBack(int ply) {
    if (ply < startPly || ply >= this.ply) return;
    steps.length = ply + 1;
    _chances.removeWhere((p, _) => p >= ply);
    insisted.removeWhere((p) => p > ply);
    _chance = null;
    _end = _endOf(steps);
  }

  /// Foydalanuvchining oxirgi yurishidan oldingi joy. Bo'lmasa `null`.
  int? get lastTurn {
    for (var p = ply - 1; p >= startPly; p--) {
      if (steps[p].position.turn == side) return p;
    }
    return null;
  }

  /// Ahvol katta xatosiz, asta yomonlashgan bo'lsa, so'nggi yurishlardan eng
  /// ko'p yo'qotilgani qilingan joy. Uzoqqa qaytarilmaydi: o'yin boshiga
  /// qaytish o'rgatmaydi. Har pasayishda bir marta aytiladi, [tellDecline].
  int? get declinedFrom {
    final chance = _chance;
    if (_declineTold || !isMyTurn || chance == null || chance >= _badChance) {
      return null;
    }
    // Aytilganiga qaramay qilingan xato sekin yomonlashish emas.
    final insistedTo = insisted.fold(0, math.max);
    final plies = _chances.keys.where((p) => p >= insistedTo).toList()..sort();
    final recent = plies.skip(math.max(0, plies.length - _recentTurns));
    int? costliest;
    var most = 0.0, peak = chance;
    for (final ply in recent) {
      final was = _chances[ply]!;
      final next = plies.where((p) => p > ply).firstOrNull;
      final lost = was - (next == null ? chance : _chances[next]!);
      peak = math.max(peak, was);
      if (lost > most) {
        most = lost;
        costliest = ply;
      }
    }
    return peak - chance >= _visibleDecline ? costliest : null;
  }

  void tellDecline() => _declineTold = true;

  /// O'sha joyga qaytildi: yana yomonlashsa, yana aytiladi.
  void forgetDecline() => _declineTold = false;

  /// O'yin boshida har safar bir xil yurmasin: deyarli teng variantlardan
  /// bittasi tanlanadi. Keyin doim eng kuchlisi.
  Move? chooseReply(List<EngineLine> lines, math.Random random) {
    final best = lines.first.score.cp;
    final options = [
      for (final line in lines)
        if (line.pv.isNotEmpty)
          if (identical(line, lines.first) ||
              best != null &&
                  line.score.cp != null &&
                  (line.score.cp! - best).abs() <= _openingSpread)
            line,
    ];
    if (options.isEmpty) return null;
    final line = variesNow
        ? options[random.nextInt(options.length)]
        : options.first;
    return Move.parse(line.pv.first);
  }

  /// Hozir bir nechta variant so'rashga arziydimi.
  bool get variesNow => steps.length <= _openingPlies;

  static const _openingPlies = 8;
  static const _openingSpread = 25;

  /// Tugagan o'yin, boshqa o'yinlar kabi ochib ko'rish uchun.
  ChessGame toGame({required String username}) {
    final me = ChessPlayer(name: username);
    final computer = ChessPlayer(name: opponent);
    final standard = initialFen == Chess.initial.fen;
    return ChessGame(
      id: id,
      variant: standard ? 'standard' : 'fromPosition',
      speed: '',
      rated: false,
      status: switch (end) {
        CoachEnd.checkmate => 'mate',
        CoachEnd.stalemate => 'stalemate',
        null => 'started',
        _ => 'draw',
      },
      createdAt: createdAt,
      white: side == Side.white ? me : computer,
      black: side == Side.white ? computer : me,
      moves: [for (final step in steps.skip(1)) step.san!],
      winner: winner?.name,
      initialFen: standard ? null : initialFen,
      lastFen: position.fen,
      ownSide: side,
    );
  }

  Map<String, Object?> toJson() => {
    'version': _formatVersion,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'side': side.name,
    'fen': initialFen,
    'moves': moves.join(' '),
    'startPly': startPly,
    'insisted': insisted.toList(),
    'chances': {
      for (final MapEntry(:key, :value) in _chances.entries) '$key': value,
    },
    if (_declineTold) 'declineTold': true,
    'friend': ?friend?.key,
    if (!warns) 'warns': false,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  /// Tugamagan o'yin. Buzilgan yozuv uchun `null`.
  static CoachGame? tryParse(Object? json) {
    if (json case {
      'version': _formatVersion,
      'createdAt': final int createdAt,
      'side': final String side,
      'fen': final String fen,
      'moves': final String moves,
      'startPly': final int startPly,
      'insisted': final List<dynamic> insisted,
      'chances': final Map<String, dynamic> chances,
      'warnings': final List<dynamic> warnings,
    }) {
      try {
        final played = CoachGame(
          side: Side.values.byName(side),
          start: [
            GameStep(
              position: Position.setupPosition(Rule.chess, Setup.parseFen(fen)),
            ),
          ],
        );
        for (final uci in moves.split(' ').where((m) => m.isNotEmpty)) {
          final move = Move.parse(uci);
          if (move == null || !played.position.isLegal(move)) return null;
          played.reply(move);
        }
        if (startPly < 0 || startPly > played.ply) return null;
        final game = CoachGame(
          side: played.side,
          start: played.steps.sublist(0, startPly + 1),
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            createdAt,
            isUtc: true,
          ),
          friend: switch (json['friend']) {
            final String key => ChessProfile.fromKey(key),
            _ => null,
          },
          warns: json['warns'] != false,
        );
        played.steps.skip(startPly + 1).forEach(game._add);
        game
          ..insisted.addAll(insisted.whereType<int>())
          .._declineTold = json['declineTold'] == true
          ..warnings.addAll([for (final w in warnings) ?Exercise.tryParse(w)]);
        for (final MapEntry(:key, :value) in chances.entries) {
          if ((int.tryParse(key), value) case (final ply?, final num chance)) {
            game._chances[ply] = chance.toDouble();
          }
        }
        return game;
      } on Exception {
        return null;
      } on ArgumentError {
        return null;
      }
    }
    return null;
  }

  GameStep _step(Move move) {
    final played = position.normalizeMove(move);
    final (next, san) = position.makeSan(played);
    return GameStep(
      position: next,
      move: played,
      san: san,
      mover: position.turn,
    );
  }

  void _add(GameStep step) {
    steps.add(step);
    _end = _endOf(steps);
  }

  static CoachEnd? _endOf(List<GameStep> steps) {
    final position = steps.last.position;
    if (position.isCheckmate) return CoachEnd.checkmate;
    if (position.isStalemate) return CoachEnd.stalemate;
    if (position.isInsufficientMaterial) return CoachEnd.bareKings;
    if (position.halfmoves >= 100) return CoachEnd.fiftyMoves;
    final key = bookKey(position);
    final seen = steps.where((s) => bookKey(s.position) == key).length;
    return seen >= 3 ? CoachEnd.repetition : null;
  }
}
