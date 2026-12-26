import 'site_client.dart';

/// Foydalanuvchining bitta saytdagi profili.
class ChessProfile {
  const ChessProfile({
    this.site = ChessSite.lichess,
    required this.username,
    this.gameCount,
  });

  /// [key] dan tiklaydi.
  factory ChessProfile.fromKey(String key) => key.startsWith(_chessComPrefix)
      ? ChessProfile(
          site: ChessSite.chessCom,
          username: key.substring(_chessComPrefix.length),
        )
      : ChessProfile(username: key);

  /// Username'da bu belgilar bo'lmaydi, shuning uchun ikki saytdagi bir xil
  /// username chalkashmaydi.
  static const _chessComPrefix = 'chess.com@';

  final ChessSite site;
  final String username;

  /// Sayt aytmasa yoki hali so'ralmagan bo'lsa `null`.
  final int? gameCount;

  /// Saqlash uchun. Lichess profillari eskidan faqat username bilan yoziladi.
  String get key => switch (site) {
    ChessSite.lichess => username,
    ChessSite.chessCom => '$_chessComPrefix$username',
  };

  /// Profilning takrorlanmas nomi, papka nomi ham shu.
  String get id => key.toLowerCase();
}

/// Username, `@username` yoki profil havolasini ajratadi. Havola bo'lmasa,
/// `site` `null`.
({String username, ChessSite? site})? parseUsername(String input) {
  final match = RegExp(
    r'^(?:(?:https?://)?(?:www\.)?(?:(lichess\.org/@/)|(chess\.com/member/))|@)?'
    r'([A-Za-z0-9_-]{2,30})(?:[/?#].*)?$',
    caseSensitive: false,
  ).firstMatch(input.trim());
  if (match == null) return null;
  return (
    username: match.group(3)!,
    site: match.group(1) != null
        ? ChessSite.lichess
        : match.group(2) != null
        ? ChessSite.chessCom
        : null,
  );
}
