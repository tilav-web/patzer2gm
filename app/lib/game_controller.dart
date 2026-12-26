import 'dart:async';
import 'dart:convert';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'app_store.dart';
import 'device_status.dart';
import 'formatting.dart';
import 'plain_text.dart';
import 'strong_net.dart';

/// Tahlildan oldin foydalanuvchidan so'raladigan narsa.
enum AnalysisPrompt { strongOffer, lowBattery, lowStorage }

/// Doskada o'ynab ko'rsatilayotgan variant.
class LinePreview {
  LinePreview({required this.steps, required this.isBetterMove});

  /// Variant boshlanadigan pozitsiya va keyingi yurishlar.
  final List<({Position position, Move? move})> steps;

  /// Yaxshiroq yurishmi yoki raqib javobimi.
  final bool isBetterMove;
  int index = 0;

  bool get isFinished => index == steps.length - 1;
}

/// O'yin ekranining holati: joriy yurish, tahlil va variant ko'rsatish.
class GameController extends ChangeNotifier {
  GameController({
    required this.game,
    required this.userSide,
    required this.services,
  }) {
    try {
      steps = replayGame(game);
    } on Exception {
      steps = const [];
    }
    unawaited(_start());
  }

  /// Avval butun o'yin tez ko'riladi, keyin baholar aniqlashtiriladi.
  static const _quick = Duration(milliseconds: 100);
  static const _normal = Duration(milliseconds: 500);
  static const _deepLight = Duration(seconds: 3);

  /// Uzoqroq: yengil dvijok natijalari kuchlisi bilan almashtiriladi.
  static const _deepStrong = Duration(seconds: 4);

  /// Zaryad shundan kam bo'lsa, tahlil o'zi boshlanmaydi.
  static const _criticalBattery = 5;

  /// Chuqur tahlil bir necha daqiqa davom etadi, shuning uchun ertaroq.
  static const _lowBattery = 15;

  /// Kuchli dvijok bundan kam operativ xotirada taklif qilinmaydi.
  static const _strongMemory = 2500 * 1024 * 1024;

  /// Uzoq tahlil paytida ilova yopilsa, ko'pi bilan shuncha ish yo'qoladi.
  static const _saveInterval = Duration(seconds: 10);
  static const _previewDelay = Duration(milliseconds: 900);
  static const _previewPlies = 5;

  final LichessGame game;
  final Side userSide;
  final AppServices services;
  AppStore get _store => services.store;
  StrongNet get strongNet => services.strongNet;

  /// O'qib bo'lmaydigan o'yin uchun bo'sh.
  late final List<GameStep> steps;

  int _ply = 0;
  GameAnalysis? _analysis;
  String? _notice;
  bool _running = false;
  bool _stopping = false;
  bool _deep = false;
  List<Duration> _stages = const [];
  AnalysisPrompt? _prompt;
  final _skippedPrompts = <AnalysisPrompt>{};
  bool _batteryDied = false;
  bool _strongDeclined = false;
  DeviceStatus _device = const DeviceStatus();
  List<StoredText> _oldAnalyses = const [];
  Set<String> _book = const {};
  LinePreview? _preview;
  bool _ideasToggled = false;
  Timer? _previewTimer;
  ChessEngine? _engine;
  String? _engineNet;
  GameAnalyzer? _analyzer;
  bool _disposed = false;

  int get ply => _ply;
  int get lastPly => steps.length - 1;
  GameStep get step => steps[_ply];
  GameAnalysis? get analysis => _analysis;
  MoveReview? get review => _analysis?.reviews[_ply];
  LinePreview? get preview => _preview;

  /// Tahlil nega yo'qligi.
  String? get notice => _notice;
  bool get isRunning => _running;
  bool get isStopping => _stopping;
  bool get isDeep => _running && _deep;
  bool get usesStrongEngine => isDeep && strongNet.isReady;

  /// Javob kutilayotgan savol; tahlil shu paytda to'xtab turadi.
  AnalysisPrompt? get prompt => _prompt;

  /// Oxirgi tekshiruvdagi qurilma holati.
  DeviceStatus get device => _device;

  /// Joy bo'shatish uchun o'chirish mumkin bo'lgan eski tahlillar.
  List<StoredText> get oldAnalyses => _oldAnalyses;

  /// Tahlil o'zi boshlanmagan yoki tozalangan.
  bool get canStart =>
      _isIdle && _analyzer != null && startTime > Duration.zero;
  bool get canClear => _isIdle && _analysis != null;
  bool get _isIdle => !_running && _notice == null && _prompt == null;
  Duration get startTime => _timeFor(const [_quick, _normal]);
  bool get canRunDeep =>
      _isIdle &&
      startTime == Duration.zero &&
      (deepTime > Duration.zero || _offersStrong);

  /// Kuchli dvijok hali yuklanmagan, lekin bu o'yinga foydasi tegadi.
  bool get _offersStrong =>
      strongNet.state == StrongNetState.absent &&
      !_strongDeclined &&
      (_device.memoryBytes ?? _strongMemory) >= _strongMemory &&
      (_analyzer?.remaining(_deepStrong) ?? 0) > 0;

  /// Chuqur tahlilga (yoki uning qolgan qismiga) ketadigan vaqt.
  Duration get deepTime => _timeFor([_deepStage]);
  Duration get _deepStage => strongNet.isReady ? _deepStrong : _deepLight;

  /// Ishlayotgan bosqichning bajarilgan qismi, 0..1.
  double get progress {
    for (final stage in _stages) {
      final left = _analyzer?.remaining(stage) ?? steps.length;
      if (left > 0) return 1 - left / steps.length;
    }
    return 1;
  }

  /// Ishlayotgan tahlilning tugashiga qolgan vaqt.
  Duration get remainingTime => _timeFor(_stages);

  Duration _timeFor(List<Duration> stages) => stages.fold(
    Duration.zero,
    (sum, stage) => sum + stage * (_analyzer?.remaining(stage) ?? 0),
  );

  String describe(int ply) =>
      describeMove(steps[ply - 1].position, steps[ply].move!);

  /// Joriy yurish nega yaxshi. Xato uchun bo'sh: uning sababi izohda.
  List<MoveIdea> get ideas =>
      review == null || review!.glyph.isError ? const [] : _ideasOf(step.move!);

  /// Xato o'rniga tavsiya qilingan yurish nega yaxshi.
  List<MoveIdea> get betterIdeas => switch (review?.bestMove) {
    final best? when review!.showsBetterMove => _ideasOf(best),
    _ => const [],
  };

  List<MoveIdea> _ideasOf(Move move) {
    final previous = steps[_ply - 1];
    return findIdeas(
      previous.position,
      move,
      recaptures:
          _ply > 1 &&
          previous.move!.to == previous.position.normalizeMove(move).to &&
          previous.isCaptureAfter(steps[_ply - 2]),
    );
  }

  bool get hasIdeaArrows => ideas.any((i) => i.arrows.isNotEmpty);

  /// Doskada tavsiya chiziqlari o'rniga yurish g'oyasi ko'rsatiladi. O'z
  /// yurishida darhol, raqibnikida so'ralganda.
  bool get showsIdeas => hasIdeaArrows && (_ideasToggled != isMine(_ply));

  void toggleIdeas() {
    _ideasToggled = !_ideasToggled;
    notifyListeners();
  }

  bool isMine(int ply) => steps[ply].mover == userSide;

  /// Tavsiya yonida ko'rsatiladigan, foydalanuvchi aslida qilgan yurish: xato
  /// qilgan yurishi yoki shu pozitsiyadan keyingi yurishi.
  int? get playedPly {
    final review = this.review;
    if (review == null) return null;
    if (isMine(_ply)) return review.showsBetterMove ? _ply : null;
    return _ply < lastPly ? _ply + 1 : null;
  }

  /// Foydalanuvchining o'rganishga arziydigan yurishlari.
  List<int> get keyMoments => [
    for (var i = 1; i < steps.length; i++)
      if (isMine(i))
        if (_analysis?.reviews[i]?.glyph
            case MoveGlyph.brilliant ||
                MoveGlyph.great ||
                MoveGlyph.miss ||
                MoveGlyph.mistake ||
                MoveGlyph.blunder)
          i,
  ];

  /// Oxirgisidan keyin yana birinchisiga qaytadi.
  void goToNextKeyMoment() {
    final moments = keyMoments;
    if (moments.isEmpty) return;
    goTo(moments.firstWhere((p) => p > _ply, orElse: () => moments.first));
  }

  void goTo(int ply) {
    if (steps.isEmpty) return;
    final target = ply.clamp(0, lastPly);
    if (target == _ply && _preview == null) return;
    _closePreview();
    _ideasToggled = false;
    _ply = target;
    notifyListeners();
  }

  void next() => goTo(_ply + 1);
  void previous() => goTo(_ply - 1);

  /// Yaxshiroq yurishni yoki raqib javobini doskada o'ynab ko'rsatadi.
  void showLine({required bool betterMove}) {
    final base = betterMove ? _ply - 1 : _ply;
    final pv = base < 0 ? null : _analysis?.lines[base]?.first.pv;
    if (pv == null || pv.isEmpty) return;
    var position = steps[base].position;
    final line = <({Position position, Move? move})>[
      (position: position, move: null),
    ];
    for (final uci in pv.take(_previewPlies)) {
      final move = Move.parse(uci);
      if (move == null || !position.isLegal(move)) break;
      position = position.playUnchecked(move);
      line.add((position: position, move: move));
    }
    if (line.length < 2) return;
    _closePreview();
    _preview = LinePreview(steps: line, isBetterMove: betterMove);
    _playPreview();
    notifyListeners();
  }

  void replayPreview() {
    final preview = _preview;
    if (preview == null) return;
    preview.index = 0;
    _playPreview();
    notifyListeners();
  }

  void closePreview() {
    if (_preview == null) return;
    _closePreview();
    notifyListeners();
  }

  void _playPreview() {
    _previewTimer?.cancel();
    _previewTimer = Timer.periodic(_previewDelay, (timer) {
      final preview = _preview;
      if (preview == null || preview.isFinished) {
        timer.cancel();
        return;
      }
      preview.index++;
      if (preview.isFinished) timer.cancel();
      notifyListeners();
    });
  }

  void _closePreview() {
    _previewTimer?.cancel();
    _preview = null;
  }

  Future<void> _start() async {
    if (steps.length < 2) return;
    if (!game.isFinished) {
      _notice = "O'yin tugagandan keyin tahlil qilinadi.";
      return;
    }
    if (!GameAnalyzer.supportedVariants.contains(game.variant)) {
      _notice = "Bu shaxmat turi uchun tahlil hali yo'q.";
      return;
    }
    _running = true;
    try {
      _book = await _loadBook();
      final saved = await _store.analysis(game.id);
      _strongDeclined = await _store.strongOfferDeclined();
      _device = await services.readDevice();
      if (_disposed) return;
      final analyzer = GameAnalyzer(steps: steps, book: _book, saved: saved);
      _analyzer = analyzer;
      if (saved != null) _analysis = analyzer.current;
    } on Exception {
      _fail();
      return;
    }
    await _request(deep: false);
  }

  Future<Set<String>> _loadBook() async {
    final data = await rootBundle.load('assets/opening_book.txt');
    final text = ascii.decode(Uint8List.sublistView(data));
    return const LineSplitter().convert(text).toSet();
  }

  Future<void> start() async {
    if (canStart) await _request(deep: false);
  }

  Future<void> runDeep() async {
    if (canRunDeep) await _request(deep: true);
  }

  /// Ogohlantirishga qaramay davom etadi yoki kuchli dvijokni rad etadi.
  Future<void> skipPrompt() async {
    final prompt = _prompt;
    if (prompt == null) return;
    _skippedPrompts.add(prompt);
    if (prompt == AnalysisPrompt.strongOffer) {
      _strongDeclined = true;
      await _store.declineStrongOffer();
    }
    await _resume();
  }

  /// Savolni yopadi, tahlil boshlanmaydi.
  void dismissPrompt() {
    _prompt = null;
    notifyListeners();
  }

  /// Eski tahlillarni o'chirib, shu o'yin tahlilini davom ettiradi.
  Future<void> cleanOldAndContinue() async {
    if (_prompt != AnalysisPrompt.lowStorage) return;
    await _store.deleteAnalyses([
      for (final old in _oldAnalyses)
        if (old.name != game.id) old.name,
    ]);
    _skippedPrompts.add(AnalysisPrompt.lowStorage);
    await _resume();
  }

  Future<void> downloadStrongNet() async {
    final ready = await strongNet.download(
      freeBytes: (await services.readDevice()).freeBytes,
    );
    if (ready) await _resume();
  }

  Future<void> _resume() async {
    if (_disposed || _prompt == null) return;
    _prompt = null;
    await _request(deep: _deep);
  }

  /// Saqlangan tahlilni o'chiradi, uni qaytadan boshlash mumkin bo'ladi.
  Future<void> clear() async {
    if (!canClear) return;
    _closePreview();
    _analysis = null;
    _analyzer = GameAnalyzer(steps: steps, book: _book);
    notifyListeners();
    await _store.deleteAnalyses([game.id]);
  }

  /// Qurilma holatini tekshirib, tahlilni boshlaydi yoki savol beradi.
  Future<void> _request({required bool deep}) async {
    _deep = deep;
    _stages = deep ? [_deepStage] : const [_quick, _normal];
    // Saqlangan tahlil to'liq bo'lsa, dvijok umuman ishga tushirilmaydi.
    _running = remainingTime > Duration.zero || (deep && _offersStrong);
    notifyListeners();
    if (!_running) return;
    final prompt = await _findPrompt();
    if (_disposed) return;
    if (prompt != null) {
      _running = false;
      _prompt = prompt;
      notifyListeners();
      return;
    }
    if (remainingTime == Duration.zero) {
      _running = false;
      notifyListeners();
      return;
    }
    await _run();
  }

  Future<AnalysisPrompt?> _findPrompt() async {
    _device = await services.readDevice();
    bool asks(AnalysisPrompt prompt) => !_skippedPrompts.contains(prompt);

    if (asks(AnalysisPrompt.lowBattery) &&
        _device.batteryAtMost(_deep ? _lowBattery : _criticalBattery)) {
      return AnalysisPrompt.lowBattery;
    }
    if (asks(AnalysisPrompt.lowStorage) &&
        (_device.freeBytes ?? lowStorageBytes) < lowStorageBytes) {
      _oldAnalyses = await _store.oldAnalyses();
      return AnalysisPrompt.lowStorage;
    }
    if (_deep && _offersStrong) {
      return AnalysisPrompt.strongOffer;
    }
    return null;
  }

  /// Uzoq tahlil batareyani oxirigacha yeb qo'ymasin.
  Future<void> _checkBattery() async {
    if (_skippedPrompts.contains(AnalysisPrompt.lowBattery)) return;
    final device = await services.readDevice();
    if (_disposed || !_running || !device.batteryAtMost(_criticalBattery)) {
      return;
    }
    _device = device;
    _batteryDied = true;
    stop();
  }

  /// Joriy pozitsiya tugagach to'xtaydi. Hisoblangani saqlanib qoladi.
  void stop() {
    if (!_running || _stopping) return;
    _stopping = true;
    notifyListeners();
  }

  Future<void> _run() async {
    final analyzer = _analyzer!;
    try {
      final engine = await _openEngine(
        usesStrongEngine ? strongNet.path : null,
      );
      if (_disposed) return;
      if (engine == null) {
        _running = false;
        _notice = 'Bu qurilmada Stockfish hali ulanmagan.';
        notifyListeners();
        return;
      }
      final sinceSave = Stopwatch()..start();
      for (final moveTime in _stages) {
        await for (final analysis in analyzer.run(engine, moveTime)) {
          if (_disposed) return;
          _analysis = analysis;
          notifyListeners();
          if (_stopping) break;
          if (sinceSave.elapsed >= _saveInterval) {
            sinceSave.reset();
            unawaited(_save());
            unawaited(_checkBattery());
          }
        }
        if (_stopping) break;
      }
      _running = false;
      _stopping = false;
      if (_batteryDied && remainingTime > Duration.zero) {
        _prompt = AnalysisPrompt.lowBattery;
      }
      _batteryDied = false;
      unawaited(_save());
      notifyListeners();
    } on Exception {
      _fail();
    }
  }

  /// Yengil va kuchli dvijok bir vaqtda ochiq turmaydi: xotira tejaladi.
  Future<ChessEngine?> _openEngine(String? netPath) async {
    if (_engine != null && _engineNet == netPath) return _engine;
    final old = _engine;
    _engine = null;
    await old?.dispose();
    if (_disposed) return null;
    final engine = await services.engineFactory(netPath: netPath);
    if (_disposed) {
      await engine?.dispose();
      return null;
    }
    _engineNet = netPath;
    return _engine = engine;
  }

  /// Telefonda bir vaqtda bitta dvijok ishlaydi: boshqa ekran ochilishidan
  /// oldin bo'shatiladi, keyin kerak bo'lsa qayta ochiladi.
  Future<void> releaseEngine() async {
    if (_running) return;
    final engine = _engine;
    _engine = null;
    await engine?.dispose();
  }

  Future<void> _save() async {
    final analyzer = _analyzer, analysis = _analysis;
    if (analyzer == null || analysis == null) return;
    final json = analyzer.toJson();
    if (analysis.summary != null) {
      await _store.saveExercises(
        game.id,
        findExercises(
          game: game,
          side: userSide,
          steps: steps,
          analysis: analysis,
        ),
      );
    }
    await _store.saveAnalysis(game.id, json, analysis.summary);
  }

  void _fail() {
    if (_disposed) return;
    unawaited(_save());
    _running = false;
    _stopping = false;
    _notice = "Tahlil to'xtadi: Stockfish javob bermadi. O'yinni qayta oching.";
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_running) unawaited(_save());
    _previewTimer?.cancel();
    _engine?.dispose();
    super.dispose();
  }
}
