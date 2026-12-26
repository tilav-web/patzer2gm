import 'package:dartchess/dartchess.dart' show Side;

import 'chess_game.dart';
import 'game_summary.dart';
import 'mistake_stats.dart' show GameResult;

enum GameSort { newest, strongestOpponent, lowestAccuracy }

/// Bitta o'yin va uni saralashda kerak bo'ladigan ma'lumotlar.
typedef GameEntry = ({
  ChessGame game,

  /// Foydalanuvchi o'ynagan tomon.
  Side side,

  /// Ekranda ko'rinadigan ismi.
  String opponent,

  /// Tahlil qilinmagan bo'lsa `null`.
  GameSummary? summary,
});

/// Ro'yxatda qaysi o'yinlar va qanday tartibda ko'rsatilishi. `null` shart
/// hammasini bildiradi.
class GameFilter {
  const GameFilter({
    this.query = '',
    this.result,
    this.side,
    this.speed,
    this.analysed,
    this.sort = GameSort.newest,
  });

  /// Raqib ismi yoki debyut nomidagi so'zlar.
  final String query;
  final GameResult? result;
  final Side? side;
  final String? speed;
  final bool? analysed;
  final GameSort sort;

  bool get hasQuery => query.trim().isNotEmpty;

  /// Qidiruvdan tashqari birorta shart yoki boshqa tartib tanlangan.
  bool get hasOptions =>
      result != null ||
      side != null ||
      speed != null ||
      analysed != null ||
      sort != GameSort.newest;

  bool get isActive => hasQuery || hasOptions;

  GameFilter copyWith({
    String? query,
    GameResult? Function()? result,
    Side? Function()? side,
    String? Function()? speed,
    bool? Function()? analysed,
    GameSort? sort,
  }) => GameFilter(
    query: query ?? this.query,
    result: result == null ? this.result : result(),
    side: side == null ? this.side : side(),
    speed: speed == null ? this.speed : speed(),
    analysed: analysed == null ? this.analysed : analysed(),
    sort: sort ?? this.sort,
  );

  bool matches(GameEntry entry) {
    final game = entry.game;
    if (side != null && entry.side != side) return false;
    if (speed != null && game.speed != speed) return false;
    if (analysed != null && (entry.summary != null) != analysed) return false;
    if (result != null &&
        (!game.wasPlayed || game.resultFor(entry.side) != result)) {
      return false;
    }
    if (!hasQuery) return true;
    final text = '${entry.opponent} ${game.openingName ?? ''}'.toLowerCase();
    return query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .every(text.contains);
  }

  /// Mos o'yinlar, tanlangan tartibda.
  List<ChessGame> apply(Iterable<GameEntry> entries) {
    final found = entries.where(matches).toList();
    int newest(GameEntry a, GameEntry b) =>
        b.game.createdAt.compareTo(a.game.createdAt);
    switch (sort) {
      case GameSort.newest:
        break;
      case GameSort.strongestOpponent:
        int rating(GameEntry e) =>
            (e.side == Side.white ? e.game.black : e.game.white).rating ?? -1;
        found.sort((a, b) {
          final order = rating(b).compareTo(rating(a));
          return order != 0 ? order : newest(a, b);
        });
      case GameSort.lowestAccuracy:
        // Tahlil qilinmaganlar oxirida.
        double accuracy(GameEntry e) =>
            e.summary?.of(e.side).accuracy ?? double.infinity;
        found.sort((a, b) {
          final order = accuracy(a).compareTo(accuracy(b));
          return order != 0 ? order : newest(a, b);
        });
    }
    return [for (final entry in found) entry.game];
  }
}
