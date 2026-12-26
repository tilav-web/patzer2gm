class LichessUser {
  const LichessUser({
    required this.id,
    required this.username,
    required this.gameCount,
  });

  factory LichessUser.fromJson(Map<String, dynamic> json) => LichessUser(
    id: json['id'] as String,
    username: json['username'] as String,
    gameCount: (json['count'] as Map<String, dynamic>?)?['all'] as int? ?? 0,
  );

  final String id;
  final String username;
  final int gameCount;
}

/// Username, `@username` yoki profil havolasidan username'ni ajratadi.
String? parseUsername(String input) {
  final match = RegExp(
    r'^(?:(?:https?://)?(?:www\.)?lichess\.org/@/|@)?([A-Za-z0-9_-]{2,30})(?:[/?#].*)?$',
  ).firstMatch(input.trim());
  return match?.group(1);
}
