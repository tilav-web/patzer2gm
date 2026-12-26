import 'dart:async';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';

/// Oldin tahlil qilingan, lekin hali mashqqa aylantirilmagan o'yinlardan
/// mashq yasaydi. Yurishlar Lichess'dan olinadi: tahlilda ular yo'q.
Future<void> prepareTraining(AppServices services) async {
  final store = services.store;
  final user = store.user;
  if (user == null) return;
  await store.loadTraining();
  final ids = await store.gamesWithoutTraining();
  if (ids.isEmpty) return;
  try {
    final games = await services.client.gamesByIds(
      ids.take(LichessClient.maxIds).toList(),
    );
    for (final game in games) {
      if (store.user != user) return;
      final saved = await store.analysis(game.id);
      final steps = replayGame(game);
      final analysis = GameAnalyzer(steps: steps, saved: saved).current;
      if (analysis.summary == null) continue;
      await store.saveExercises(
        game.id,
        findExercises(
          game: game,
          side: game.sideOf(user.id),
          steps: steps,
          analysis: analysis,
        ),
      );
    }
  } on Exception {
    // Internet yo'q: keyingi ochilishda yana urinib ko'riladi.
  }
}

enum TrainingPhase {
  /// Yurish kutilmoqda.
  solving,

  /// Dvijok foydalanuvchi yurishini tekshirmoqda.
  checking,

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
       total = exercises.length {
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

  final AppServices services;

  /// Topilmagan mashqlar oxiriga yana bir marta qo'shiladi.
  final List<Exercise> _queue;

  /// Takrorlashlarsiz.
  final int total;
  Future<ChessEngine?> _engine = Future.value();
  int _index = 0;
  TrainingPhase _phase = TrainingPhase.solving;
  bool _hint = false;
  bool _revealed = false;
  bool _helped = false;
  int _foundFirst = 0;
  Move? _guess;
  MoveReview? _verdict;
  List<({Position position, Move? move})>? _line;
  int _linePly = 0;
  Timer? _lineTimer;
  bool _disposed = false;

  Exercise get exercise => _queue[_index];
  TrainingPhase get phase => _phase;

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

  /// Noto'g'ri yurish bahosi. Dvijok tekshira olmagan bo'lsa `null`.
  MoveReview? get verdict => _verdict;

  /// Eng yaxshisi emas, lekin yaxshi yurish topildi.
  bool get foundOther =>
      _phase == TrainingPhase.solved &&
      !_revealed &&
      _guess != exercise.bestMove;
  bool get isPlayingLine => _lineTimer?.isActive ?? false;

  /// Doskadagi pozitsiya va unga olib kelgan yurish.
  ({Position position, Move? move}) get board {
    if (_line case final line?) return line[_linePly];
    final guess = _guess;
    return guess == null
        ? (position: exercise.position, move: exercise.previousMove)
        : (position: exercise.position.playUnchecked(guess), move: guess);
  }

  Future<ChessEngine?> _openEngine() async {
    try {
      final engine = await services.engineFactory();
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
    final guess = current.position.normalizeMove(move);
    _guess = guess;
    final known = current.check(guess);
    if (known != null) {
      known ? _solve() : _fail(current.review);
      return;
    }
    _phase = TrainingPhase.checking;
    notifyListeners();
    final verdict = await _judge(current, guess);
    if (_disposed || _phase != TrainingPhase.checking) return;
    verdict != null && !verdict.glyph.isError ? _solve() : _fail(verdict);
  }

  Future<MoveReview?> _judge(Exercise exercise, Move guess) async {
    final position = exercise.position.playUnchecked(guess);
    try {
      final lines =
          finalLines(position) ??
          await (await _engine)?.analyse(
            initialFen: exercise.fen,
            moves: [guess.uci],
            turn: position.turn,
            moveTime: _checkTime,
          );
      return lines == null || lines.isEmpty
          ? null
          : exercise.judge(guess, lines);
    } on Exception {
      return null;
    }
  }

  void _fail(MoveReview? verdict) {
    _helped = true;
    _verdict = verdict;
    _phase = TrainingPhase.wrong;
    notifyListeners();
  }

  void _solve() {
    _phase = TrainingPhase.solved;
    final clean = !_helped;
    if (!isRepeat) {
      if (clean) _foundFirst++;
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
    if (_phase != TrainingPhase.wrong) return;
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
    if (_phase != TrainingPhase.solving && _phase != TrainingPhase.wrong) {
      return;
    }
    _helped = true;
    _revealed = true;
    _verdict = null;
    _guess = exercise.bestMove;
    _solve();
  }

  /// Eng yaxshi yurish va uning davomini doskada o'ynab ko'rsatadi.
  void showLine() {
    if (_phase != TrainingPhase.solved) return;
    var position = exercise.position;
    final line = <({Position position, Move? move})>[
      (position: position, move: exercise.previousMove),
    ];
    for (final uci in exercise.before.first.pv.take(_linePlies)) {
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
    _lineTimer?.cancel();
    _line = null;
    _guess = null;
    _verdict = null;
    _hint = _revealed = _helped = false;
    if (_index == _queue.length - 1) {
      _phase = TrainingPhase.finished;
    } else {
      _index++;
      _phase = TrainingPhase.solving;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _lineTimer?.cancel();
    unawaited(_engine.then((engine) => engine?.dispose()));
    super.dispose();
  }
}
