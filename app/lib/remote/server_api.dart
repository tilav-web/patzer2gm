import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// GitHub Actions'dagi yig'ish raqami. 0: mahalliy yig'ish, u eng yangi
/// hisoblanadi.
const appBuild = int.fromEnvironment('BUILD');

/// Microsoft Store uchun yig'ilgan. Bunday ilovani do'konning o'zi yangilaydi.
const isStoreBuild = bool.fromEnvironment('STORE');

/// Server so'rovni noto'g'ri deb topdi: qayta yuborish befoyda.
class ServerRefused extends HttpException {
  const ServerRefused(super.message);
}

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
  Future<Object?> get(String path, [Map<String, String>? query]) async =>
      jsonDecode(await getText(path, query));

  Future<String> getText(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$server/api/$path').replace(queryParameters: query);
    final response = await _http.get(uri).timeout(_timeout);
    _check(path, response);
    return utf8.decode(response.bodyBytes);
  }

  Future<void> put(String path, Map<String, Object?> body) =>
      _send('PUT', path, body);

  Future<void> post(String path, Map<String, Object?> body) =>
      _send('POST', path, body);

  Future<void> delete(String path) => _send('DELETE', path);

  Future<void> _send(
    String method,
    String path, [
    Map<String, Object?>? body,
  ]) async {
    final request = http.Request(method, Uri.parse('$server/api/$path'));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final response = await _http
        .send(request)
        .then(http.Response.fromStream)
        .timeout(_timeout);
    _check(path, response);
  }

  static void _check(String path, http.Response response) {
    final status = response.statusCode;
    if (status ~/ 100 == 4) throw ServerRefused('$path: $status');
    if (status ~/ 100 != 2) throw HttpException('$path: $status');
  }
}
