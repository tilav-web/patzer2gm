import 'dart:convert';

import 'package:http/http.dart' as http;

import 'lichess_game.dart';
import 'lichess_user.dart';

class LichessException implements Exception {
  const LichessException(this.statusCode);

  final int statusCode;

  bool get isNotFound => statusCode == 404;

  /// Kamida bir daqiqa kutish kerak.
  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => 'LichessException($statusCode)';
}

/// Lichess API mijozi. Lichess talabiga ko'ra so'rovlar bittalab yuboriladi.
class LichessClient {
  LichessClient({http.Client? httpClient, this.userAgent = 'Patzer2GM/0.1'})
    : _http = httpClient ?? http.Client();

  static const _timeout = Duration(seconds: 30);

  final http.Client _http;
  final String userAgent;
  Future<void> _queue = Future.value();

  /// Foydalanuvchining oxirgi [max] ta tugagan o'yini, yangisi birinchi.
  ///
  /// Keyingi sahifa uchun [until] ga oxirgi olingan o'yinning
  /// [LichessGame.createdAt] vaqtidan bir millisekund oldingisini bering.
  Future<List<LichessGame>> userGames(
    String username, {
    int max = 20,
    DateTime? until,
  }) async {
    final body = await _get(
      Uri(
        scheme: 'https',
        host: 'lichess.org',
        pathSegments: ['api', 'games', 'user', username],
        queryParameters: {
          'max': '$max',
          'clocks': 'true',
          'opening': 'true',
          'lastFen': 'true',
          if (until != null) 'until': '${until.millisecondsSinceEpoch}',
        },
      ),
      accept: 'application/x-ndjson',
    );
    return _games(body);
  }

  static const maxIds = 300;

  /// [ids] dagi o'yinlar, bir so'rovda ko'pi bilan [maxIds] ta. Topilmagani
  /// natijada bo'lmaydi.
  Future<List<LichessGame>> gamesByIds(List<String> ids) async => _games(
    await _send(
      (headers) => _http.post(
        Uri(
          scheme: 'https',
          host: 'lichess.org',
          pathSegments: ['api', 'games', 'export', '_ids'],
        ),
        headers: headers,
        body: ids.join(','),
      ),
      accept: 'application/x-ndjson',
    ),
  );

  List<LichessGame> _games(String body) => [
    for (final line in const LineSplitter().convert(body))
      if (line.trim().isNotEmpty)
        LichessGame.fromJson(jsonDecode(line) as Map<String, dynamic>),
  ];

  /// Username katta-kichik harfga sezgir emas.
  Future<LichessUser> user(String username) async {
    final body = await _get(
      Uri(
        scheme: 'https',
        host: 'lichess.org',
        pathSegments: ['api', 'user', username],
      ),
      accept: 'application/json',
    );
    return LichessUser.fromJson(jsonDecode(body) as Map<String, dynamic>);
  }

  Future<LichessGame> game(String id) async {
    final body = await _get(
      Uri(
        scheme: 'https',
        host: 'lichess.org',
        pathSegments: ['game', 'export', id],
      ),
      accept: 'application/json',
    );
    return LichessGame.fromJson(jsonDecode(body) as Map<String, dynamic>);
  }

  void close() => _http.close();

  Future<String> _get(Uri uri, {required String accept}) =>
      _send((headers) => _http.get(uri, headers: headers), accept: accept);

  Future<String> _send(
    Future<http.Response> Function(Map<String, String> headers) request, {
    required String accept,
  }) {
    final result = _queue.then((_) async {
      final response = await request({
        'Accept': accept,
        'User-Agent': userAgent,
      }).timeout(_timeout);
      if (response.statusCode != 200) {
        throw LichessException(response.statusCode);
      }
      return utf8.decode(response.bodyBytes);
    });
    // Bitta so'rovning xatosi navbatdagilarni to'xtatmasin.
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}
