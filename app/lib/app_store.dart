import 'dart:convert';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'friend.dart';

/// Nomlangan matnlar ombori.
abstract interface class TextStorage {
  Future<String?> read(String name);
  Future<void> write(String name, String text);
  Future<void> delete(String name);

  /// [folder] ni ichidagi hamma narsa bilan o'chiradi.
  Future<void> deleteFolder(String folder);

  /// [folder] dagi matnlar, nomida papkasi yozilmaydi.
  Future<List<StoredText>> list(String folder);
}

typedef StoredText = ({String name, int bytes, DateTime modified});

/// Har bir matn alohida faylda.
class FileStorage implements TextStorage {
  FileStorage(this.directory);

  final Directory directory;
  Future<void> _lastWrite = Future.value();

  File _file(String name) => File('${directory.path}/$name.json');

  @override
  Future<String?> read(String name) async {
    final file = _file(name);
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String name, String text) => _enqueue(() async {
    final file = _file(name);
    await file.parent.create(recursive: true);
    // Ilova yozish paytida yopilsa ham eski nusxa buzilmaydi.
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(text, flush: true);
    await temporary.rename(file.path);
  });

  @override
  Future<void> delete(String name) => _enqueue(() async {
    final file = _file(name);
    if (await file.exists()) await file.delete();
  });

  @override
  Future<void> deleteFolder(String folder) => _enqueue(() async {
    final target = Directory('${directory.path}/$folder');
    if (await target.exists()) await target.delete(recursive: true);
  });

  @override
  Future<List<StoredText>> list(String folder) async {
    final parent = Directory('${directory.path}/$folder');
    if (!await parent.exists()) return const [];
    final result = <StoredText>[];
    await for (final entry in parent.list()) {
      final name = entry.uri.pathSegments.last;
      if (entry is! File || !name.endsWith('.json')) continue;
      final stat = await entry.stat();
      result.add((
        name: name.substring(0, name.length - '.json'.length),
        bytes: stat.size,
        modified: stat.modified,
      ));
    }
    return result;
  }

  /// O'zgarishlar navbat bilan; biri xato bersa ham keyingisi bajariladi.
  Future<void> _enqueue(Future<void> Function() change) {
    final result = _lastWrite.then((_) => change());
    _lastWrite = result.catchError((_) {});
    return result;
  }
}

/// Ilova yopilguncha saqlaydi, testlar uchun.
class MemoryStorage implements TextStorage {
  final _texts = <String, (String, DateTime)>{};

  @override
  Future<String?> read(String name) async => _texts[name]?.$1;

  @override
  Future<void> write(String name, String text) async =>
      _texts[name] = (text, DateTime.now());

  @override
  Future<void> delete(String name) async => _texts.remove(name);

  @override
  Future<void> deleteFolder(String folder) async =>
      _texts.removeWhere((name, _) => name.startsWith('$folder/'));

  @override
  Future<List<StoredText>> list(String folder) async => [
    for (final MapEntry(:key, value: (text, modified)) in _texts.entries)
      if (key.startsWith('$folder/'))
        (
          name: key.substring(folder.length + 1),
          bytes: text.length,
          modified: modified,
        ),
  ];
}

Future<TextStorage> createStorage() async {
  if (Platform.isWindows) {
    final base = Platform.environment['LOCALAPPDATA'];
    if (base != null) return FileStorage(await openDataFolder(base));
  }
  // Ilovaning ichki papkasi: boshqa ilovalar ko'rmaydi, tizim tozalamaydi.
  return FileStorage(await getApplicationSupportDirectory());
}

/// Ilova avval "Chess Tahlil" deb atalgan: o'sha papka yangi nomga o'tkaziladi.
Future<Directory> openDataFolder(String base) async {
  final current = Directory('$base/Patzer2GM');
  final old = Directory('$base/Chess Tahlil');
  if (await current.exists() || !await old.exists()) return current;
  try {
    return await old.rename(current.path);
  } on FileSystemException {
    // Eski versiya ochiq turibdi: keyingi safar ko'chiriladi.
    return old;
  }
}

/// Profillar, ularning tahlillari va sevimli o'yinlari. O'zgarsa, xabar beradi.
///
/// Har bir profil ma'lumoti `users/<id>` papkasida, shuning uchun profildan
/// chiqilganda faqat o'shaniki o'chadi.
class AppStore extends ChangeNotifier {
  AppStore(this._storage);

  static const recentCount = 20;

  static const maxFriends = 5;

  /// Har raqib bilan tugagan o'yinlardan oxirgilari saqlanadi.
  static const _maxCoachGames = 30;

  final TextStorage _storage;
  final _summaries = <String, GameSummary>{};

  /// O'yin bo'yicha mashqlar. Xatosiz o'yinda ro'yxat bo'sh.
  final _training = <String, List<Exercise>>{};

  /// Statistika uchun o'yin yozuvlari, mashqlar bilan bitta faylda.
  final _played = <String, PlayedGame>{};
  List<ChessProfile> _users = const [];
  ChessProfile? _user;
  List<ChessGame> _favorites = const [];
  List<ChessGame> _imported = const [];
  List<ChessGame> _coachGames = const [];
  CoachGame? _coachGame;
  List<Friend> _friends = const [];

  /// Do'st uslubidagi raqib bilan tugamagan o'yinlar, do'st bo'yicha.
  final _friendGames = <String, CoachGame>{};

  /// Qo'shilgan profillar, qo'shilish tartibida.
  List<ChessProfile> get users => _users;

  /// Ochiq profil. Hech kim kirmagan bo'lsa `null`.
  ChessProfile? get user => _user;

  /// Ochiq profilning sevimli o'yinlari, oxirgi qo'shilgani birinchi. O'yinning
  /// o'zi saqlanadi, shuning uchun ular internetsiz ham ochiladi.
  List<ChessGame> get favorites => _favorites;

  /// Ochiq profilga PGN'dan qo'shilgan o'yinlar, yangisidan eskisiga.
  List<ChessGame> get imported => _imported;

  /// Ustoz yoki [friend] uslubidagi raqib bilan tugagan o'yinlar, yangisidan
  /// eskisiga.
  List<ChessGame> coachGames([ChessProfile? friend]) {
    final name = friend == null ? null : CoachGame.botName(friend);
    return [
      for (final game in _coachGames)
        if (name == null ? !_isWithFriend(game) : _opponentOf(game) == name)
          game,
    ];
  }

  static String? _opponentOf(ChessGame game) =>
      (game.ownSide == Side.white ? game.black : game.white).name;
  bool _isWithFriend(ChessGame game) =>
      _opponentOf(game) != CoachGame(side: Side.white).opponent;

  /// Uslubi o'rganilgan yoki o'rganilayotgan do'stlar. Avval [loadFriends]
  /// chaqiriladi.
  List<Friend> get friends => _friends;
  Friend? friend(String id) =>
      _friends.where((f) => f.profile.id == id).firstOrNull;

  /// Ustoz bilan boshlangan, lekin tugamagan o'yin. Bittasi saqlanadi.
  CoachGame? get coachGame => _coachGame;
  CoachGame? friendGame(ChessProfile friend) => _friendGames[friend.id];

  bool isFavorite(String gameId) => _favorites.any((g) => g.id == gameId);

  Future<void> loadProfiles() async {
    await _migrate();
    if (await _readJson('profiles') case {
      'users': final List<dynamic> names,
      'current': final String current,
    }) {
      _users = [
        for (final key in names.whereType<String>()) ChessProfile.fromKey(key),
      ];
      for (final user in _users) {
        if (user.id == current) await _open(user);
      }
    }
  }

  /// Bir profilli eski versiya ma'lumotini yangi joyga ko'chiradi.
  Future<void> _migrate() async {
    if (await _readJson('profile') case {'username': final String name}) {
      final root = 'users/${name.toLowerCase()}';
      for (final folder in const ['analyses', 'summaries']) {
        for (final entry in await _storage.list(folder)) {
          final text = await _storage.read('$folder/${entry.name}');
          if (text != null) {
            await _storage.write('$root/$folder/${entry.name}', text);
          }
        }
      }
      await _write('profiles', {
        'users': [name],
        'current': name.toLowerCase(),
      });
      await _storage.deleteFolder('analyses');
      await _storage.deleteFolder('summaries');
      await _storage.delete('profile');
    }
  }

  /// Profilni qo'shadi yoki qo'shilganiga o'tadi.
  Future<void> logIn(ChessProfile user) async {
    if (!_users.any((u) => u.id == user.id)) _users = [..._users, user];
    await _open(user);
    await _saveProfiles();
  }

  /// Ochiq profilni barcha ma'lumoti bilan o'chiradi va qolganlaridan
  /// birinchisiga o'tadi.
  Future<void> logOut() async {
    final user = _user;
    if (user == null) return;
    _users = [
      for (final u in _users)
        if (u.id != user.id) u,
    ];
    await _open(_users.firstOrNull);
    await _saveProfiles();
    try {
      await _storage.deleteFolder('users/${user.id}');
    } on FileSystemException catch (e) {
      debugPrint("Profilni o'chirib bo'lmadi: $e");
    }
  }

  Future<void> _open(ChessProfile? user) async {
    final [favorites, imported, coachGames] = user == null
        ? const [<ChessGame>[], <ChessGame>[], <ChessGame>[]]
        : await Future.wait([
            _readGames('users/${user.id}/favorites'),
            _readGames('users/${user.id}/imported'),
            _readGames('users/${user.id}/coach_games'),
          ]);
    final coachGame = user == null
        ? null
        : CoachGame.tryParse(await _readJson('users/${user.id}/coach'));
    _user = user;
    _favorites = favorites;
    _imported = imported;
    _coachGames = coachGames;
    _coachGame = coachGame;
    _summaries.clear();
    _training.clear();
    _played.clear();
    _friends = const [];
    _friendGames.clear();
    notifyListeners();
  }

  Future<void> loadFriends() async {
    final user = _user;
    if (user == null) return;
    final root = _root;
    final loaded = await Future.wait([
      for (final entry in await _storage.list('$root/friends'))
        _readJson('$root/friends/${entry.name}').then(Friend.tryParse),
    ]);
    final friends = loaded.nonNulls.toList()
      ..sort((a, b) => a.addedAt.compareTo(b.addedAt));
    final games = await Future.wait([
      for (final friend in friends)
        _readJson('$root/friend_games/${friend.profile.id}')
            .then(CoachGame.tryParse),
    ]);
    // Shu orada boshqa profil ochilgan yoki do'st qo'shilgan bo'lishi mumkin.
    if (_user != user) return;
    for (final (i, friend) in friends.indexed) {
      if (this.friend(friend.profile.id) != null) continue;
      _friends = [..._friends, friend];
      if (games[i] case final game?) _friendGames[friend.profile.id] = game;
    }
    notifyListeners();
  }

  /// Yangi do'stni qo'shadi yoki borini yangilaydi.
  Future<void> saveFriend(Friend friend) async {
    if (_user == null) return;
    final id = friend.profile.id;
    final isKnown = this.friend(id) != null;
    _friends = isKnown
        ? [for (final f in _friends) f.profile.id == id ? friend : f]
        : [..._friends, friend];
    notifyListeners();
    await _write('$_root/friends/$id', friend.toJson());
  }

  /// Do'stning kuchini o'rganish yarmida qolgan bo'lsa, qilingan qismi.
  Future<SavedStudy?> friendStudy(ChessProfile friend) async => _user == null
      ? null
      : SavedStudy.tryParse(
          await _readJson('$_root/friend_studies/${friend.id}'),
        );

  /// O'rganish tugagan bo'lsa, [study] `null`.
  Future<void> saveFriendStudy(ChessProfile friend, SavedStudy? study) async {
    if (_user == null) return;
    final name = '$_root/friend_studies/${friend.id}';
    if (study == null) return _delete(name);
    if (this.friend(friend.id) == null) return;
    await _write(name, study.toJson());
  }

  /// Do'stning o'yinlari va u bilan o'ynalganlar ham o'chadi.
  Future<void> removeFriend(ChessProfile friend) async {
    if (_user == null) return;
    final root = _root, played = {for (final g in coachGames(friend)) g.id};
    _friends = [
      for (final f in _friends)
        if (f.profile.id != friend.id) f,
    ];
    _friendGames.remove(friend.id);
    _coachGames = [
      for (final game in _coachGames)
        if (!played.contains(game.id)) game,
    ];
    notifyListeners();
    await _delete('$root/friends/${friend.id}');
    await _delete('$root/friend_games/${friend.id}');
    await _delete('$root/friend_studies/${friend.id}');
    if (played.isEmpty) return;
    await _writeGames('$root/coach_games', _coachGames);
    await deleteAnalyses(played);
  }

  Future<void> _delete(String name) async {
    try {
      await _storage.delete(name);
    } on FileSystemException catch (e) {
      debugPrint("O'chirib bo'lmadi: $e");
    }
  }

  Future<void> _saveProfiles() => _write('profiles', {
    'users': [for (final user in _users) user.key],
    'current': _user?.id ?? '',
  });

  Future<void> toggleFavorite(ChessGame game) async {
    if (_user == null) return;
    _favorites = isFavorite(game.id)
        ? [
            for (final g in _favorites)
              if (g.id != game.id) g,
          ]
        : [game, ..._favorites];
    notifyListeners();
    await _writeGames('$_root/favorites', _favorites);
  }

  /// Oldin qo'shilganlari o'tkazib yuboriladi. Yangi qo'shilganlar sonini
  /// qaytaradi.
  Future<int> addImported(Iterable<ChessGame> games) async {
    if (_user == null) return 0;
    final known = {for (final game in _imported) game.id};
    final added = [
      for (final game in games)
        if (known.add(game.id)) game,
    ];
    if (added.isEmpty) return 0;
    _imported = [..._imported, ...added]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    notifyListeners();
    await _writeGames('$_root/imported', _imported);
    return added.length;
  }

  /// Tahlili, mashqlari va sevimlilardagi nusxasi ham o'chadi: aks holda
  /// tomoni noto'g'ri tanlangan o'yin statistikada qolib ketadi.
  Future<void> removeImported(Set<String> gameIds) async {
    if (_user == null) return;
    final root = _root;
    List<ChessGame> without(List<ChessGame> games) => [
      for (final game in games)
        if (!gameIds.contains(game.id)) game,
    ];
    _imported = without(_imported);
    final favorites = without(_favorites);
    final favoritesChanged = favorites.length != _favorites.length;
    _favorites = favorites;
    for (final id in gameIds) {
      _training.remove(id);
      _played.remove(id);
    }
    notifyListeners();
    await _writeGames('$root/imported', _imported);
    if (favoritesChanged) await _writeGames('$root/favorites', favorites);
    for (final id in gameIds) {
      try {
        await _storage.delete('$root/training/$id');
      } on FileSystemException catch (e) {
        debugPrint("O'chirib bo'lmadi: $e");
      }
    }
    await deleteAnalyses(gameIds);
  }

  /// Ustoz bilan o'yinning hozirgi holati. Tugagani ro'yxatga o'tadi, yurishi
  /// qaytarilsa yana tugamagan bo'ladi.
  Future<void> saveCoachGame(CoachGame game) async {
    final user = _user;
    if (user == null) return;
    final root = _root, friend = game.friend;
    // O'chirilgan do'st bilan ochiq qolgan o'yin saqlanmaydi.
    if (friend != null && this.friend(friend.id) == null) return;
    final isOver = game.end != null;
    // Birorta yurish qilinmagan o'yinda davom ettiradigan narsa yo'q.
    final keeps = !isOver && game.ply > game.startPly;
    final known = _coachGames.any((g) => g.id == game.id);
    final games = [
      if (isOver) game.toGame(username: user.username),
      for (final g in _coachGames)
        if (g.id != game.id) g,
    ];
    final counts = <String?, int>{};
    final dropped = <ChessGame>[];
    final kept = <ChessGame>[];
    for (final g in games) {
      final count = counts.update(
        _opponentOf(g),
        (n) => n + 1,
        ifAbsent: () => 1,
      );
      (count > _maxCoachGames ? dropped : kept).add(g);
    }
    _coachGames = kept;
    if (friend == null) {
      _coachGame = keeps ? game : null;
    } else if (keeps) {
      _friendGames[friend.id] = game;
    } else {
      _friendGames.remove(friend.id);
    }
    notifyListeners();
    final name = friend == null ? 'coach' : 'friend_games/${friend.id}';
    if (keeps) {
      await _write('$root/$name', game.toJson());
    } else {
      await _delete('$root/$name');
    }
    if (isOver || known) {
      await _writeGames('$root/coach_games', _coachGames);
      // Yurishlari o'zgargan o'yinning eski tahlili ham yaramaydi.
      if (_user == user) {
        await deleteAnalyses([
          if (known) game.id,
          for (final g in dropped) g.id,
        ]);
      }
    }
  }

  Future<void> _writeGames(String name, List<ChessGame> games) => _write(name, {
    'games': [for (final game in games) game.toJson()],
  });

  Future<List<ChessGame>> _readGames(String name) async {
    final json = await _readJson(name);
    try {
      return [
        for (final game in json?['games'] as List? ?? const [])
          ChessGame.fromJson(game as Map<String, dynamic>),
      ];
    } on TypeError {
      return const [];
    }
  }

  String get _root => 'users/${_user!.id}';

  /// [loadSummaries] yoki [saveAnalysis] dan keyin ma'lum bo'ladi.
  GameSummary? summary(String gameId) => _summaries[gameId];

  Future<void> loadSummaries(Iterable<String> gameIds) async {
    final user = _user;
    if (user == null) return;
    await Future.wait([
      for (final id in gameIds)
        _readJson('users/${user.id}/summaries/$id').then((json) {
          // Shu orada boshqa profil ochilgan bo'lishi mumkin.
          if (json == null || _user != user || _summaries.containsKey(id)) {
            return;
          }
          try {
            _summaries[id] = GameSummary.fromJson(json);
          } on TypeError {
            // Buzilgan yozuv: o'yin ochilganda qayta yoziladi.
          }
        }),
    ]);
    notifyListeners();
  }

  Future<Map<String, dynamic>?> analysis(String gameId) =>
      _readJson('$_root/analyses/$gameId');

  Future<void> saveAnalysis(
    String gameId,
    Map<String, Object?> analysis,
    GameSummary? summary,
  ) async {
    final user = _user;
    if (user == null) return;
    final root = _root;
    await _write('$root/analyses/$gameId', analysis);
    if (summary == null) return;
    await _write('$root/summaries/$gameId', summary.toJson());
    if (_user != user) return;
    _summaries[gameId] = summary;
    notifyListeners();
  }

  /// Ochiq profilning barcha mashqlari, yangi o'yindan eskisiga. Avval
  /// [loadTraining] chaqiriladi.
  ///
  /// Tushunarsizlari, olib tashlanganlari va takrorlari kirmaydi.
  List<Exercise> get exercises =>
      uniqueExercises(_allExercises.where((e) => e.isClear))..sort((a, b) {
        final byGame = b.playedAt.compareTo(a.playedAt);
        return byGame != 0 ? byGame : a.ply.compareTo(b.ply);
      });

  /// [loadTraining] dan keyin to'liq bo'ladi.
  MistakeStats get stats =>
      MistakeStats(games: _played.values, mistakes: _allExercises);

  Iterable<Exercise> get _allExercises => _training.values.expand((e) => e);

  /// Bitta o'yin mashqlari, boshqa o'yinda takrorlangani ham.
  List<Exercise> exercisesOf(String gameId) {
    final hidden = {
      for (final e in _allExercises)
        if (e.hidden) e.positionKey,
    };
    return [
      for (final e in _training[gameId] ?? const <Exercise>[])
        if (e.isClear && !hidden.contains(e.positionKey)) e,
    ];
  }

  /// Bir turdagi xatolar, avval o'zlashtirilmaganlari.
  List<Exercise> exercisesOfKind(ReasonKind kind) =>
      exercisesWhere((e) => e.review.reason?.kind == kind);

  /// Mavzuga mos mashqlar, avval o'zlashtirilmaganlari.
  List<Exercise> exercisesWhere(bool Function(Exercise) matches) {
    final all = exercises.where(matches);
    return [
      ...all.where((e) => !e.isLearned),
      ...all.where((e) => e.isLearned),
    ];
  }

  /// Foydalanuvchi shu pozitsiyada nechta o'yinda xato qilgan.
  int gamesWithMistake(Exercise exercise) => {
    for (final e in _allExercises)
      if (e.positionKey == exercise.positionKey) e.gameId,
  }.length;

  int get hiddenExercises => _allExercises.where((e) => e.hidden).length;

  /// Mashq, uning takrorlari bilan birga, boshqa chiqmaydi.
  Future<void> hideExercise(Exercise exercise) async {
    for (final e in _training[exercise.gameId] ?? const <Exercise>[]) {
      // Shu orada saqlangan natijasi yo'qolmasin.
      if (e.ply == exercise.ply) return saveExercise(e.withHidden(true));
    }
  }

  Future<void> restoreExercises() async {
    for (final e in _allExercises.where((e) => e.hidden).toList()) {
      await saveExercise(e.withHidden(false));
    }
  }

  /// Hozir ishlanadigan mashqlar: avval takrorlash, keyin yangilari.
  List<Exercise> dueExercises(DateTime now) {
    final due = exercises.where((e) => e.isDue(now));
    return [
      ...due.where((e) => e.due != null),
      ...due.where((e) => e.due == null),
    ];
  }

  Future<void> loadTraining() async {
    final user = _user;
    if (user == null) return;
    final folder = 'users/${user.id}/training';
    final entries = await _storage.list(folder);
    final loaded = await Future.wait([
      for (final entry in entries) _readTraining('$folder/${entry.name}'),
    ]);
    if (_user != user) return;
    for (final (i, entry) in entries.indexed) {
      // Shu orada saqlangani yangiroq.
      if (loaded[i] case (:final exercises, :final played)) {
        _training.putIfAbsent(entry.name, () => exercises);
        if (played != null) _played.putIfAbsent(entry.name, () => played);
      }
    }
    notifyListeners();
  }

  /// To'liq tahlil qilingan, lekin mashqlari yoki statistikasi hali
  /// yasalmagan yoki vaqt sarfi yozilmagan o'yinlar.
  Future<List<String>> gamesWithoutTraining() async {
    final root = _root;
    final analysed = {
      for (final a in await _storage.list('$root/analyses')) a.name,
    };
    return [
      for (final summary in await _storage.list('$root/summaries'))
        if (analysed.contains(summary.name) &&
            !ChessGame.isCoachId(summary.name) &&
            _played[summary.name]?.time == null)
          summary.name,
    ];
  }

  /// O'yin mashqlarini yangilaydi, oldingi natijalar saqlanib qoladi.
  Future<void> saveExercises(
    String gameId,
    List<Exercise> exercises, {
    PlayedGame? played,
  }) async {
    final user = _user;
    if (user == null) return;
    final name = 'users/${user.id}/training/$gameId';
    final old =
        _training[gameId] ?? (await _readTraining(name))?.exercises ?? const [];
    final merged = [
      for (final exercise in exercises)
        switch (old.where((e) => e.ply == exercise.ply).firstOrNull) {
          null => exercise,
          final previous => exercise.withProgressOf(previous),
        },
    ];
    if (_user == user) {
      _training[gameId] = merged;
      if (played != null) _played[gameId] = played;
      notifyListeners();
    }
    await _writeTraining(name, merged, played);
  }

  /// Bitta mashqning yangi natijasi.
  Future<void> saveExercise(Exercise exercise) async {
    if (_user == null) return;
    final exercises = [
      for (final e in _training[exercise.gameId] ?? const <Exercise>[])
        e.ply == exercise.ply ? exercise : e,
    ];
    _training[exercise.gameId] = exercises;
    notifyListeners();
    await _writeTraining(
      '$_root/training/${exercise.gameId}',
      exercises,
      _played[exercise.gameId],
    );
  }

  Future<({List<Exercise> exercises, PlayedGame? played})?> _readTraining(
    String name,
  ) async {
    final json = await _readJson(name);
    final exercises = json?['exercises'];
    if (exercises is! List) return null;
    return (
      exercises: [for (final e in exercises) ?Exercise.tryParse(e)],
      played: PlayedGame.tryParse(json?['game']),
    );
  }

  Future<void> _writeTraining(
    String name,
    List<Exercise> exercises,
    PlayedGame? played,
  ) => _write(name, {
    'exercises': [for (final e in exercises) e.toJson()],
    'game': ?played?.toJson(),
  });

  /// Bir nechta o'yin tahlilining tugamagan navbati. [userId] profili ochiq
  /// bo'lmasa ham o'z papkasida turadi.
  Future<({List<ChessGame> games, int total})?> batchQueue(
    String userId,
  ) async {
    final json = await _readJson('users/$userId/batch');
    try {
      final games = [
        for (final game in json?['games'] as List? ?? const [])
          ChessGame.fromJson(game as Map<String, dynamic>),
      ];
      if (games.isEmpty) return null;
      return (games: games, total: json!['total'] as int);
    } on TypeError {
      return null;
    }
  }

  /// Navbat tugagan bo'lsa, [games] bo'sh.
  Future<void> saveBatchQueue(
    String userId,
    List<ChessGame> games, {
    required int total,
  }) => _write('users/$userId/batch', {
    'total': total,
    'games': [for (final game in games) game.toJson()],
  });

  /// Ochiq profil tahlillari, yangisidan eskisiga.
  Future<List<StoredText>> analyses() async =>
      [...await _storage.list('$_root/analyses')]
        ..sort((a, b) => b.modified.compareTo(a.modified));

  /// Oxirgi [recentCount] tasi va sevimlilardan boshqa tahlillar.
  Future<List<StoredText>> oldAnalyses() async => [
    for (final analysis in (await analyses()).skip(recentCount))
      if (!isFavorite(analysis.name)) analysis,
  ];

  Future<void> deleteAnalyses(Iterable<String> gameIds) async {
    final root = _root;
    for (final id in gameIds) {
      try {
        await _storage.delete('$root/analyses/$id');
        await _storage.delete('$root/summaries/$id');
        _summaries.remove(id);
      } on FileSystemException catch (e) {
        debugPrint("O'chirib bo'lmadi: $e");
      }
    }
    notifyListeners();
  }

  Future<Map<String, dynamic>?> _readJson(String name) async {
    try {
      final text = await _storage.read(name);
      return text == null ? null : jsonDecode(text) as Map<String, dynamic>;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  /// Diskka yozib bo'lmasa, tahlilni ko'rish davom etaveradi.
  Future<void> _write(String name, Map<String, Object?> json) async {
    try {
      await _storage.write(name, jsonEncode(json));
    } on FileSystemException catch (e) {
      debugPrint("Saqlab bo'lmadi: $e");
    }
  }
}
