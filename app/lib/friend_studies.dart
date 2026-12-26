import 'dart:async';
import 'dart:isolate';

import 'package:analysis_core/analysis_core.dart';
import 'package:flutter/foundation.dart';

import 'app_store.dart';
import 'device_status.dart';
import 'engine_host.dart';
import 'friend.dart';
import 'game_analysis.dart' show lowBattery;

enum StudyState {
  /// Navbatda yoki dvijok boshqa ishda band.
  waiting,
  running,
  lowBattery,
  failed,
}

/// Do'stning o'yini yo'q yoki hammasi boshqa shaxmat turlarida.
class NoGamesException implements Exception {
  const NoGamesException();
}

/// Do'stlarning o'yinlarini yuklaydi va kuchini fonda o'rganadi.
///
/// Bir do'stga bir necha daqiqa ketadi. Yarmida to'xtasa, keyingi safar
/// qolgan joyidan davom etadi.
///
/// Dvijok bitta oqimda ishlaydi: o'lchovda 8 oqim bilan o'rganilgani deyarli
/// farq qilmadi, kompyuter esa jim, telefon salqin turadi.
class FriendStudies extends ChangeNotifier {
  FriendStudies({
    required this.store,
    required this.engines,
    required this.clientOf,
    required this.readDevice,
    this.studyMoves = SkillStudy.targetMoves,
    this.pollTime = const Duration(seconds: 1),
  }) {
    store.addListener(_onStoreChanged);
  }

  static const _maxGames = 200;

  /// Har pozitsiyaga. O'yinda ham xuddi shuncha: kuchi bir xil o'lchansin.
  static const moveTime = Duration(milliseconds: 200);

  /// Shuncha yurishda bir marta (taxminan 5 soniyada) saqlanadi.
  static const _saveEvery = 25;

  final AppStore store;
  final EngineHost engines;
  final SiteClient Function(ChessSite site) clientOf;
  final DeviceStatusReader readDevice;
  final int studyMoves;
  final Duration pollTime;

  final _queue = <String>[];
  late ChessProfile? _user = store.user;
  StudyState? _state;
  double _progress = 0;
  bool _working = false;
  ChessEngine? _engine;
  Completer<void>? _holding;

  /// [friend] hozir o'rganilyaptimi. Navbatda bo'lmasa `null`.
  StudyState? stateOf(Friend friend) =>
      switch (_queue.indexOf(friend.profile.id)) {
        -1 => null,
        0 => _state ?? StudyState.waiting,
        // Oldingisi to'xtab qolgan bo'lsa, bu ham kutyapti.
        _ => _state == StudyState.running ? StudyState.waiting : _state,
      };

  /// Bajarilgan qismi, 0..1.
  double progressOf(Friend friend) =>
      _queue.firstOrNull == friend.profile.id ? _progress : 0;

  void _onStoreChanged() {
    if (store.user != _user) {
      _user = store.user;
      _queue.clear();
      notifyListeners();
    }
  }

  /// Saqlangan do'stlar. O'rganilmay qolganlari navbatga qo'yiladi.
  Future<void> load() async {
    await store.loadFriends();
    for (final friend in store.friends) {
      if (friend.skill == null) _study(friend);
    }
  }

  /// O'yinlarini yuklab, do'stni qo'shadi yoki yangilaydi.
  Future<Friend> fetch(ChessProfile wanted) async {
    final user = store.user;
    final client = clientOf(wanted.site);
    final profile = await client.user(wanted.username);
    final found = {
      for (final game in await client.userGames(
        profile.username,
        max: _maxGames,
      ))
        game.id: game,
    };
    if (user != null && user.site == profile.site) {
      try {
        for (final game in await client.gamesBetween(
          profile.username,
          user.username,
        )) {
          found[game.id] = game;
        }
      } on Exception {
        // O'zaro o'yinlarsiz ham o'rgansa bo'ladi.
      }
    }
    final games = [
      for (final game in found.values)
        if (PlayerModel.accepts(game)) _slim(game),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (games.isEmpty) throw const NoGamesException();
    final old = store.friend(profile.id);
    final friend = Friend(
      profile: profile,
      games: games,
      addedAt: old?.addedAt ?? DateTime.now().toUtc(),
      skill: old?.skill,
    );
    // Shu orada boshqa profil ochilgan bo'lishi mumkin.
    if (store.user != user) return friend;
    await store.saveFriend(friend);
    _study(friend);
    return friend;
  }

  /// Vaqtlar va oxirgi pozitsiya kerak emas, joy oladi.
  static ChessGame _slim(ChessGame game) => ChessGame(
    id: game.id,
    variant: game.variant,
    speed: game.speed,
    rated: game.rated,
    status: game.status,
    createdAt: game.createdAt,
    white: game.white,
    black: game.black,
    moves: game.moves,
    winner: game.winner,
  );

  Future<void> remove(Friend friend) async {
    _queue.remove(friend.profile.id);
    _progress = 0;
    await store.removeFriend(friend.profile);
  }

  /// To'xtab qolgan o'rganishni davom ettiradi.
  void resume() => _start(force: true);

  void _study(Friend friend) {
    final id = friend.profile.id;
    if (!_queue.contains(id)) _queue.add(id);
    _start();
  }

  void _start({bool force = false}) {
    if (_working) return;
    unawaited(_work(force: force));
  }

  void _set(StudyState? state) {
    _state = state;
    notifyListeners();
  }

  Future<void> _work({required bool force}) async {
    _working = true;
    Future<void> release() => _holding?.future ?? Future.value();
    StudyState? result;
    var failedAt = -1.0;
    while (_queue.isNotEmpty && result == null) {
      try {
        final friend = store.friend(_queue.first);
        if (friend == null) {
          _queue.removeAt(0);
          continue;
        }
        _progress = 0;
        _set(StudyState.waiting);
        if (!force && (await readDevice()).batteryAtMost(lowBattery)) {
          result = StudyState.lowBattery;
          break;
        }
        await _learn(friend, release);
        failedAt = -1;
      } on Exception catch (e) {
        debugPrint("Do'stni o'rganib bo'lmadi: $e");
        // Telefon ilovani uxlatib qo'ysa, dvijok javobi kechikadi. Oldingi
        // xatodan beri siljigan bo'lsa, yana urinib ko'riladi.
        if (_progress <= failedAt) result = StudyState.failed;
        failedAt = _progress;
        await _closeEngine();
      }
    }
    await _closeEngine();
    if (engines.background == release) engines.background = null;
    _working = false;
    _set(_queue.isEmpty ? null : result);
  }

  Future<void> _learn(Friend friend, Future<void> Function() release) async {
    final id = friend.profile.id;
    bool isCurrent() =>
        _queue.firstOrNull == id && identical(store.friend(id), friend);
    final study = await _prepare(
      friend.profile.username,
      friend.games,
      studyMoves,
    );
    final saved = await store.friendStudy(friend.profile);
    if (!isCurrent()) return;
    final fits = saved != null && saved.studyId == study.id;
    final studied = [if (fits) ...saved.moves];
    var i = fits ? saved.next : 0;
    _progress = study.length == 0 ? 0 : i / study.length;
    while (i < study.length) {
      while (engines.isBusy ||
          engines.background != null && engines.background != release) {
        await _closeEngine();
        if (_state != StudyState.waiting) _set(StudyState.waiting);
        await Future<void>.delayed(pollTime);
        if (!isCurrent()) return;
      }
      // O'chirildi, yangilandi yoki profil almashdi: keyingi aylanishda
      // navbat qaytadan qaraladi.
      if (!isCurrent()) return;
      if (_engine == null) {
        engines.background = release;
        _holding = Completer();
        _engine = await engines.openInBackground(gentle: true);
        if (_engine == null) throw const EngineException("Dvijok yo'q");
        if (engines.isBusy) continue;
      }
      if (_state != StudyState.running) _set(StudyState.running);
      if (await study.examine(i, _engine!, moveTime) case final move?) {
        studied.add(move);
      }
      _progress = ++i / study.length;
      notifyListeners();
      if (i % _saveEvery == 0 && isCurrent()) {
        await store.saveFriendStudy(
          friend.profile,
          SavedStudy(studyId: study.id, next: i, moves: [...studied]),
        );
      }
    }
    final skill = await _conclude(studied);
    if (!isCurrent()) return;
    _queue.remove(id);
    _progress = 0;
    await store.saveFriend(friend.withSkill(skill));
    await store.saveFriendStudy(friend.profile, null);
  }

  // Alohida: boshqa oqimga faqat kerakli ma'lumot o'tsin.
  static Future<SkillStudy> _prepare(
    String username,
    List<ChessGame> games,
    int size,
  ) => Isolate.run(
    () => SkillStudy(username: username, games: games, size: size),
  );

  static Future<PlayerSkill> _conclude(List<StudiedMove> moves) =>
      Isolate.run(() => PlayerSkill.learn(moves));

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

  @override
  void dispose() {
    store.removeListener(_onStoreChanged);
    super.dispose();
  }
}
