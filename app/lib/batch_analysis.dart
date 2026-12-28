import 'dart:async';

import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'background_work.dart';
import 'device_status.dart';
import 'formatting.dart';
import 'game_analysis.dart';
import 'remote/telemetry.dart';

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
  final ChessProfile user;

  BatchState _state = BatchState.idle;
  List<ChessGame> _queue = const [];
  int _total = 0;
  bool _stopping = false;
  bool _waiting = false;
  bool _disposed = false;
  final _accepted = <BatchState>{};
  DeviceStatus _device = const DeviceStatus();
  Set<String>? _book;
  GameAnalyzer? _analyzer;
  ChessEngine? _engine;
  BackgroundJob? _job;

  /// Dvijok bo'shatilganda tugaydi.
  Completer<void>? _holding;
  Completer<void>? _running;

  static bool accepts(ChessGame game) =>
      game.isFinished &&
      game.status != 'aborted' &&
      game.moves.length >= _minMoves &&
      GameAnalyzer.supportedVariants.contains(game.variant);

  static Duration timeFor(Iterable<ChessGame> games, AnalysisLevel level) =>
      level.timeOf(games.fold(0, (sum, g) => sum + g.moves.length + 1));

  AnalysisLevel get _level => services.settings.analysisLevel;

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
      null => timeFor(_queue.take(1), _level),
      final analyzer => _level.remaining(analyzer),
    };
    return current + timeFor(_queue.skip(1), _level);
  }

  /// Bajarilgan qismi, 0..1.
  double get progress {
    if (_total == 0) return 0;
    final part = switch (_analyzer) {
      null => 0.0,
      final analyzer =>
        1 -
            _level.remaining(analyzer).inMilliseconds /
                _level.timeOf(analyzer.steps.length).inMilliseconds,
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

  Future<void> start(List<ChessGame> games) async {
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
    final telemetry = services.telemetry
      ..add(TelemetryEvent.analysisStarted, detail: 'batch');
    var result = BatchState.paused;
    try {
      result = await _checkDevice(lowBattery) ?? await _analyseAll();
    } on Exception {
      result = BatchState.engineFailed;
    }
    telemetry.add(
      result == BatchState.finished
          ? TelemetryEvent.analysisFinished
          : TelemetryEvent.analysisStopped,
      detail: 'batch',
    );
    await _closeEngine();
    _endJob(_noteFor(result));
    services.engines.background = null;
    unawaited(keepScreenOn(false));
    _analyzer = null;
    _stopping = false;
    _state = result;
    running.complete();
    _notify();
  }

  String get _jobTitle => services.settings.language.strings.workBatch(
    (done + 1).clamp(1, _total),
    _total,
  );

  /// Ilovadan chiqilsa ham davom etadi.
  void _beginJob() => _job ??= services.background.begin(
    title: _jobTitle,
    time: remainingTime,
    onStop: stop,
    asks: true,
  );

  void _endJob([BackgroundNote? note]) {
    _job?.end(note);
    _job = null;
  }

  /// Foydalanuvchi o'zi to'xtatgan bo'lsa, xabar kerak emas.
  BackgroundNote? _noteFor(BatchState result) {
    final strings = services.settings.language.strings;
    return switch (result) {
      BatchState.finished => (
        title: strings.batchDone(_total),
        text: strings.batchDoneText,
        done: true,
      ),
      BatchState.lowBattery => (
        title: strings.lowBatteryTitle(_device.battery ?? 0),
        text: strings.lowBatteryText,
        done: false,
      ),
      BatchState.lowStorage => (
        title: strings.lowStorageTitle(_device.freeBytes ?? 0),
        text: strings.lowStorageText,
        done: false,
      ),
      BatchState.engineFailed => (
        title: strings.batchFailed,
        text: strings.batchFailedText(done, _total),
        done: false,
      ),
      _ => null,
    };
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
    final other = services.engines.background;
    services.engines.background = () => _holding?.future ?? Future.value();
    await other?.call();
    unawaited(keepScreenOn(true));
    _book ??= await loadOpeningBook();
    while (_queue.isNotEmpty) {
      if (_mustStop) return BatchState.paused;
      if (services.engines.isBusy) {
        await _closeEngine();
        // Kutayotganda fonda qiladigan ish yo'q.
        _endJob();
        _waiting = true;
        _notify();
        await services.engines.whenFree();
        _waiting = false;
        continue;
      }
      _beginJob();
      final stopped = await _analyse(_queue.first);
      _analyzer = null;
      if (stopped != null) return stopped;
      await _saveQueue();
      _notify();
    }
    return BatchState.finished;
  }

  /// Tugagan o'yin navbatdan chiqadi. `null` bo'lmasa, tahlil to'xtaydi.
  Future<BatchState?> _analyse(ChessGame game) async {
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
        side: game.sideOf(user.username),
        analyzer: analyzer,
      );
    }

    final sinceSave = Stopwatch()..start();
    try {
      final level = _level;
      for (final stage in level.stages) {
        if (level.remaining(analyzer) == Duration.zero) break;
        if (analyzer.remaining(stage) == 0) continue;
        if (_mustYield) return null;
        final engine = await _openEngine();
        if (engine == null) return BatchState.engineMissing;
        if (_mustYield) return null;
        await for (final _ in analyzer.run(engine, stage)) {
          unsaved = true;
          _job?.update(
            title: _jobTitle,
            time: remainingTime,
            progress: progress,
          );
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
