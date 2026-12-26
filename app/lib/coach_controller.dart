import 'dart:async';
import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/foundation.dart';

import 'app_services.dart';

enum CoachPhase {
  /// Foydalanuvchi yurishi kutilmoqda.
  thinking,

  /// Kompyuter foydalanuvchi yurishini tekshirmoqda yoki o'zi o'ylamoqda.
  checking,

  /// Yurish xato: kompyuter nima qilishini aytdi va javobni kutmoqda.
  warned,

  /// Ahvol asta yomonlashdi: teng joyga qaytish taklif qilindi.
  declined,

  /// Yurish qabul qilindi, kompyuter javob yuradi.
  replying,

  /// O'yin tugadi.
  over,

  /// Dvijok ishlamadi.
  failed,
}

/// Dvijokka beriladigan vaqtlar.
class CoachTimes {
  const CoachTimes({
    required this.ponder,
    required this.reply,
    this.minPonder = const Duration(milliseconds: 700),
    this.pause = const Duration(milliseconds: 450),
  });

  /// Telefon qizib ketmasin: foydalanuvchi o'ylayotganda dvijok tez to'xtaydi.
  factory CoachTimes.ofDevice() => switch (defaultTargetPlatform) {
    TargetPlatform.windows => const CoachTimes(
      ponder: Duration(seconds: 10),
      reply: Duration(milliseconds: 1500),
    ),
    _ => const CoachTimes(
      ponder: Duration(seconds: 2),
      reply: Duration(seconds: 1),
    ),
  };

  /// Foydalanuvchi o'ylayotganda uning pozitsiyasiga ko'pi bilan shuncha.
  final Duration ponder;

  /// Undan kami ishonchsiz: tez yurilsa ham shuncha kutiladi.
  final Duration minPonder;

  /// Yurishni tekshirish, javob ham shundan olinadi.
  final Duration reply;

  /// Foydalanuvchi o'z yurishini doskada ko'rib ulgursin.
  final Duration pause;
}

/// Ustoz bilan o'yin: dvijokni boshqaradi, qoidalar [CoachGame] da.
class CoachController extends ChangeNotifier {
  CoachController({
    required this.services,
    required this.game,
    CoachTimes? times,
    math.Random? random,
  }) : _times = times ?? CoachTimes.ofDevice(),
       _random = random ?? math.Random() {
    _continue();
  }

  /// Chegaradagi xulosa shuncha marta uzoqroq tekshiriladi.
  static const _recheck = 3;

  final AppServices services;
  final CoachGame game;
  final CoachTimes _times;
  final math.Random _random;

  ChessEngine? _engine;

  /// Dvijok bir vaqtda bitta pozitsiyani hisoblaydi, qolgani navbat kutadi.
  Future<void> _queue = Future.value();

  /// Pozitsiya o'zgarsa, eskisiga tegishli javoblar tashlab yuboriladi.
  int _turn = 0;
  bool _disposed = false;

  CoachPhase _phase = CoachPhase.checking;
  Future<List<EngineLine>>? _before;
  final _pondered = Stopwatch();
  List<EngineLine>? _known;
  Move? _played;

  /// Shu navbatda tekshirilgan yurishlar: qayta yurilsa yana kutilmaydi.
  final _checked = <Move, CoachVerdict>{};
  CoachVerdict? _verdict;
  CoachVerdict? _rejected;
  int _help = 0;
  bool _why = false;
  int? _even;
  CoachVerdict? _praised;

  CoachPhase get phase => _phase;

  /// Ogohlantirilgan, hali hal qilinmagan yurish.
  CoachVerdict? get verdict => _verdict;

  /// Shu navbatda qaytarib olingan xato yurish: qayta o'ylashda eslatiladi.
  CoachVerdict? get rejected => _rejected;

  /// Yordam pog'onasi: 0 yo'q, 1 qaysi dona, 2 to'liq yurish.
  int get help => _known == null ? 0 : _help;
  bool get isHelpComing => _help > 0 && _known == null;

  /// Tavsiya etilgan yurish, yordam so'ralgandagina.
  Move? get advice {
    if (help == 0) return null;
    final pv = _known!.first.pv;
    final move = pv.isEmpty ? null : Move.parse(pv.first);
    return move == null ? null : game.position.normalizeMove(move);
  }

  /// Doskadagi pozitsiya va unga olib kelgan yurish.
  GameStep get board => switch (_played) {
    final move? => game.preview(move).step,
    null => game.steps.last,
  };

  /// Kompyuterning oxirgi yurishi va undan oldingi pozitsiya.
  (Position, Move)? get lastReply {
    final steps = game.steps;
    if (game.ply == game.startPly || steps.last.mover == game.side) return null;
    return (steps[steps.length - 2].position, steps.last.move!);
  }

  /// Foydalanuvchi oxirgi yurishining sababini so'radimi.
  bool get showsWhy => _why && lastReply != null;

  /// Kompyuterning oxirgi yurishi nega qilindi.
  List<MoveIdea> get replyIdeas {
    final (before, move) = lastReply!;
    final steps = game.steps;
    final opponent = steps.length > 2 ? steps[steps.length - 2] : null;
    return findIdeas(
      before,
      move,
      recaptures: opponent?.isCaptureAfter(steps[steps.length - 3]) ?? false,
    );
  }

  /// Foydalanuvchining oxirgi yurishi maqtovga loyiq bo'lsa.
  CoachVerdict? get praised => _praised;

  /// [CoachPhase.declined]: kuchlar teng bo'lgan yurish raqami.
  int get evenMove => game.steps[_even!].position.fullmoves;

  bool get canTakeBack =>
      game.lastTurn != null &&
      (_phase == CoachPhase.thinking || _phase == CoachPhase.over);

  void _set(CoachPhase phase) {
    _phase = phase;
    notifyListeners();
  }

  /// Hozirgi pozitsiyadan davom etadi: kim yurishiga qarab.
  void _continue() {
    _turn++;
    _played = null;
    _verdict = null;
    _rejected = null;
    _checked.clear();
    _known = null;
    _before = null;
    _help = 0;
    _why = false;
    _save();
    if (game.end != null) {
      _set(CoachPhase.over);
    } else if (game.isMyTurn) {
      _ponder();
      _even = game.declinedFrom;
      if (_even != null) game.tellDecline();
      _set(_even == null ? CoachPhase.thinking : CoachPhase.declined);
    } else {
      _set(CoachPhase.checking);
      unawaited(_guard(_open));
    }
  }

  /// Ilova yopilsa ham o'yin shu joydan davom etadi. Ekran chizilayotganda
  /// ombor xabar bermasin, shuning uchun biroz keyin.
  void _save() =>
      scheduleMicrotask(() => unawaited(services.store.saveCoachGame(game)));

  /// Kompyuter foydalanuvchidan oldin yuradi.
  Future<void> _open(bool Function() isStale) async {
    final lines = await _analyse(
      [],
      time: _times.reply,
      multiPv: game.variesNow ? 4 : 1,
    );
    if (isStale()) return;
    _reply(game.chooseReply(lines, _random));
  }

  /// Foydalanuvchi o'ylayotganda uning pozitsiyasi oldindan hisoblanadi.
  void _ponder() {
    final turn = _turn;
    _pondered
      ..reset()
      ..stop();
    final before = _before = _analyse(
      [],
      time: _times.ponder,
      multiPv: 2,
      onStart: _pondered.start,
    );
    before.then(
      (lines) {
        _pondered.stop();
        if (_disposed || turn != _turn) return;
        _known = lines;
        if (_help > 0) notifyListeners();
      },
      onError: (_) {
        // Yurishdan keyin yana so'raladi, xato o'shanda ko'rsatiladi.
        if (turn == _turn) _before = null;
      },
    );
  }

  Future<List<EngineLine>> _position() async {
    if (_known case final lines?) return lines;
    if (_before == null) _ponder();
    final before = _before!;
    // Dvijok hali ochilayotgan bo'lsa, vaqt u ishga tushgach sanaladi.
    while (_known == null && _pondered.elapsed < _times.minPonder) {
      final done = await Future.any([
        before.then((_) => true),
        Future<bool>.delayed(const Duration(milliseconds: 50), () => false),
      ]);
      if (done) return before;
    }
    _engine?.stop();
    return before;
  }

  Future<void> play(Move move) async {
    if (_phase != CoachPhase.thinking) return;
    _played = game.position.normalizeMove(move);
    _set(CoachPhase.checking);
    await _guard(_check);
  }

  Future<void> _check(bool Function() isStale) async {
    final move = _played!;
    if (_checked[move] case final known?) return _decide(known);
    var before = await _position();
    if (isStale()) return;
    final preview = game.preview(move);
    List<EngineLine>? after;
    if (preview.end == null) {
      after = await _analyse(
        [move],
        time: _times.reply,
        multiPv: game.variesNow ? 3 : 1,
      );
      if (isStale()) return;
    }
    var verdict = game.judge(move, before: before, after: after);
    if (verdict.isBorderline) {
      final longer = _times.reply * _recheck;
      if (_pondered.elapsed < longer) {
        before = await _analyse([], time: longer, multiPv: 2);
        if (isStale()) return;
        _known = before;
      }
      after = await _analyse([move], time: longer, multiPv: 1);
      if (isStale()) return;
      verdict = game.judge(move, before: before, after: after);
    }
    _checked[move] = verdict;
    await _decide(verdict);
  }

  Future<void> _decide(CoachVerdict verdict) async {
    if (verdict.isWarning) {
      game.remember(verdict);
      unawaited(services.store.saveExercises(game.id, game.exercises));
      _save();
      _verdict = verdict;
      _set(CoachPhase.warned);
    } else {
      await _accept(verdict);
    }
  }

  Future<void> _accept(CoachVerdict verdict, {bool asTold = false}) async {
    final turn = _turn;
    // O'yin boshida har xil yuradi, lekin aytganini doim aynan bajaradi.
    final reply = asTold
        ? verdict.review.replyMove
        : verdict.end == null
        ? game.chooseReply(verdict.after, _random)
        : null;
    game.accept(verdict);
    _praised = switch (verdict.review.glyph) {
      MoveGlyph.brilliant || MoveGlyph.great => verdict,
      _ => null,
    };
    _played = null;
    _verdict = null;
    if (game.end != null) {
      _continue();
      return;
    }
    _set(CoachPhase.replying);
    await Future<void>.delayed(_times.pause);
    if (_disposed || turn != _turn) return;
    _reply(reply);
  }

  void _reply(Move? move) {
    if (move == null || !game.position.isLegal(move)) {
      _set(CoachPhase.failed);
      return;
    }
    game.reply(move);
    _continue();
  }

  /// Ogohlantirilgan yurishni qaytarib oladi.
  void rethink() {
    if (_phase != CoachPhase.warned) return;
    _rejected = _verdict;
    _played = null;
    _verdict = null;
    _set(CoachPhase.thinking);
  }

  /// Ogohlantirishga qaramay yuradi: kompyuter aytganini qiladi.
  Future<void> insist() async {
    final verdict = _verdict;
    if (_phase != CoachPhase.warned || verdict == null) return;
    await _accept(verdict, asTold: true);
  }

  /// Avval qaysi dona, yana so'ralsa to'liq yurish.
  Future<void> askHelp() async {
    if (_phase == CoachPhase.warned) rethink();
    if (_phase != CoachPhase.thinking || _help >= 2) return;
    _help++;
    notifyListeners();
    if (_known != null) return;
    await _guard((isStale) async {
      final lines = await _position();
      if (isStale()) return;
      _known = lines;
      notifyListeners();
    });
  }

  void askWhy() {
    _why = !_why;
    notifyListeners();
  }

  /// Teng joyga qaytmay, shu ahvolda davom etadi.
  void playOn() {
    if (_phase == CoachPhase.declined) _set(CoachPhase.thinking);
  }

  void returnToEven() {
    if (_phase == CoachPhase.declined) returnTo(_even!);
  }

  void takeBack() {
    final ply = game.lastTurn;
    if (!canTakeBack || ply == null) return;
    returnTo(ply);
  }

  /// [ply] yurishdan keyingi joyga qaytadi.
  void returnTo(int ply) {
    game.takeBack(ply);
    _praised = null;
    _continue();
    _engine?.stop();
  }

  /// Dvijok ishlamay qolgan joydan davom etadi.
  void retry() {
    if (_phase != CoachPhase.failed) return;
    _continue();
  }

  /// [work] xato bersa, dvijok yopiladi va [retry] uni qaytadan ochadi.
  Future<void> _guard(
    Future<void> Function(bool Function() isStale) work,
  ) async {
    final turn = _turn;
    bool isStale() => _disposed || turn != _turn;
    try {
      await work(isStale);
    } on _Outdated {
      // Pozitsiya almashdi yoki ekran yopildi.
    } on Exception {
      final engine = _engine;
      _engine = null;
      unawaited(engine?.dispose());
      if (isStale()) return;
      _turn++;
      _set(CoachPhase.failed);
    }
  }

  Future<List<EngineLine>> _analyse(
    List<Move> extra, {
    required Duration time,
    required int multiPv,
    VoidCallback? onStart,
  }) {
    final turn = _turn;
    final moves = [...game.moves, for (final move in extra) move.uci];
    final toMove = extra.isEmpty
        ? game.position.turn
        : game.position.turn.opposite;
    final done = Completer<List<EngineLine>>();
    _queue = _queue.then((_) async {
      try {
        if (_disposed || turn != _turn) throw const _Outdated();
        final engine = _engine ??= await services.engines.open();
        if (engine == null) throw const EngineException("Dvijok yo'q");
        if (_disposed) {
          await engine.dispose();
          throw const _Outdated();
        }
        if (turn != _turn) throw const _Outdated();
        onStart?.call();
        done.complete(
          await engine.analyse(
            initialFen: game.initialFen,
            moves: moves,
            turn: toMove,
            moveTime: time,
            multiPv: multiPv,
          ),
        );
      } on Exception catch (e, stack) {
        done.completeError(e, stack);
      }
    });
    return done.future;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_engine?.dispose());
    super.dispose();
  }
}

/// Pozitsiya almashdi, natija endi kerak emas.
class _Outdated implements Exception {
  const _Outdated();
}
