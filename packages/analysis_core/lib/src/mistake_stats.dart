import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'exercise.dart';
import 'game_replay.dart';
import 'game_summary.dart';
import 'chess_game.dart';
import 'material.dart';
import 'move_review.dart';
import 'time_use.dart';

enum GamePhase {
  opening,
  middlegame,
  endgame;

  static const _openingMoves = 10;

  /// Ikki rux va bitta yengil dona.
  static const _endgameMaterial = 13;

  factory GamePhase.of(Position position) {
    if (Side.values.every((s) => _pieces(position, s) <= _endgameMaterial)) {
      return endgame;
    }
    return position.fullmoves <= _openingMoves ? opening : middlegame;
  }

  /// Piyodalarsiz material.
  static int _pieces(Position position, Side side) => position.board.pieces
      .where((p) => p.$2.color == side && p.$2.role != Role.pawn)
      .fold(0, (sum, p) => sum + pieceValue(p.$2.role));
}

enum GameResult { win, draw, loss }

/// Tahlil qilingan o'yinning statistikaga kerakli qismi. Xatolari alohida:
/// ular mashqlar bilan birga saqlanadi.
class PlayedGame {
  const PlayedGame({
    required this.id,
    required this.playedAt,
    required this.result,
    required this.accuracy,
    required this.moves,
    this.time,
  });

  factory PlayedGame.of({
    required ChessGame game,
    required Side side,
    required List<GameStep> steps,
    required GameSummary summary,
  }) {
    final moves = <GamePhase, int>{};
    for (var i = 1; i < steps.length; i++) {
      if (steps[i].mover != side) continue;
      final phase = GamePhase.of(steps[i - 1].position);
      moves[phase] = (moves[phase] ?? 0) + 1;
    }
    return PlayedGame(
      id: game.id,
      playedAt: game.createdAt,
      result: game.resultFor(side),
      accuracy: summary.of(side).accuracy,
      moves: moves,
      time: TimeUse.of(game: game, side: side, steps: steps),
    );
  }

  final String id;
  final DateTime playedAt;
  final GameResult result;
  final double? accuracy;

  /// Foydalanuvchining yurishlari soni, bosqichlar bo'yicha.
  final Map<GamePhase, int> moves;

  /// Vaqt sarfi. Soatsiz o'yinda bo'sh, eski yozuvda `null`.
  final TimeUse? time;

  Map<String, Object?> toJson() => {
    'id': id,
    'playedAt': playedAt.millisecondsSinceEpoch,
    'result': result.name,
    'accuracy': ?accuracy,
    'moves': {for (final e in moves.entries) e.key.name: e.value},
    'time': ?time?.toJson(),
  };

  /// Buzilgan yozuv uchun `null`.
  static PlayedGame? tryParse(Object? json) {
    if (json case {
      'id': final String id,
      'playedAt': final int playedAt,
      'result': final String resultName,
      'moves': final Map<String, dynamic> moves,
    }) {
      final result = GameResult.values.asNameMap()[resultName];
      if (result == null) return null;
      final accuracy = json['accuracy'];
      return PlayedGame(
        id: id,
        playedAt: DateTime.fromMillisecondsSinceEpoch(playedAt, isUtc: true),
        result: result,
        accuracy: accuracy is num ? accuracy.toDouble() : null,
        moves: {
          for (final phase in GamePhase.values)
            if (moves[phase.name] case final int count) phase: count,
        },
        time: TimeUse.tryParse(json['time']),
      );
    }
    return null;
  }
}

/// Bir nechta o'yinning o'rtacha ko'rsatkichlari.
typedef PeriodStats = ({double mistakesPerGame, double? accuracy});

/// Uzoq o'ylangan yurish: [share] boshlang'ich vaqtning qancha qismi ketgani,
/// [ranLow] keyin vaqt yetmay qolgani.
typedef LongThink = ({
  PlayedGame game,
  MoveTime move,
  double share,
  bool isMistake,
  bool ranLow,
});

/// Foydalanuvchining tahlil qilingan o'yinlardagi jiddiy xatolari.
class MistakeStats {
  /// [mistakes] dan [games] ga tegishli bo'lmaganlari va qoidalar o'zgargach
  /// xato sanalmay qolganlari hisobga olinmaydi.
  factory MistakeStats({
    required Iterable<PlayedGame> games,
    required Iterable<Exercise> mistakes,
  }) {
    final sorted = [...games]..sort((a, b) => a.playedAt.compareTo(b.playedAt));
    final ids = {for (final game in sorted) game.id};
    return MistakeStats._(sorted, [
      for (final mistake in mistakes)
        if (ids.contains(mistake.gameId) && mistake.review.reason != null)
          mistake,
    ]);
  }

  MistakeStats._(this.games, this.mistakes);

  /// Shundan kam o'yindan xulosa chiqarish erta.
  static const reliableGames = 10;

  /// O'sish shuncha o'yinlik ikki davrni solishtirib ko'rsatiladi.
  static const periodGames = 10;

  /// Mag'lubiyatlar shundan ko'p bo'lsa, xatolar odatdagidan ko'p ko'rinadi.
  static const _lossBias = 0.7;

  /// Eskisidan yangisiga.
  final List<PlayedGame> games;
  final List<Exercise> mistakes;

  late final Map<String, int> _byGame = _count((m) => m.gameId);
  late final Map<ReasonKind, int> _byKind = _count(
    (m) => m.review.reason!.kind,
  );
  late final Map<GamePhase, int> _byPhase = _count(
    (m) => GamePhase.of(m.position),
  );

  Map<K, int> _count<K>(K Function(Exercise) key) {
    final counts = <K, int>{};
    for (final mistake in mistakes) {
      final k = key(mistake);
      counts[k] = (counts[k] ?? 0) + 1;
    }
    return counts;
  }

  bool get isReliable => games.length >= reliableGames;

  int get losses => games.where((g) => g.result == GameResult.loss).length;
  bool get isMostlyLosses => losses > games.length * _lossBias;

  int mistakesIn(PlayedGame game) => _byGame[game.id] ?? 0;

  /// Xato turlari, ko'pi birinchi. Uchramaganlari yo'q.
  late final List<({ReasonKind kind, int count})> kinds =
      [for (final e in _byKind.entries) (kind: e.key, count: e.value)]
        ..sort((a, b) {
          final byCount = b.count.compareTo(a.count);
          return byCount != 0 ? byCount : a.kind.index.compareTo(b.kind.index);
        });

  /// Eng ko'p uchragan, mashq bilan tuzatsa bo'ladigan xato turi.
  ReasonKind? get mainWeakness =>
      kinds.where((k) => k.kind != ReasonKind.positional).firstOrNull?.kind;

  /// [phase] dagi yurishlar soni va shulardan nechtasi xato.
  ({int moves, int mistakes}) inPhase(GamePhase phase) => (
    moves: games.fold(0, (sum, g) => sum + (g.moves[phase] ?? 0)),
    mistakes: _byPhase[phase] ?? 0,
  );

  late final Map<String, Map<int, MoveTime>> _times = {
    for (final game in games)
      if (game.time case final time?)
        game.id: {for (final move in time.counted) move.ply: move},
  };

  /// Xato qanday sur'atda qilingani. O'yin boshidagi va soatsiz o'yindagi
  /// xato uchun `null`.
  Pace? paceOf(Exercise mistake) =>
      switch (_times[mistake.gameId]?[mistake.ply]) {
        final move? =>
          games.firstWhere((g) => g.id == mistake.gameId).time!.paceOf(move),
        null => null,
      };

  /// Har sur'atdagi yurishlar soni va shulardan nechtasi xato.
  late final Map<Pace, ({int moves, int mistakes})> byPace = () {
    final moves = <Pace, int>{}, wrong = <Pace, int>{};
    for (final game in games) {
      for (final move in game.time?.counted ?? const <MoveTime>[]) {
        final pace = game.time!.paceOf(move);
        moves[pace] = (moves[pace] ?? 0) + 1;
      }
    }
    for (final mistake in mistakes) {
      final pace = paceOf(mistake);
      if (pace != null) wrong[pace] = (wrong[pace] ?? 0) + 1;
    }
    return {
      for (final pace in Pace.values)
        pace: (moves: moves[pace] ?? 0, mistakes: wrong[pace] ?? 0),
    };
  }();

  /// Soati ma'lum xatolar soni.
  int get timedMistakes => byPace.values.fold(0, (sum, p) => sum + p.mistakes);

  /// Bundan kam yurishda xatolar ulushi tasodifiy bo'ladi.
  static const minPaceMoves = 30;

  /// Odatdagidan shuncha marta ko'p xato bo'lsa, sur'at aybdor.
  static const _paceExcess = 1.3;

  /// [pace] da har 100 yurishdagi xatolar, yurish yetmasa `null`.
  double? mistakeRate(Pace pace) => switch (byPace[pace]!) {
    (:final moves, :final mistakes) when moves >= minPaceMoves =>
      100 * mistakes / moves,
    _ => null,
  };

  /// Odatdagidan sezilarli ko'p xato qilinadigan sur'at, eng yomoni.
  Pace? get worstPace {
    final usual = mistakeRate(Pace.normal);
    if (usual == null) return null;
    Pace? worst;
    for (final pace in Pace.values) {
      final rate = mistakeRate(pace);
      if (pace == Pace.normal || rate == null || rate == 0) continue;
      if (rate < usual * _paceExcess) continue;
      if (worst == null || rate > mistakeRate(worst)!) worst = pace;
    }
    return worst;
  }

  /// Vaqtning eng katta qismi ketgan yurishlar.
  List<LongThink> longThinks({int max = 5}) {
    final wrong = {for (final m in mistakes) (m.gameId, m.ply)};
    final found = <LongThink>[
      for (final game in games)
        if (game.time case final time?)
          for (final move in time.moves)
            if (time.isLong(move))
              (
                game: game,
                move: move,
                share: move.spent.inMilliseconds / time.start.inMilliseconds,
                isMistake: wrong.contains((game.id, move.ply)),
                ranLow: time.moves.any(
                  (m) => m.ply > move.ply && time.paceOf(m) == Pace.low,
                ),
              ),
    ]..sort((a, b) => b.share.compareTo(a.share));
    return found.take(max).toList();
  }

  PeriodStats get overall => _period(games);

  /// Oxirgi [periodGames] ta o'yin va undan oldingi shunchasi. O'yin yetmasa
  /// `null`: oz o'yindagi farq tasodifiy bo'ladi.
  ({PeriodStats before, PeriodStats now})? get progress {
    if (games.length < 2 * periodGames) return null;
    final start = games.length - 2 * periodGames;
    return (
      before: _period(games.sublist(start, start + periodGames)),
      now: _period(games.sublist(start + periodGames)),
    );
  }

  PeriodStats _period(List<PlayedGame> games) {
    final accuracies = [for (final game in games) ?game.accuracy];
    return (
      mistakesPerGame:
          games.fold(0, (sum, g) => sum + mistakesIn(g)) /
          math.max(1, games.length),
      accuracy: accuracies.isEmpty
          ? null
          : accuracies.reduce((a, b) => a + b) / accuracies.length,
    );
  }
}
