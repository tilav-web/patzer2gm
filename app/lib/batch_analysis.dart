import 'dart:async';

import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'device_status.dart';
import 'formatting.dart';
import 'game_analysis.dart';

enum BatchState {
  idle,
  running,

  /// To'xtatilgan, qolgan o'yinlarni davom ettirish mumkin.
  paused,

  /// Davom etish yoki etmaslikni foydalanuvchi hal qiladi.
  lowBattery,
  lowStorage,
  engineMissing,
  engineFailed,
  finished,
}

/// Bir nechta o'yinni ketma-ket tahlil qiladi. Foydalanuvchi boshqa ekranda
/// dvijokdan foydalansa, to'xtab turadi va keyin davom etadi.
class BatchAnalysis extends ChangeNotifier {
  BatchAnalysis({required this.services, required this.user});

  static const maxGames = 10;

  /// Bundan qisqa o'yin deyarli o'ynalmagan.
  static const _minMoves = 4;

  final AppServices services;
  final LichessUser user;

  BatchState _state = BatchState.idle;
  List<LichessGame> _queue = const [];
  int _total = 0;
  bool _stopping = false;
  bool _waiting = false;
  bool _disposed = false;
  final _accepted = <BatchState>{};
  DeviceStatus _device = const DeviceStatus();
  Set<String>? _book;
  GameAnalyzer? _analyzer;
  ChessEngine? _engine;

  /// Dvijok bo'shatilganda tugaydi.
  Completer<void>? _holding;
  Completer<void>? _running;

  static bool accepts(LichessGame game) =>
      game.isFinished &&
      game.status != 'aborted' &&
      game.moves.length >= _minMoves &&
      GameAnalyzer.supportedVariants.contains(game.variant);

  static Duration timeFor(Iterable<LichessGame> games) =>
      games.fold(Duration.zero, (sum, g) => sum + _timeOf(g.moves.length + 1));

  static Duration _timeOf(int positions) =>
      analysisStages.fold(Duration.zero, (sum, stage) => sum + stage) *
      positions;

  BatchState get state => _state;
  DeviceStatus get device => _device;
  bool get isRunning => _state == BatchState.running;
  bool get isStopping => _stopping;

  /// Dvijok boshqa ekranda band.
  bool get isWaiting => _waiting;
  int get total => _total;
  int get done => _total - _queue.length;

  Duration get remainingTime {
    if (_queue.isEmpty) return Duration.zero;
    final current = switch (_analyzer) {
      null => timeFor(_queue.take(1)),
      final analyzer => _left(analyzer),
    };
    return current + timeFor(_queue.skip(1));
  }

  static Duration _left(GameAnalyzer analyzer) => analysisStages.fold(
    Duration.zero,
    (sum, stage) => sum + stage * analyzer.remaining(stage),
  );

  /// Bajarilgan qismi, 0..1.
  double get progress {
    if (_total == 0) return 0;
    final part = switch (_analyzer) {
      null => 0.0,
      final analyzer =>
        1 -
            _left(analyzer).inMilliseconds /
                _timeOf(analyzer.steps.length).inMilliseconds,
    };
    return ((done + part) / _total).clamp(0, 1);
  }

  /// Profil almashganda yoki ilova yopilganda qolib ketgan navbatni tiklaydi.
  Future<void> restore() async {
    final saved = await services.store.batchQueue(user.id);
    if (saved == null || _disposed || _state != BatchState.idle) return;
    _queue = saved.games;
    _total = saved.total;
    _state = BatchState.paused;
    notifyListeners();
  }

  Future<void> _saveQueue() =>
      services.store.saveBatchQueue(user.id, _queue, total: _total);

  Future<void> start(List<LichessGame> games) async {
    if (isRunning || games.isEmpty) return;
    _queue = games.where(accepts).take(maxGames).toList();
    _total = _queue.length;
    _accepted.clear();
    unawaited(_saveQueue());
    await _run();
  }

  /// Ogohlantirishga qaramay yoki xatodan keyin qolganini davom ettiradi.
  Future<void> resume() async {
    if (isRunning || _queue.isEmpty) return;
    _accepted.add(_state);
    await _run();
  }

  /// Joriy pozitsiya tugagach to'xtaydi. Hisoblangani saqlanib qoladi.
  Future<void> stop() async {
    if (!isRunning) return;
    _stopping = true;
    notifyListeners();
    await _running?.future;
  }

  /// Natija yoki ogohlantirishni yopadi, navbatda qolganlaridan voz kechadi.
  void close() {
    if (isRunning) return;
    _state = BatchState.idle;
    _queue = const [];
    unawaited(_saveQueue());
    notifyListeners();
  }

  Future<void> _run() async {
    _state = BatchState.running;
    final running = _running = Completer();
    notifyListeners();
    var result = BatchState.paused;
    try {
      result = await _checkDevice(lowBattery) ?? await _analyseAll();
    } on Exception {
      result = BatchState.engineFailed;
    }
    await _closeEngine();
    services.engines.background = null;
    unawaited(keepScreenOn(false));
    _analyzer = null;
    _stopping = false;
    _state = result;
    running.complete();
    _notify();
  }

  Future<BatchState?> _checkDevice(int battery) async {
    _device = await services.readDevice();
    if (!_accepted.contains(BatchState.lowBattery) &&
        _device.batteryAtMost(battery)) {
      return BatchState.lowBattery;
    }
    if (!_accepted.contains(BatchState.lowStorage) &&
        (_device.freeBytes ?? lowStorageBytes) < lowStorageBytes) {
      return BatchState.lowStorage;
    }
    return null;
  }

  bool get _mustStop => _stopping || _disposed || services.store.user != user;
  bool get _mustYield => _mustStop || services.engines.isBusy;

  Future<BatchState> _analyseAll() async {
    services.engines.background = () => _holding?.future ?? Future.value();
    unawaited(keepScreenOn(true));
    _book ??= await loadOpeningBook();
    while (_queue.isNotEmpty) {
      if (_mustStop) return BatchState.paused;
      if (services.engines.isBusy) {
        await _closeEngine();
        _waiting = true;
        _notify();
        await services.engines.whenFree();
        _waiting = false;
        continue;
      }
      final stopped = await _analyse(_queue.first);
      _analyzer = null;
      if (stopped != null) return stopped;
      await _saveQueue();
      _notify();
    }
    return BatchState.finished;
  }

  /// Tugagan o'yin navbatdan chiqadi. `null` bo'lmasa, tahlil to'xtaydi.
  Future<BatchState?> _analyse(LichessGame game) async {
    final List<GameStep> steps;
    try {
      steps = replayGame(game);
    } on Exception {
      _queue.removeAt(0);
      return null;
    }
    // Shu orada o'yin ekranida tahlil qilingan bo'lishi mumkin.
    final saved = await services.store.analysis(game.id);
    final analyzer = GameAnalyzer(steps: steps, book: _book!, saved: saved);
    _analyzer = analyzer;
    var unsaved = false;
    Future<void> save() async {
      if (!unsaved || services.store.user != user) return;
      unsaved = false;
      await saveGame(
        services.store,
        game: game,
        side: game.sideOf(user.id),
        analyzer: analyzer,
      );
    }

    final sinceSave = Stopwatch()..start();
    try {
      for (final stage in analysisStages) {
        if (analyzer.remaining(stage) == 0) continue;
        if (_mustYield) return null;
        final engine = await _openEngine();
        if (engine == null) return BatchState.engineMissing;
        if (_mustYield) return null;
        await for (final _ in analyzer.run(engine, stage)) {
          unsaved = true;
          _notify();
          if (_mustYield) return null;
          if (sinceSave.elapsed < analysisSaveInterval) continue;
          sinceSave.reset();
          await save();
          if (await _checkDevice(criticalBattery) case final problem?) {
            return problem;
          }
        }
      }
      _queue.removeAt(0);
      return null;
    } finally {
      await save();
    }
  }

  Future<ChessEngine?> _openEngine() async {
    if (_engine != null) return _engine;
    _holding = Completer();
    return _engine = await services.engines.openInBackground();
  }

  Future<void> _closeEngine() async {
    final engine = _engine;
    _engine = null;
    try {
      await engine?.dispose();
    } on Exception {
      // Allaqachon to'xtagan dvijok.
    } finally {
      _holding?.complete();
      _holding = null;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
