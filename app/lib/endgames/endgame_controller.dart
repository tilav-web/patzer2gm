import 'dart:async';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/foundation.dart';

import '../engine_host.dart';
import '../openings/opening_lessons.dart';
import 'endgame_lessons.dart';

enum EndgamePhase {
  /// Asosiy g'oya.
  intro,

  /// Namuna yo'l bittalab ko'rsatiladi.
  study,

  /// Ko'p uchraydigan xato, mashqdan oldin.
  careful,

  /// Foydalanuvchi shu holatni dvijokka qarshi o'ynaydi.
  practice,
  finished,
}

enum PracticeState {
  /// Foydalanuvchi yurishi kutilmoqda.
  thinking,

  /// Dvijok yurishni tekshirmoqda yoki maslahat izlamoqda.
  checking,
  replying,

  /// Yurish natijani boy berdi va qaytarib olindi.
  wrong,

  /// Yutish kerak edi, lekin durang bo'lib qoldi.
  drawn,

  /// Dvijok ishlamadi.
  failed,
}

/// Dvijokka beriladigan vaqtlar.
class EndgameTimes {
  const EndgameTimes({
    this.check = const Duration(milliseconds: 400),
    this.recheck = const Duration(milliseconds: 1500),
    this.pause = const Duration(milliseconds: 500),
  });

  final Duration check;

  /// Baho chegarada bo'lsa, uzoqroq qaraladi.
  final Duration recheck;

  /// Foydalanuvchi o'z yurishini doskada ko'rib ulgursin.
  final Duration pause;
}

/// Bitta endshpil darsi: namuna va dvijokka qarshi mashq. Mashqda darsdagi
/// yurish shart emas, natijani saqlaydigan har qanday yurish to'g'ri.
class EndgameController extends ChangeNotifier {
  EndgameController(
    this.lesson, {
    required this.engines,
    this.times = const EndgameTimes(),
  }) : steps = lesson.steps;

  /// Bu holatlarda yutuq 400 dan yuqori, durang 0 atrofida baholanadi.
  static const _decisive = 200;
  static const _sure = 350;
  static const _surelyLost = 100;

  /// Durangni saqlashda shuncha yurish chidash yetarli.
  static const holdMoves = 12;

  final EndgameLesson lesson;
  final EngineHost engines;
  final EndgameTimes times;
  final List<OpeningStep> steps;

  ChessEngine? _engine;

  /// Dvijok bir vaqtda bitta pozitsiyani hisoblaydi, qolgani navbat kutadi.
  Future<void> _queue = Future.value();

  /// Mashq qayta boshlansa yoki yopilsa, eski javoblar tashlab yuboriladi.
  int _run = 0;
  bool _disposed = false;

  var _phase = EndgamePhase.intro;
  EndgamePhase get phase => _phase;

  int _index = 0;
  int get index => _index;
  OpeningStep get step => steps[_index];
  bool get isOwnStep => step.before.turn == lesson.side;

  /// Ko'rsatilayotgan yurish izohining tartibi: izoh faqat o'z yurishida.
  int get textIndex => _index ~/ 2;

  var _state = PracticeState.thinking;
  PracticeState get state => _state;

  late Position _position = lesson.start;
  Position get position => _position;
  Move? _last;

  /// Tekshirilayotgan yurish.
  Move? _tried;
  Move? get tried => _tried;
  final _moves = <String>[];
  final _seen = <String, int>{};

  /// Mashqda qilingan o'z yurishlari.
  int _played = 0;
  int get played => _played;

  Move? _hint;
  Move? get hint => _hint;

  bool get isMyTurn =>
      _phase == EndgamePhase.practice &&
      (_state == PracticeState.thinking || _state == PracticeState.wrong);

  /// Doskadagi holat va unga olib kelgan yurish.
  (Position, Move?) get board => switch (_phase) {
    EndgamePhase.intro => (lesson.start, null),
    EndgamePhase.study => (step.after, step.move),
    EndgamePhase.careful => (steps.last.after, steps.last.move),
    EndgamePhase.practice || EndgamePhase.finished => switch (_tried) {
      final move? when _state != PracticeState.wrong => (
        _position.playUnchecked(move),
        move,
      ),
      _ => (_position, _last),
    },
  };

  void next() {
    switch (_phase) {
      case EndgamePhase.intro:
        _phase = EndgamePhase.study;
        _index = 0;
      case EndgamePhase.study when _index + 1 < steps.length:
        _index++;
      case EndgamePhase.study:
        _phase = EndgamePhase.careful;
      case EndgamePhase.careful || EndgamePhase.finished:
        startPractice();
        return;
      case EndgamePhase.practice:
        return;
    }
    notifyListeners();
  }

  void back() {
    switch (_phase) {
      case EndgamePhase.study when _index > 0:
        _index--;
      case EndgamePhase.study:
        _phase = EndgamePhase.intro;
      case EndgamePhase.careful:
        _phase = EndgamePhase.study;
        _index = steps.length - 1;
      case EndgamePhase.practice || EndgamePhase.finished:
        _run++;
        _engine?.stop();
        _phase = EndgamePhase.study;
        _index = 0;
      case EndgamePhase.intro:
        return;
    }
    notifyListeners();
  }

  void startPractice() {
    _run++;
    _engine?.stop();
    _phase = EndgamePhase.practice;
    _state = PracticeState.thinking;
    _position = lesson.start;
    _last = null;
    _tried = null;
    _hint = null;
    _moves.clear();
    _seen
      ..clear()
      ..[_key(_position)] = 1;
    _played = 0;
    notifyListeners();
  }

  /// Dvijok ishlamay qolgan joydan davom etadi.
  void retry() {
    if (_state == PracticeState.failed) _set(PracticeState.thinking);
  }

  Future<void> play(Move move) async {
    if (!isMyTurn) return;
    final own = _position.normalizeMove(move);
    if (!_position.isLegal(own)) return;
    _tried = own;
    _hint = null;
    final next = _position.playUnchecked(own);
    if (next.isCheckmate) return _finish(next, own);
    if (_isDraw(next)) {
      if (lesson.goal == EndgameGoal.draw) return _finish(next, own);
      // Pat yoki uchinchi takror: yutuq qo'ldan ketdi.
      _set(PracticeState.wrong);
      return;
    }
    _set(PracticeState.checking);
    await _guard((isStale) async {
      final pause = Future<void>.delayed(times.pause);
      final line = await _check(next, own);
      if (isStale()) return;
      if (!_holds(line.score)) {
        _set(PracticeState.wrong);
        return;
      }
      final reply = line.pv.isEmpty ? null : Move.parse(line.pv.first);
      if (reply == null || !next.isLegal(reply)) {
        throw const EngineException("Javob yo'q");
      }
      _commit(next, own);
      _played++;
      _set(PracticeState.replying);
      await pause;
      if (isStale()) return;
      _reply(next.normalizeMove(reply));
    });
  }

  Future<void> askHint() async {
    if (!isMyTurn || _hint != null) return;
    _tried = null;
    _set(PracticeState.checking);
    await _guard((isStale) async {
      final line = await _analyse(const [], _position.turn, times.check);
      if (isStale()) return;
      final move = line.pv.isEmpty ? null : Move.parse(line.pv.first);
      if (move == null || !_position.isLegal(move)) {
        throw const EngineException("Javob yo'q");
      }
      _hint = _position.normalizeMove(move);
      _set(PracticeState.thinking);
    });
  }

  void _reply(Move move) {
    _commit(_position.playUnchecked(move), move);
    final achieved = switch (lesson.goal) {
      EndgameGoal.mate => false,
      EndgameGoal.win => _isWon,
      EndgameGoal.draw => _isDraw(_position) || _played >= holdMoves,
    };
    if (achieved) {
      _phase = EndgamePhase.finished;
      notifyListeners();
    } else {
      _set(_isDraw(_position) ? PracticeState.drawn : PracticeState.thinking);
    }
  }

  /// Raqib javobidan keyin ham yangi farzin turibdi yoki raqib shohi yolg'iz.
  bool get _isWon {
    final own = _position.board.bySide(lesson.side);
    final queens = _position.board.queens.intersect(own);
    final before = lesson.start.board.queens.intersect(
      lesson.start.board.bySide(lesson.side),
    );
    if (queens.size > before.size) return true;
    final heavy = queens.union(_position.board.rooks.intersect(own));
    return heavy.isNotEmpty &&
        _position.board.bySide(lesson.side.opposite).size == 1;
  }

  void _commit(Position next, Move move) {
    _position = next;
    _last = move;
    _tried = null;
    _moves.add(move.uci);
    _seen.update(_key(next), (n) => n + 1, ifAbsent: () => 1);
  }

  void _finish(Position next, Move move) {
    _commit(next, move);
    _played++;
    _phase = EndgamePhase.finished;
    notifyListeners();
  }

  /// Takrorni aniqlash uchun: yurish hisobchilarisiz.
  static String _key(Position position) =>
      position.fen.split(' ').take(4).join(' ');

  /// [next] hali [_seen] ga yozilmagan bo'lsa, u bilan birga sanaladi.
  bool _isDraw(Position next) =>
      next.isStalemate ||
      next.isInsufficientMaterial ||
      next.halfmoves >= 100 ||
      (_seen[_key(next)] ?? 0) + (identical(next, _position) ? 0 : 1) >= 3;

  int _own(Score score) =>
      lesson.side == Side.white ? score.cappedCp : -score.cappedCp;

  bool _holds(Score score) => lesson.goal == EndgameGoal.draw
      ? _own(score) > -_decisive
      : _own(score) > _decisive;

  Future<EngineLine> _check(Position next, Move move) async {
    final line = await _analyse([move], next.turn, times.check);
    final value = _own(line.score).abs();
    return value > _surelyLost && value < _sure
        ? _analyse([move], next.turn, times.recheck)
        : line;
  }

  Future<EngineLine> _analyse(List<Move> extra, Side turn, Duration time) {
    final run = _run;
    final moves = [..._moves, for (final move in extra) move.uci];
    final result = _queue.then((_) => _ask(run, moves, turn, time));
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<EngineLine> _ask(
    int run,
    List<String> moves,
    Side turn,
    Duration time,
  ) async {
    final engine = _engine ??= await engines.open();
    if (engine == null) throw const EngineException("Dvijok yo'q");
    // Dvijok ochilguncha ekran yopilgan bo'lishi mumkin.
    if (_disposed) {
      _engine = null;
      await engine.dispose();
    }
    if (_disposed || run != _run) throw const EngineException('Eskirdi');
    final lines = await engine.analyse(
      initialFen: lesson.fen,
      moves: moves,
      turn: turn,
      moveTime: time,
      multiPv: 1,
    );
    if (lines.isEmpty) throw const EngineException("Javob yo'q");
    return lines.first;
  }

  /// [work] xato bersa, dvijok yopiladi va keyingi yurishda qayta ochiladi.
  Future<void> _guard(
    Future<void> Function(bool Function() isStale) work,
  ) async {
    final run = _run;
    bool isStale() => _disposed || run != _run;
    try {
      await work(isStale);
    } on Exception {
      if (isStale()) return;
      final engine = _engine;
      _engine = null;
      engine?.dispose().ignore();
      _tried = null;
      _set(PracticeState.failed);
    }
  }

  void _set(PracticeState state) {
    _state = state;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _engine?.dispose().ignore();
    _engine = null;
    super.dispose();
  }
}
