import 'dart:async';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'app_store.dart';
import 'background_work.dart';
import 'device_status.dart';
import 'formatting.dart';
import 'game_analysis.dart';
import 'remote/remote_config.dart';
import 'remote/telemetry.dart';
import 'strong_net.dart';

/// Tahlil nega ishlamayapti.
enum GameNotice { unfinished, unsupportedVariant, engineMissing, engineFailed }

/// Tahlildan oldin foydalanuvchidan so'raladigan narsa.
enum AnalysisPrompt { strongOffer, lowBattery, lowStorage }

/// Yurish izohining qismlari. Telefonda har biri alohida sahifa.
enum ReviewPage { what, why, better, reply, tip }

/// Doskada o'ynab ko'rsatilayotgan variant.
class LinePreview {
  LinePreview({required this.line, required this.isBetterMove})
    : index = isBetterMove ? 0 : 1;

  /// Javobda birinchi qadam o'yindagi yurishning o'zi: u doskada turibdi.
  final Punishment line;

  /// Yaxshiroq yurishmi yoki raqib javobimi.
  final bool isBetterMove;
  int index;

  int get first => isBetterMove ? 0 : 1;
  int get number => index - first + 1;
  int get count => line.steps.length - first;
  bool get isFinished => index == line.steps.length - 1;
  GameStep get step => line.steps[index];
  Position get before => line.before(index);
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

  /// Yutish ehtimolining shuncha foiz punktga siljishi o'yinni burgan hisob.
  static const _bigSwing = 20.0;

  static const _deepComputer = DeepTime(
    critical: Duration(seconds: 10),
    rest: Duration(seconds: 1),
  );
  static const _deepPhone = DeepTime(
    critical: Duration(seconds: 5),
    rest: Duration(seconds: 1),
  );

  /// Uzoqroq: yengil dvijok natijalari kuchlisi bilan almashtiriladi.
  static const _deepStrong = DeepTime(
    critical: Duration(seconds: 6),
    rest: Duration(seconds: 2),
  );

  /// Kuchli dvijok bundan kam operativ xotirada taklif qilinmaydi.
  static const _strongMemory = 2500 * 1024 * 1024;

  final ChessGame game;
  final Side userSide;
  final AppServices services;
  AppStore get _store => services.store;
  StrongNet get strongNet => services.strongNet;

  /// O'qib bo'lmaydigan o'yin uchun bo'sh.
  late final List<GameStep> steps;

  int _ply = 0;
  GameAnalysis? _analysis;
  GameNotice? _notice;
  bool _running = false;
  bool _stopping = false;
  bool _deep = false;
  AnalysisLevel _level = AnalysisLevel.normal;
  Duration _total = Duration.zero;
  bool _deepJustEnded = false;
  AnalysisPrompt? _prompt;
  final _skippedPrompts = <AnalysisPrompt>{};
  bool _batteryDied = false;
  DeviceStatus _device = const DeviceStatus();
  List<StoredText> _oldAnalyses = const [];
  Set<String> _book = const {};
  LinePreview? _preview;
  ReviewPage _page = ReviewPage.what;
  bool _ideasToggled = false;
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
  GameNotice? get notice => _notice;
  bool get isRunning => _running;
  bool get isStopping => _stopping;
  bool get isDeep => _running && _deep;
  bool get usesStrongEngine => isDeep && _strongReady;
  bool get _strongOn => services.config.isOn(Feature.strongEngine);
  bool get _strongReady => _strongOn && strongNet.isReady;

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
  Duration get startTime => switch (_analyzer) {
    null => Duration.zero,
    final analyzer => services.settings.analysisLevel.remaining(analyzer),
  };
  bool get canRunDeep =>
      _isIdle &&
      startTime == Duration.zero &&
      (deepTime > Duration.zero || _offersStrong);

  /// Kuchli dvijok hali yuklanmagan, lekin bu o'yinga foydasi tegadi.
  bool get _offersStrong =>
      _strongOn &&
      strongNet.state == StrongNetState.absent &&
      !services.settings.strongOfferDeclined &&
      (_device.memoryBytes ?? _strongMemory) >= _strongMemory &&
      _deepLeft(_deepStrong) > Duration.zero;

  /// Chuqur tahlilga (yoki uning qolgan qismiga) ketadigan vaqt.
  Duration get deepTime => _deepLeft(_deepTime);
  DeepTime get _deepTime => _strongReady
      ? _deepStrong
      : defaultTargetPlatform == TargetPlatform.windows
      ? _deepComputer
      : _deepPhone;
  Duration _deepLeft(DeepTime time) =>
      _analyzer?.deepRemaining(time) ?? Duration.zero;

  /// Chuqur tahlil o'zgartirgan xulosalar. Ko'rsatadigan narsa bo'lmasa `null`.
  /// Tahlil tugagach yopilguncha, keyin esa o'yin boshida ko'rinadi.
  List<ReviewChange>? get deepResult {
    if (!_isIdle || !(_deepJustEnded || _ply == 0)) return null;
    final changes = _analyzer?.deepChanges;
    if (changes == null) return null;
    // Yarim yo'lda "hech narsa o'zgarmadi" deyishga hali erta.
    return changes.isEmpty && deepTime > Duration.zero ? null : changes;
  }

  bool get canCloseDeepResult => _deepJustEnded && _ply > 0;

  void closeDeepResult() {
    _deepJustEnded = false;
    notifyListeners();
  }

  /// Ishlayotgan tahlilning bajarilgan qismi, 0..1.
  double get progress => _total == Duration.zero
      ? 0
      : (1 - remainingTime.inMilliseconds / _total.inMilliseconds).clamp(0, 1);

  /// Ishlayotgan tahlilning tugashiga qolgan vaqt.
  Duration get remainingTime => switch (_analyzer) {
    null => Duration.zero,
    final analyzer => _deep ? deepTime : _level.remaining(analyzer),
  };

  ({MoveReview review, MoveStory story})? _story;

  /// Joriy yurishning sababi va davomi. Tahlil hali yetib kelmagan bo'lsa bo'sh.
  MoveStory get story {
    final review = this.review;
    final before = _ply == 0 ? null : _analysis?.lines[_ply - 1];
    final after = _analysis?.lines[_ply];
    if (review == null || before == null || after == null) {
      return const MoveStory();
    }
    if (_story case final cached? when identical(cached.review, review)) {
      return cached.story;
    }
    final story = tellMove(
      steps: steps,
      ply: _ply,
      review: review,
      before: before,
      after: after,
      ideas: ideas,
    );
    _story = (review: review, story: story);
    return story;
  }

  /// Izohning ochiq qismi: doskada shunga tegishli chiziqlar turadi.
  ReviewPage get page => _page;

  void showPage(ReviewPage page) {
    if (page == _page) return;
    _page = page;
    notifyListeners();
  }

  /// Birinchi sahifadagi asosiy sabab.
  Insight? get mainInsight => story.insights.mainFor(review?.reason?.kind);

  /// Sababdan keyin aytiladigan oqibat va yechim.
  Chain get chain => story.chain.shownWith(review?.reason, mainInsight);

  /// Qolgan sabablar.
  List<Insight> get whyInsights {
    final story = this.story;
    if (mainInsight case final main?) {
      return [
        for (final insight in story.insights)
          if (!identical(insight, main)) insight,
      ];
    }
    // Aniq sabab topilgan bo'lsa, taxminiy ikkinchisi ortiqcha.
    return story.cause == null ? story.insights.take(1).toList() : const [];
  }

  static const _aheadPercent = 60.0;

  /// Joriy yurishda aytadigan gapi bor qismlar.
  List<ReviewPage> get pages {
    final review = this.review;
    if (review == null) return const [ReviewPage.what];
    final story = this.story;
    return [
      ReviewPage.what,
      if (story.cause != null ||
          whyInsights.isNotEmpty ||
          story.gained != null ||
          story.alternative != null ||
          ideas.length > 1)
        ReviewPage.why,
      if (showsBetterMove) ReviewPage.better,
      if (review.replyMove != null) ReviewPage.reply,
      if (isMine(_ply) &&
          review.glyph.isError &&
          (review.reason?.kind != ReasonKind.positional || _needsPlan))
        ReviewPage.tip,
    ];
  }

  /// "Aniq reja topilmasa" degan maslahat o'rinlimi: mayda noaniqlikda u
  /// zeriktiradi, aniq hujum yoki tahdid bo'lgan joyda esa noto'g'ri.
  bool get _needsPlan =>
      review!.glyph != MoveGlyph.inaccuracy &&
      replyIdeas.isEmpty &&
      betterIdeas.every((idea) => idea.kind.isQuiet);

  /// O'yin taqdirini eng ko'p o'zgartirgan yurish. Teng kechgan o'yinda `null`.
  int? get turningPly {
    int? found;
    var most = _bigSwing;
    for (var i = 1; i < steps.length; i++) {
      final lost = _analysis?.reviews[i]?.lostPercent ?? 0;
      if (lost <= most) continue;
      most = lost;
      found = i;
    }
    return found;
  }

  /// Joriy yurish nega yaxshi. Xato uchun bo'sh: uning sababi izohda.
  List<MoveIdea> get ideas => review == null || review!.glyph.isError
      ? const []
      : _ideasOf(_ply - 1, step.move!);

  /// Xato o'rniga tavsiya qilingan yurish nega yaxshi.
  List<MoveIdea> get betterIdeas => switch (review?.bestMove) {
    // O'ynalgan yurish ham bergan foyda farqni tushuntirmaydi.
    final best? when review!.showsBetterMove => [
      for (final idea in _supported(_ply - 1, best))
        if (_ideasOf(_ply - 1, step.move!).every((i) => i.kind != idea.kind))
          idea,
    ],
    _ => const [],
  };

  /// Xatodan raqib qanday foydalanadi. Izohning o'zi aytgan sabablarda va
  /// javobning aniq maqsadi bo'lmasa bo'sh.
  List<MoveIdea> get replyIdeas {
    final reply = review?.replyMove;
    final saysMore = switch (review?.reason?.kind) {
      ReasonKind.materialLost ||
      ReasonKind.slowDevelopment ||
      ReasonKind.castlingLost ||
      ReasonKind.badTrade ||
      ReasonKind.positional => true,
      _ => false,
    };
    if (reply == null || !saysMore) return const [];
    return _supported(_ply, reply)
        .where(
          (idea) => switch (idea.kind) {
            IdeaKind.recapture ||
            IdeaKind.castle ||
            IdeaKind.evadeCheck ||
            IdeaKind.onlyMove => false,
            final kind => !kind.isQuiet,
          },
        )
        .take(1)
        .toList();
  }

  /// [ply] yurishining o'z maqsadlari.
  List<MoveIdea> ideasAt(int ply) => _ideasOf(ply - 1, steps[ply].move!);

  /// [base] pozitsiyasidan qilinadigan [move] maqsadlari.
  List<MoveIdea> _ideasOf(int base, Move move) {
    final from = steps[base];
    final score = _analysis?.scoreAt(base);
    // Donasi ko'p, lekin ahvoli yaxshi bo'lmagan tomon "oldinda" emas.
    final ahead =
        score == null || winPercent(score, from.position.turn) >= _aheadPercent;
    return [
      for (final idea in findIdeas(
        from.position,
        move,
        recaptures:
            base > 0 &&
            from.move!.to == from.position.normalizeMove(move).to &&
            from.isCaptureAfter(steps[base - 1]),
      ))
        idea.kind == IdeaKind.trade && !ahead
            ? MoveIdea(IdeaKind.trade, piece: idea.piece, targets: idea.targets)
            : idea,
    ];
  }

  /// Dvijok varianti tasdiqlagan maqsadlar: keyin qaytarib beriladigan dona
  /// "tekin" deyilmaydi.
  List<MoveIdea> _supported(int base, Move move) => supportedIdeas(
    _ideasOf(base, move),
    steps[base].position,
    _analysis?.lines[base]?.firstOrNull?.pv ?? const [],
  );

  bool get hasIdeaArrows => ideas.any((i) => i.arrows.isNotEmpty);

  /// Doskada tavsiya chiziqlari o'rniga yurish g'oyasi ko'rsatiladi. O'z
  /// yurishida darhol, raqibnikida so'ralganda.
  bool get showsIdeas => hasIdeaArrows && (_ideasToggled != isMine(_ply));

  void toggleIdeas() {
    _ideasToggled = !_ideasToggled;
    notifyListeners();
  }

  bool isMine(int ply) => steps[ply].mover == userSide;

  /// Yaxshiroq yurish ko'rsatiladimi. Raqibniki faqat u adashganda: aks holda
  /// uni o'ziga berilgan maslahat deb o'ylash mumkin.
  bool get showsBetterMove {
    final review = this.review;
    return review != null &&
        review.bestMove != null &&
        review.showsBetterMove &&
        (isMine(_ply) || review.glyph.isError);
  }

  /// Raqib yurishiga foydalanuvchi aynan eng kuchli javobni bergan.
  bool get playedBestReply {
    final reply = review?.replyMove;
    if (reply == null || isMine(_ply) || _ply == lastPly) return false;
    final position = step.position;
    return position.normalizeMove(reply) ==
        position.normalizeMove(steps[_ply + 1].move!);
  }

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
    _page = ReviewPage.what;
    _ply = target;
    notifyListeners();
  }

  /// Variant ochiq bo'lsa, uning ichida yuradi.
  void next() {
    final preview = _preview;
    if (preview == null) return goTo(_ply + 1);
    if (preview.isFinished) return;
    preview.index++;
    notifyListeners();
  }

  void previous() {
    final preview = _preview;
    if (preview == null) return goTo(_ply - 1);
    if (preview.index == preview.first) return closePreview();
    preview.index--;
    notifyListeners();
  }

  /// Yaxshiroq yurishni yoki raqib javobini doskada qadamma-qadam ochadi.
  void showLine({required bool betterMove}) {
    if (_ply == 0) return;
    final previous = steps[_ply - 1], mover = previous.position.turn;
    final pv = _analysis?.lines[betterMove ? _ply - 1 : _ply]?.first.pv;
    if (pv == null || pv.isEmpty) return;
    var current = step;
    if (betterMove) {
      final parsed = Move.parse(pv.first);
      if (parsed == null || !previous.position.isLegal(parsed)) return;
      final move = previous.position.normalizeMove(parsed);
      final (position, san) = previous.position.makeSan(move);
      current = GameStep(
        position: position,
        move: move,
        san: san,
        mover: mover,
      );
    }
    final line = Punishment.follow(
      previous: previous,
      current: current,
      pv: betterMove ? pv.sublist(1) : pv,
      loser: betterMove ? mover.opposite : mover,
    );
    if (line == null) return;
    _preview = LinePreview(line: line, isBetterMove: betterMove);
    notifyListeners();
  }

  /// Variantdan foyda ko'rgan tomon oxirida haqiqatan oldindami.
  bool get isPreviewGood {
    final isBetterMove = _preview!.isBetterMove;
    final mover = steps[_ply - 1].position.turn;
    final score = _analysis?.scoreAt(isBetterMove ? _ply - 1 : _ply);
    return score != null &&
        winPercent(score, isBetterMove ? mover : mover.opposite) >=
            _aheadPercent;
  }

  void closePreview() {
    if (_preview == null) return;
    _closePreview();
    notifyListeners();
  }

  void _closePreview() => _preview = null;

  Future<void> _start() async {
    if (steps.length < 2) return;
    if (!game.isFinished) {
      _notice = GameNotice.unfinished;
      return;
    }
    if (!GameAnalyzer.supportedVariants.contains(game.variant)) {
      _notice = GameNotice.unsupportedVariant;
      return;
    }
    _running = true;
    try {
      _book = await loadOpeningBook();
      final saved = await _store.analysis(game.id);
      _device = await services.readDevice();
      if (_disposed) return;
      final analyzer = GameAnalyzer(steps: steps, book: _book, saved: saved);
      _analyzer = analyzer;
      if (saved != null) _analysis = analyzer.current;
    } on Exception {
      _fail();
      return;
    }
    if (!services.settings.autoAnalyse) {
      _running = false;
      notifyListeners();
      return;
    }
    await _request(deep: false);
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
      services.settings.declineStrongOffer();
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
    _level = services.settings.analysisLevel;
    _total = remainingTime;
    _deepJustEnded = false;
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
        _device.batteryAtMost(_deep ? lowBattery : criticalBattery)) {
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
    if (_disposed || !_running || !device.batteryAtMost(criticalBattery)) {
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
    final strings = services.settings.language.strings;
    final job = services.background.begin(
      title: strings.workGame,
      time: remainingTime,
      onStop: stop,
      // Oddiy tahlil o'yin ochilganda o'zi boshlanadi.
      asks: _deep,
    );
    BackgroundNote? note;
    var started = false;
    try {
      final engine = await _openEngine(
        usesStrongEngine ? strongNet.path : null,
      );
      if (_disposed) return;
      if (engine == null) {
        _running = false;
        _notice = GameNotice.engineMissing;
        notifyListeners();
        return;
      }
      started = true;
      _track(TelemetryEvent.analysisStarted);
      final sinceSave = Stopwatch()..start();
      final parts = _deep
          ? [analyzer.runDeep(engine, _deepTime)]
          : [for (final stage in _level.stages) analyzer.run(engine, stage)];
      for (final part in parts) {
        await for (final analysis in part) {
          if (_disposed) return;
          _analysis = analysis;
          job.update(time: remainingTime, progress: progress);
          notifyListeners();
          if (_stopping) break;
          if (sinceSave.elapsed >= analysisSaveInterval) {
            sinceSave.reset();
            unawaited(_save());
            unawaited(_checkBattery());
          }
        }
        if (_stopping) break;
      }
      if (!_stopping) {
        note = (
          title: strings.workGameDone,
          text: strings.workGameDoneText,
          done: true,
        );
      }
      _running = false;
      _stopping = false;
      _deepJustEnded = _deep;
      if (_batteryDied && remainingTime > Duration.zero) {
        _prompt = AnalysisPrompt.lowBattery;
      }
      _batteryDied = false;
      unawaited(_save());
      notifyListeners();
    } on Exception {
      _fail();
    } finally {
      job.end(note);
      if (started) {
        _track(
          note == null
              ? TelemetryEvent.analysisStopped
              : TelemetryEvent.analysisFinished,
        );
      }
    }
  }

  void _track(TelemetryEvent event) =>
      services.telemetry.add(event, detail: _deep ? 'deep' : 'game');

  /// Yengil va kuchli dvijok bir vaqtda ochiq turmaydi: xotira tejaladi.
  Future<ChessEngine?> _openEngine(String? netPath) async {
    if (_engine != null && _engineNet == netPath) return _engine;
    final old = _engine;
    _engine = null;
    await old?.dispose();
    if (_disposed) return null;
    final engine = await services.engines.open(netPath: netPath);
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
    final analyzer = _analyzer;
    if (analyzer == null || _analysis == null) return;
    await saveGame(_store, game: game, side: userSide, analyzer: analyzer);
  }

  void _fail() {
    if (_disposed) return;
    unawaited(_save());
    _running = false;
    _stopping = false;
    _notice = GameNotice.engineFailed;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    if (_running) unawaited(_save());
    _engine?.dispose();
    super.dispose();
  }
}
