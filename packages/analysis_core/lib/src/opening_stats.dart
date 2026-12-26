import 'package:dartchess/dartchess.dart';

import 'chess_game.dart';
import 'exercise.dart';
import 'game_replay.dart';
import 'mistake_stats.dart';
import 'move_review.dart' show bookKey;

/// O'yin debyuti nomi. [names]: pozitsiya kaliti va shu pozitsiya nomi.
///
/// Sayt bergan nomga qaralmaydi: Lichess, Chess.com va PGN'da u har xil
/// yoziladi. Topilmasa `null`.
String? findOpening(ChessGame game, Map<String, String> names) {
  if (game.initialFen != null || game.variant != 'standard') return null;
  Position position = Chess.initial;
  String? found;
  for (final san in game.moves.take(_openingPlies)) {
    final move = position.parseSan(san);
    if (move == null) break;
    position = position.playUnchecked(move);
    // Eng oxirgisi eng aniq nom.
    found = names[bookKey(position)] ?? found;
  }
  return found;
}

/// Bundan keyin nomli pozitsiya deyarli uchramaydi.
const _openingPlies = 36;

/// `Sicilian Defense: Najdorf Variation` dan `Sicilian Defense`.
String openingFamily(String name) => name.split(':').first.trim();

/// Bitta debyut, bitta rangda.
class OpeningRecord {
  OpeningRecord._(this.name, this.side);

  /// Shundan kam o'yindan xulosa chiqarib bo'lmaydi.
  static const reliableGames = 3;

  final String name;
  final Side side;

  /// Yangisidan eskisiga.
  final List<ChessGame> games = [];
  int wins = 0, draws = 0, losses = 0;
  final List<double> _accuracies = [];
  final List<int> _firstMistakes = [];

  bool get isReliable => games.length >= reliableGames;

  /// Olingan ochkolar ulushi, 0..1: durang yarim ochko.
  double get score => (wins + draws / 2) / games.length;

  /// Tahlil qilingan o'yinlardagi o'rtacha aniqlik.
  double? get accuracy => _accuracies.isEmpty
      ? null
      : _accuracies.reduce((a, b) => a + b) / _accuracies.length;

  /// Birinchi jiddiy xato odatda nechanchi yurishda bo'ladi. Xatoli o'yin kam
  /// bo'lsa `null`.
  ///
  /// O'rtacha emas, o'rtadagi qiymat: bitta juda uzun o'yin uni surib
  /// yubormaydi.
  int? get firstMistake {
    if (_firstMistakes.length < reliableGames) return null;
    final sorted = [..._firstMistakes]..sort();
    return sorted[sorted.length ~/ 2];
  }
}

/// Foydalanuvchi qaysi debyutlarni o'ynaydi va natijasi qanday.
class OpeningStats {
  OpeningStats._(this.games, this._records);

  /// [played] va [mistakes] faqat tahlil qilingan o'yinlarniki.
  factory OpeningStats({
    required Iterable<ChessGame> games,
    required Side Function(ChessGame game) sideOf,
    required Map<String, String> names,
    required MistakeStats analysed,
  }) {
    final played = {for (final game in analysed.games) game.id: game};
    final firstMistakes = <String, int>{};
    for (final Exercise(:gameId, :position) in analysed.mistakes) {
      final move = position.fullmoves;
      final old = firstMistakes[gameId];
      if (old == null || move < old) firstMistakes[gameId] = move;
    }
    final records = <(Side, String), OpeningRecord>{};
    var count = 0;
    final sorted = [...games]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    for (final game in sorted) {
      if (!game.isFinished || !game.wasPlayed) continue;
      final name = findOpening(game, names);
      if (name == null) continue;
      count++;
      final side = sideOf(game), family = openingFamily(name);
      final record = records[(side, family)] ??= OpeningRecord._(family, side);
      record.games.add(game);
      switch (game.resultFor(side)) {
        case GameResult.win:
          record.wins++;
        case GameResult.draw:
          record.draws++;
        case GameResult.loss:
          record.losses++;
      }
      if (played[game.id]?.accuracy case final accuracy?) {
        record._accuracies.add(accuracy);
      }
      if (firstMistakes[game.id] case final move?) {
        record._firstMistakes.add(move);
      }
    }
    return OpeningStats._(count, records.values.toList());
  }

  /// Debyuti aniqlangan o'yinlar soni.
  final int games;
  final List<OpeningRecord> _records;

  static const _weakGames = 5;
  static const _weakMargin = 0.05;

  /// Odatdagidan yomon natija bergan debyutlar, eng yomoni birinchi.
  ///
  /// Kam o'yinlik natija tasodifiy bo'lishi mumkin, shuning uchun u o'rtacha
  /// natijaga yaqinlashtirib solishtiriladi.
  late final List<OpeningRecord> weakest = () {
    if (games == 0) return const <OpeningRecord>[];
    final average =
        _records.fold(0.0, (sum, r) => sum + r.score * r.games.length) / games;
    double careful(OpeningRecord r) =>
        (r.score * r.games.length + average * _weakGames) /
        (r.games.length + _weakGames);
    return [
      for (final r in _records)
        if (r.games.length >= _weakGames &&
            r.score <= 0.5 &&
            careful(r) < average - _weakMargin)
          r,
    ]..sort((a, b) => careful(a).compareTo(careful(b)));
  }();

  /// Ko'p o'ynalgani birinchi.
  List<OpeningRecord> of(Side side) =>
      _records.where((r) => r.side == side).toList()..sort((a, b) {
        final byCount = b.games.length.compareTo(a.games.length);
        return byCount != 0 ? byCount : a.name.compareTo(b.name);
      });
}

/// [record] dagi o'yinlarda debyut eng ko'p boshlangan joygacha yurishlar.
/// Topilmasa `null`.
List<GameStep>? openingStart(OpeningRecord record, Map<String, String> names) {
  final starts = <String, ({int count, List<GameStep> steps})>{};
  for (final game in record.games) {
    if (game.initialFen != null || game.variant != 'standard') continue;
    final List<GameStep> steps;
    try {
      steps = replayGame(game);
    } on FormatException {
      continue;
    }
    int? start;
    for (final (i, step) in steps.take(_openingPlies + 1).indexed) {
      final name = names[bookKey(step.position)];
      if (name == null) continue;
      // Oldin boshqa debyut nomi bilan ataladigan joylardan o'tadi.
      if (openingFamily(name) != record.name) {
        start = null;
      } else {
        start ??= i;
      }
    }
    if (start == null) continue;
    final found = steps.sublist(0, start + 1);
    final key = bookKey(found.last.position);
    starts[key] = (count: (starts[key]?.count ?? 0) + 1, steps: found);
  }
  return starts.values
      .fold<({int count, List<GameStep> steps})?>(
        null,
        (best, s) => best == null || s.count > best.count ? s : best,
      )
      ?.steps;
}
