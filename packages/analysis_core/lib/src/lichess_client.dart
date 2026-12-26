import 'dart:convert';

import 'chess_game.dart';
import 'chess_profile.dart';
import 'site_client.dart';

class LichessClient extends SiteClient {
  LichessClient({super.httpClient});

  static const _ndjson = 'application/x-ndjson';

  /// Bir so'rovda ko'pi bilan shuncha id.
  static const _maxIds = 300;

  @override
  ChessSite get site => ChessSite.lichess;

  static Uri _uri(List<String> path, [Map<String, String>? query]) => Uri(
    scheme: 'https',
    host: 'lichess.org',
    pathSegments: path,
    queryParameters: query,
  );

  @override
  Future<List<ChessGame>> userGames(
    String username, {
    int max = 20,
    DateTime? until,
  }) => _userGames(username, {
    'max': '$max',
    if (until != null) 'until': '${until.millisecondsSinceEpoch}',
  });

  @override
  Future<List<ChessGame>> gamesBetween(
    String username,
    String opponent, {
    int max = 100,
  }) => _userGames(username, {'max': '$max', 'vs': opponent});

  Future<List<ChessGame>> _userGames(
    String username,
    Map<String, String> query,
  ) async => _games(
    await get(
      _uri(
        ['api', 'games', 'user', username],
        {...query, 'clocks': 'true', 'opening': 'true', 'lastFen': 'true'},
      ),
      accept: _ndjson,
    ),
  );

  @override
  Future<List<ChessGame>> gamesByIds(List<String> ids) async => _games(
    await post(
      _uri(['api', 'games', 'export', '_ids']),
      ids.take(_maxIds).join(','),
      accept: _ndjson,
    ),
  );

  List<ChessGame> _games(String body) => [
    for (final line in const LineSplitter().convert(body))
      if (line.trim().isNotEmpty)
        ChessGame.fromJson(jsonDecode(line) as Map<String, dynamic>),
  ];

  @override
  Future<ChessProfile> user(String username) async {
    final json = jsonDecode(
      await get(_uri(['api', 'user', username])),
    ) as Map<String, dynamic>;
    return ChessProfile(
      username: json['username'] as String,
      gameCount: (json['count'] as Map<String, dynamic>?)?['all'] as int?,
    );
  }

  Future<ChessGame> game(String id) async => ChessGame.fromJson(
    jsonDecode(await get(_uri(['game', 'export', id]))) as Map<String, dynamic>,
  );
}
