import 'dart:async';
import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'game_analysis.dart';
import 'remote/telemetry.dart';

/// Oldin tahlil qilingan, lekin hali mashqqa aylantirilmagan o'yinlardan
/// mashq yasaydi. Yurishlar saytdan olinadi: tahlilda ular yo'q. PGN'dan
/// qo'shilgan o'yin esa qurilmada to'liq turadi.
Future<void> prepareTraining(AppServices services) async {
  final store = services.store;
  final user = store.user;
  if (user == null) return;
  await store.loadTraining();
  final ids = await store.gamesWithoutTraining();
  if (ids.isEmpty) return;
  Future<void> prepare(List<ChessGame> games) async {
    for (final game in games) {
      if (store.user != user) return;
      final saved = await store.analysis(game.id);
      final steps = replayGame(game);
      final analysis = GameAnalyzer(steps: steps, saved: saved).current;
      await saveMistakes(
        store,
        game: game,
        side: game.sideOf(user.username),
        steps: steps,
        analysis: analysis,
      );
    }
  }

  final imported = ids.where(ChessGame.isImportedId).toSet();
  final played = [
    for (final id in ids)
      if (!imported.contains(id)) id,
  ];
  await prepare([
    for (final game in store.imported)
      if (imported.contains(game.id)) game,
  ]);
  if (played.isEmpty) return;
  try {
    await prepare(await services.clientOf(user.site).gamesByIds(played));
  } on Exception {
    // Internet yo'q: keyingi ochilishda yana urinib ko'riladi.
  }
}

enum TrainingPhase {
  /// Yurish kutilmoqda.
  solving,

  /// Dvijok foydalanuvchi yurishini tekshirmoqda.
  checking,

  /// Dvijok javob bermadi: yurish yaxshi-yomonligi noma'lum.
  unchecked,

  /// Yurish to'g'ri, raqib javob beradi va mashq davom etadi.
  replying,

  /// Yurish yaxshi emas, qayta urinish mumkin.
  wrong,

  /// Topildi yoki javob ko'rsatildi.
  solved,
  finished,
}

/// Bitta mashg'ulot: mashqlar ketma-ketligi va joriy mashq holati.
class TrainingController extends ChangeNotifier {
  TrainingController({
    required this.services,
    required List<Exercise> exercises,
  }) : _queue = List.of(exercises),
       _total = exercises.length {
    if (_queue.isEmpty) {
      _phase = TrainingPhase.finished;
    } else {
      // Birinchi yurishgacha tayyor bo'lsin.
      _engine = _openEngine();
    }
  }

  /// Bir mashg'ulotdagi mashqlar soni.
  static const sessionSize = 10;
  static const _checkTime = Duration(milliseconds: 700);
  static const _lineDelay = Duration(milliseconds: 900);
  static const _linePlies = 5;
  static const _replyDelay = Duration(milliseconds: 900);

  final AppServices services;

  /// Topilmagan mashqlar oxiriga yana bir marta qo'shiladi.
  final List<Exercise> _queue;

  /// Takrorlashlarsiz.
  int get total => _total;
  int _total;
  Future<ChessEngine?> _engine = Future.value();
  int _index = 0;
  int _step = 0;
  TrainingPhase _phase = TrainingPhase.solving;
  bool _hint = false;
  bool _revealed = false;
  bool _helped = false;

  /// Yurish tekshirilmay javob ochildi: natija o'zgarmaydi.
  bool _unverified = false;

  /// Joriy mashq [foundFirst] ga qo'shilgan.
  bool _counted = false;
  int _foundFirst = 0;
  Move? _guess;
  MoveReview? _verdict;
  List<({Position position, Move? move})>? _line;
  int _linePly = 0;
  Timer? _lineTimer;
  Timer? _replyTimer;
  bool _disposed = false;

  Exercise get exercise => _queue[_index];
  TrainingPhase get phase => _phase;

  /// Yechimning nechanchi yurishi topilyapti, 0 dan boshlab.
  int get step => _step;
  Position get position => exercise.positionAt(_step);
  Move get bestMove => exercise.moveAt(_step);

  /// Foydalanuvchi shu pozitsiyada nechta o'yinda adashgan.
  int get mistakeCount => services.store.gamesWithMistake(exercise);

  /// Yuradigan dona belgilanganmi.
  bool get showsHint => _hint && _phase == TrainingPhase.solving;

  /// Javobni foydalanuvchi topmadi, unga ko'rsatildi.
  bool get isRevealed => _revealed;

  /// Oldin topilmagan mashq shu mashg'ulotda qaytdi.
  bool get isRepeat => _index >= total;
  int get number => _index + 1;
  int get count => _queue.length;

  /// Birinchi urinishda, yordamsiz topilganlar.
  int get foundFirst => _foundFirst;
  Move? get guess => _guess;

  /// Noto'g'ri yurish bahosi.
  MoveReview? get verdict => _verdict;

  /// Eng yaxshisi emas, lekin yaxshi yurish topildi.
  bool get foundOther =>
      _phase == TrainingPhase.solved &&
      !_revealed &&
      _guess != bestMove &&
      !isMate;

  /// Topilgan yurish mat.
  bool get isMate =>
      _guess != null && position.playUnchecked(_guess!).isCheckmate;
  bool get isPlayingLine => _lineTimer?.isActive ?? false;

  /// Doskadagi pozitsiya va unga olib kelgan yurish.
  ({Position position, Move? move}) get board {
    if (_line case final line?) return line[_linePly];
    final guess = _guess;
    return guess == null
        ? (position: position, move: exercise.previousAt(_step))
        : (position: position.playUnchecked(guess), move: guess);
  }

  Future<ChessEngine?> _openEngine() async {
    try {
      final engine = await services.engines.open();
      if (_disposed) {
        await engine?.dispose();
        return null;
      }
      return engine;
    } on Exception {
      return null;
    }
  }

  Future<void> play(Move move) async {
    if (_phase != TrainingPhase.solving) return;
    final current = exercise;
    final guess = position.normalizeMove(move);
    _guess = guess;
    final known = current.check(guess, step: _step);
    if (known != null) {
      known ? _accept() : _fail(current.review);
      return;
    }
    _phase = TrainingPhase.checking;
    notifyListeners();
    final verdict = await _judge(current, guess);
    if (_disposed || _phase != TrainingPhase.checking) return;
    if (verdict == null) {
      _phase = TrainingPhase.unchecked;
      notifyListeners();
    } else {
      verdict.glyph.isError ? _fail(verdict) : _solve();
    }
  }

  /// To'g'ri yurish. Yechimning davomi bo'lsa, raqib o'zi javob beradi.
  void _accept() {
    if (_guess != bestMove || _step == exercise.steps - 1) {
      _solve();
      return;
    }
    _phase = TrainingPhase.replying;
    notifyListeners();
    _replyTimer = Timer(_replyDelay, () {
      _step++;
      _guess = null;
      _verdict = null;
      _hint = false;
      _phase = TrainingPhase.solving;
      notifyListeners();
    });
  }

  Future<MoveReview?> _judge(Exercise exercise, Move guess) async {
    final step = _step;
    final position = exercise.positionAt(step).playUnchecked(guess);
    if (finalLines(position) case final lines?) {
      return exercise.judge(guess, lines, step: step);
    }
    // Oldingi urinishda ishlamagan dvijok qaytadan ochiladi.
    final engine = await _engine ?? await (_engine = _openEngine());
    if (engine == null) return null;
    try {
      final lines = await engine.analyse(
        initialFen: exercise.fen,
        moves: [
          for (final move in exercise.solution.take(2 * step)) move.uci,
          guess.uci,
        ],
        turn: position.turn,
        moveTime: _checkTime,
      );
      if (lines.isNotEmpty) return exercise.judge(guess, lines, step: step);
    } on Exception {
      // Pastda yopiladi.
    }
    if (!_disposed) _engine = Future.value();
    unawaited(engine.dispose());
    return null;
  }

  void _fail(MoveReview verdict) {
    _helped = true;
    _verdict = verdict;
    _phase = TrainingPhase.wrong;
    notifyListeners();
  }

  void _solve() {
    _phase = TrainingPhase.solved;
    final clean = !_helped;
    services.telemetry.add(
      TelemetryEvent.exerciseSolved,
      detail: clean ? 'clean' : 'helped',
    );
    if (!isRepeat && !_unverified) {
      if (clean) _foundFirst++;
      _counted = clean;
      if (!clean) _queue.add(exercise);
      final now = DateTime.now();
      // Muddatidan oldin takrorlash jadvalni tezlashtirmaydi.
      if (!clean || exercise.isDue(now)) {
        unawaited(
          services.store.saveExercise(exercise.solved(clean: clean, now: now)),
        );
      }
    }
    notifyListeners();
  }

  void retry() {
    if (_phase != TrainingPhase.wrong && _phase != TrainingPhase.unchecked) {
      return;
    }
    _guess = null;
    _verdict = null;
    _phase = TrainingPhase.solving;
    notifyListeners();
  }

  void showHint() {
    if (_phase != TrainingPhase.solving) return;
    _hint = true;
    _helped = true;
    notifyListeners();
  }

  void reveal() {
    switch (_phase) {
      case TrainingPhase.unchecked:
        _unverified = !_helped;
      case TrainingPhase.solving || TrainingPhase.wrong:
        break;
      default:
        return;
    }
    _helped = true;
    _revealed = true;
    _verdict = null;
    _guess = bestMove;
    _solve();
  }

  /// Eng yaxshi yurish va uning davomini doskada o'ynab ko'rsatadi.
  void showLine() {
    if (_phase != TrainingPhase.solved) return;
    var position = exercise.position;
    final line = <({Position position, Move? move})>[
      (position: position, move: exercise.previousMove),
    ];
    for (final uci in exercise.before.first.pv.take(
      math.max(_linePlies, exercise.solution.length),
    )) {
      final move = Move.parse(uci);
      if (move == null || !position.isLegal(move)) break;
      position = position.playUnchecked(move);
      line.add((position: position, move: move));
    }
    _line = line;
    _linePly = 0;
    _lineTimer?.cancel();
    _lineTimer = Timer.periodic(_lineDelay, (timer) {
      _linePly++;
      if (_linePly >= line.length - 1) timer.cancel();
      notifyListeners();
    });
    notifyListeners();
  }

  void next() {
    if (_phase != TrainingPhase.solved) return;
    _open(_index + 1);
  }

  void _open(int index) {
    _lineTimer?.cancel();
    _replyTimer?.cancel();
    _line = null;
    _guess = null;
    _verdict = null;
    _hint = _revealed = _helped = _unverified = _counted = false;
    _step = 0;
    if (index < _queue.length) {
      _index = index;
      _phase = TrainingPhase.solving;
    } else {
      _phase = TrainingPhase.finished;
    }
    notifyListeners();
  }

  /// Joriy mashqni butunlay olib tashlaydi va keyingisiga o'tadi.
  void remove() {
    if (_phase == TrainingPhase.finished) return;
    final removed = exercise;
    if (!isRepeat) {
      _total--;
      if (_counted) _foundFirst--;
    }
    _queue.removeAt(_index);
    // Shu mashg'ulot oxiriga qo'shilgan takrori ham.
    for (var i = _queue.length - 1; i >= _index; i--) {
      if (_queue[i].id == removed.id) _queue.removeAt(i);
    }
    unawaited(services.store.hideExercise(removed));
    _open(_index);
  }

  @override
  void dispose() {
    _disposed = true;
    _lineTimer?.cancel();
    _replyTimer?.cancel();
    unawaited(_engine.then((engine) => engine?.dispose()));
    super.dispose();
  }
}
