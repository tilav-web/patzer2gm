import 'dart:convert';

import 'package:http/http.dart' as http;

import 'chess_game.dart';
import 'chess_profile.dart';

enum ChessSite {
  lichess('Lichess'),
  chessCom('Chess.com');

  const ChessSite(this.title);

  final String title;
}

class SiteException implements Exception {
  const SiteException(this.statusCode);

  final int statusCode;

  bool get isNotFound => statusCode == 404;

  /// Kamida bir daqiqa kutish kerak.
  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => 'SiteException($statusCode)';
}

/// Shaxmat saytining ommaviy API'si. Saytlar talabiga ko'ra so'rovlar bittalab
/// yuboriladi.
abstract class SiteClient {
  SiteClient({http.Client? httpClient}) : _http = httpClient ?? http.Client();

  static const _timeout = Duration(seconds: 30);
  static const _userAgent =
      'Patzer2GM/0.1 (+https://github.com/tilav-web/patzer2gm)';

  final http.Client _http;
  Future<void> _queue = Future.value();

  ChessSite get site;

  /// Username katta-kichik harfga sezgir emas.
  Future<ChessProfile> user(String username);

  /// Foydalanuvchining oxirgi tugagan o'yinlari, yangisi birinchi. [max] tadan
  /// kam kelsa, boshqa o'yin yo'q.
  ///
  /// Keyingi sahifa uchun [until] ga oxirgi olingan o'yinning
  /// [ChessGame.createdAt] vaqtidan bir millisekund oldingisini bering.
  Future<List<ChessGame>> userGames(
    String username, {
    int max = 20,
    DateTime? until,
  });

  /// [ids] dagi o'yinlar. Topilmagani, yoki sayt bunday so'rovni bilmasa
  /// hammasi, natijada bo'lmaydi.
  Future<List<ChessGame>> gamesByIds(List<String> ids);

  /// [username] ning [opponent] bilan oxirgi o'yinlari. Sayt bunday so'rovni
  /// bilmasa, bo'sh.
  Future<List<ChessGame>> gamesBetween(
    String username,
    String opponent, {
    int max = 100,
  }) async => const [];

  void close() => _http.close();

  Future<String> get(Uri uri, {String accept = 'application/json'}) =>
      _send((headers) => _http.get(uri, headers: headers), accept: accept);

  Future<String> post(Uri uri, String body, {required String accept}) => _send(
    (headers) => _http.post(uri, headers: headers, body: body),
    accept: accept,
  );

  Future<String> _send(
    Future<http.Response> Function(Map<String, String> headers) request, {
    required String accept,
  }) {
    final result = _queue.then((_) async {
      final response = await request({
        'Accept': accept,
        'User-Agent': _userAgent,
      }).timeout(_timeout);
      if (response.statusCode != 200) {
        throw SiteException(response.statusCode);
      }
      return utf8.decode(response.bodyBytes);
    });
    // Bitta so'rovning xatosi navbatdagilarni to'xtatmasin.
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}
