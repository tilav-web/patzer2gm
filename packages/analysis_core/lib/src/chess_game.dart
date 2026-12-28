import 'package:dartchess/dartchess.dart' show Side;

import 'mistake_stats.dart' show GameResult;

/// Bitta o'yin. Faqat ilovaga kerakli maydonlar, nomlari va qiymatlari
/// Lichess'nikidek.
class ChessGame {
  const ChessGame({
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
    this.increment,
    this.ownSide,
  });

  factory ChessGame.fromJson(Map<String, dynamic> json) {
    final players = json['players'] as Map<String, dynamic>;
    final moves = json['moves'] as String? ?? '';
    return ChessGame(
      id: json['id'] as String,
      variant: json['variant'] as String,
      speed: json['speed'] as String,
      rated: json['rated'] as bool,
      status: json['status'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        json['createdAt'] as int,
        isUtc: true,
      ),
      white: ChessPlayer.fromJson(players['white'] as Map<String, dynamic>),
      black: ChessPlayer.fromJson(players['black'] as Map<String, dynamic>),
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
      increment: switch ((json['clock']
          as Map<String, dynamic>?)?['increment']) {
        final int seconds => Duration(seconds: seconds),
        _ => null,
      },
      ownSide: Side.values.asNameMap()[json['ownSide']],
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
    if (increment case final increment?)
      'clock': {'increment': increment.inSeconds},
    'ownSide': ?ownSide?.name,
  };

  final String id;
  final String variant;
  final String speed;
  final bool rated;
  final String status;

  /// Lichess'da boshlangan, Chess.com'da tugagan vaqti.
  final DateTime createdAt;
  final ChessPlayer white;
  final ChessPlayer black;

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

  /// Har yurishga qo'shiladigan vaqt. Noma'lum bo'lsa `null`.
  final Duration? increment;

  /// PGN'dan qo'shilgan o'yinda foydalanuvchi aytgan tomoni (u yerdagi ism
  /// profil nomidan boshqacha bo'lishi mumkin) va ustoz bilan o'yindagi tomoni.
  final Side? ownSide;

  static const importedPrefix = 'pgn-';

  /// PGN'dan qo'shilgan o'yin [id] si: uni saytdan so'rab bo'lmaydi.
  static bool isImportedId(String id) => id.startsWith(importedPrefix);

  static const coachPrefix = 'coach-';

  /// Ustoz bilan o'yin. Unda yurishlar qaytarilgan, shuning uchun
  /// statistikaga kirmaydi.
  static bool isCoachId(String id) => id.startsWith(coachPrefix);

  ChessGame withOwnSide(Side side) => ChessGame(
    id: id,
    variant: variant,
    speed: speed,
    rated: rated,
    status: status,
    createdAt: createdAt,
    white: white,
    black: black,
    moves: moves,
    winner: winner,
    openingName: openingName,
    initialFen: initialFen,
    lastFen: lastFen,
    clocks: clocks,
    increment: increment,
    ownSide: side,
  );

  /// Halol o'yin qoidasi: faqat tugagan o'yin tahlil qilinadi.
  bool get isFinished => status != 'created' && status != 'started';

  /// Bekor qilingan yoki boshlanmagan o'yinda natija yo'q.
  bool get wasPlayed => status != 'aborted' && status != 'noStart';

  GameResult resultFor(Side side) => winner == null
      ? GameResult.draw
      : winner == side.name
      ? GameResult.win
      : GameResult.loss;

  /// [username] o'ynagan tomon. Katta-kichik harf farqsiz.
  Side sideOf(String username) =>
      ownSide ??
      (black.name?.toLowerCase() == username.toLowerCase()
          ? Side.black
          : Side.white);
}

class ChessPlayer {
  const ChessPlayer({this.name, this.rating, this.aiLevel});

  factory ChessPlayer.fromJson(Map<String, dynamic> json) => ChessPlayer(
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
