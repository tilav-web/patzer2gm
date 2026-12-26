import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'exercise.dart';
import 'game_replay.dart';
import 'game_summary.dart';
import 'lichess_game.dart';
import 'material.dart';
import 'move_review.dart';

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
  });

  factory PlayedGame.of({
    required LichessGame game,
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
    );
  }

  final String id;
  final DateTime playedAt;
  final GameResult result;
  final double? accuracy;

  /// Foydalanuvchining yurishlari soni, bosqichlar bo'yicha.
  final Map<GamePhase, int> moves;

  Map<String, Object?> toJson() => {
    'id': id,
    'playedAt': playedAt.millisecondsSinceEpoch,
    'result': result.name,
    'accuracy': ?accuracy,
    'moves': {for (final e in moves.entries) e.key.name: e.value},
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
      );
    }
    return null;
  }
}

/// Bir nechta o'yinning o'rtacha ko'rsatkichlari.
typedef PeriodStats = ({double mistakesPerGame, double? accuracy});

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
