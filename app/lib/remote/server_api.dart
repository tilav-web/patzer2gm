import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// O'z serverimizga so'rovlar.
class ServerApi {
  ServerApi({this.server = _server, http.Client? client})
    : _http = client ?? http.Client();

  /// Yig'ishda `--dart-define=SERVER_URL=https://...` bilan beriladi. Usiz
  /// serverga bog'liq hamma narsa o'chiq: so'ralmaydi ham, yuborilmaydi ham.
  static const _server = String.fromEnvironment('SERVER_URL');
  static const _timeout = Duration(seconds: 20);

  final String server;
  final http.Client _http;

  bool get isEnabled => server.isNotEmpty;

  /// Xatolari doim [Exception]: internet yo'q, vaqt tugadi, kutilmagan javob.
  Future<Object?> get(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$server/api/$path').replace(queryParameters: query);
    final response = await _http.get(uri).timeout(_timeout);
    _check(path, response);
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  Future<void> put(String path, Map<String, Object?> body) async {
    final response = await _http
        .put(
          Uri.parse('$server/api/$path'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(_timeout);
    _check(path, response);
  }

  static void _check(String path, http.Response response) {
    if (response.statusCode ~/ 100 != 2) {
      throw HttpException('$path: ${response.statusCode}');
    }
  }
}
