import 'package:dartchess/dartchess.dart' show Side;

import 'mistake_stats.dart' show GameResult;

/// Lichess o'yini. Faqat ilovaga kerakli maydonlar.
class LichessGame {
  const LichessGame({
    required this.id,
    required this.variant,
    required this.speed,
    required this.rated,
    required this.status,
    required this.createdAt,
    required this.white,
    required this.black,
    required this.moves,
    this.winner,
    this.openingName,
    this.initialFen,
    this.lastFen,
    this.clocks = const [],
  });

  factory LichessGame.fromJson(Map<String, dynamic> json) {
    final players = json['players'] as Map<String, dynamic>;
    final moves = json['moves'] as String? ?? '';
    return LichessGame(
      id: json['id'] as String,
      variant: json['variant'] as String,
      speed: json['speed'] as String,
      rated: json['rated'] as bool,
      status: json['status'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        json['createdAt'] as int,
        isUtc: true,
      ),
      white: LichessPlayer.fromJson(players['white'] as Map<String, dynamic>),
      black: LichessPlayer.fromJson(players['black'] as Map<String, dynamic>),
      moves: moves.isEmpty ? const [] : moves.split(' '),
      winner: json['winner'] as String?,
      openingName:
          (json['opening'] as Map<String, dynamic>?)?['name'] as String?,
      initialFen: json['initialFen'] as String?,
      lastFen: json['lastFen'] as String?,
      clocks: [
        for (final c in json['clocks'] as List<dynamic>? ?? const [])
          Duration(milliseconds: (c as int) * 10),
      ],
    );
  }

  /// Lichess API bilan bir xil shaklda.
  Map<String, Object?> toJson() => {
    'id': id,
    'variant': variant,
    'speed': speed,
    'rated': rated,
    'status': status,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'players': {'white': white.toJson(), 'black': black.toJson()},
    'moves': moves.join(' '),
    'winner': ?winner,
    if (openingName case final name?) 'opening': {'name': name},
    'initialFen': ?initialFen,
    'lastFen': ?lastFen,
    'clocks': [for (final clock in clocks) clock.inMilliseconds ~/ 10],
  };

  final String id;
  final String variant;
  final String speed;
  final bool rated;
  final String status;
  final DateTime createdAt;
  final LichessPlayer white;
  final LichessPlayer black;

  /// SAN yozuvida.
  final List<String> moves;

  /// `white`, `black` yoki durang uchun `null`.
  final String? winner;
  final String? openingName;

  /// Faqat o'yin nostandart pozitsiyadan boshlangan bo'lsa.
  final String? initialFen;

  /// Oxirgi pozitsiya, faqat ro'yxat so'rovida keladi.
  final String? lastFen;

  /// Har bir yurishdan keyin qolgan vaqt.
  final List<Duration> clocks;

  /// Halol o'yin qoidasi: faqat tugagan o'yin tahlil qilinadi.
  bool get isFinished => status != 'created' && status != 'started';

  GameResult resultFor(Side side) => winner == null
      ? GameResult.draw
      : winner == side.name
      ? GameResult.win
      : GameResult.loss;

  /// [userId] (kichik harflarda) o'ynagan tomon.
  Side sideOf(String userId) =>
      black.name?.toLowerCase() == userId ? Side.black : Side.white;
}

class LichessPlayer {
  const LichessPlayer({this.name, this.rating, this.aiLevel});

  factory LichessPlayer.fromJson(Map<String, dynamic> json) => LichessPlayer(
    name: (json['user'] as Map<String, dynamic>?)?['name'] as String?,
    rating: json['rating'] as int?,
    aiLevel: json['aiLevel'] as int?,
  );

  Map<String, Object?> toJson() => {
    if (name case final name?) 'user': {'name': name},
    'rating': ?rating,
    'aiLevel': ?aiLevel,
  };

  /// Anonim o'yinchi va kompyuter uchun `null`.
  final String? name;
  final int? rating;
  final int? aiLevel;
}
