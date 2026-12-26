import 'package:analysis_core/analysis_core.dart';

/// Uslubida o'ynaladigan odam: ochiq o'yinlari va ulardan o'rganilgani.
/// Faqat shu qurilmada saqlanadi.
class Friend {
  Friend({
    required this.profile,
    required this.games,
    required this.addedAt,
    this.skill,
  });

  final ChessProfile profile;

  /// Yangisidan eskisiga.
  final List<ChessGame> games;
  final DateTime addedAt;

  /// Kuchi hali o'rganilmagan bo'lsa `null`.
  final PlayerSkill? skill;

  Friend withSkill(PlayerSkill skill) =>
      Friend(profile: profile, games: games, addedAt: addedAt, skill: skill);

  /// [user] bilan o'zaro o'yinlari soni.
  int gamesWith(ChessProfile user) => user.site != profile.site
      ? 0
      : games
            .where(
              (g) => PlayerModel.isBetween(g, profile.username, user.username),
            )
            .length;

  PlayerModel model({ChessProfile? user}) => PlayerModel(
    username: profile.username,
    games: games,
    skill: skill ?? PlayerSkill.typical,
    rival: user?.site == profile.site ? user?.username : null,
  );

  Map<String, Object?> toJson() => {
    'profile': profile.key,
    'addedAt': addedAt.millisecondsSinceEpoch,
    'games': [for (final game in games) game.toJson()],
    'skill': ?skill?.toJson(),
  };

  /// Buzilgan yozuv uchun `null`.
  static Friend? tryParse(Object? json) {
    if (json case {
      'profile': final String key,
      'addedAt': final int addedAt,
      'games': final List<dynamic> games,
    }) {
      try {
        return Friend(
          profile: ChessProfile.fromKey(key),
          addedAt: DateTime.fromMillisecondsSinceEpoch(addedAt, isUtc: true),
          games: [
            for (final game in games)
              ChessGame.fromJson(game as Map<String, dynamic>),
          ],
          skill: PlayerSkill.tryParse(json['skill']),
        );
      } on TypeError {
        return null;
      }
    }
    return null;
  }
}
