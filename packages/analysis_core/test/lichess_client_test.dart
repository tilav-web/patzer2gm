import 'dart:convert';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  final line = jsonEncode(
    jsonDecode(File('test/fixtures/q7ZvsdUF.json').readAsStringSync()),
  );

  test("NDJSON o'yinlar o'qiladi", () async {
    late http.Request sent;
    final client = LichessClient(
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response.bytes(utf8.encode('$line\n\n$line\n'), 200);
      }),
    );
    final games = await client.userGames('thibault', max: 2);

    expect(sent.url.path, '/api/games/user/thibault');
    expect(sent.url.queryParameters['max'], '2');
    expect(sent.headers['User-Agent'], isNotEmpty);
    expect(games, hasLength(2));
    expect(games.first.moves, hasLength(125));
    expect(games.first.white.name, 'Lance5500');
    expect(games.first.clocks.first, const Duration(milliseconds: 150030));
    expect(games.first.isFinished, isTrue);
  });

  test("ikki o'yinchining o'zaro o'yinlari so'raladi", () async {
    late Uri sent;
    final client = LichessClient(
      httpClient: MockClient((request) async {
        sent = request.url;
        return http.Response.bytes(utf8.encode(line), 200);
      }),
    );
    expect(await client.gamesBetween('men', 'dost', max: 30), hasLength(1));
    expect(sent.path, '/api/games/user/men');
    expect(sent.queryParameters, containsPair('vs', 'dost'));
    expect(sent.queryParameters, containsPair('max', '30'));
  });

  test("so'rovlar bittalab ketadi va xato navbatni to'xtatmaydi", () async {
    var active = 0, peak = 0, count = 0;
    final client = LichessClient(
      httpClient: MockClient((_) async {
        active++;
        if (active > peak) peak = active;
        await Future<void>.delayed(const Duration(milliseconds: 5));
        active--;
        return count++ == 0
            ? http.Response('', 429)
            : http.Response.bytes(utf8.encode(line), 200);
      }),
    );
    final failed = expectLater(
      client.game('aaaaaaaa'),
      throwsA(
        isA<SiteException>().having((e) => e.isRateLimited, '429', isTrue),
      ),
    );
    final game = await client.game('q7ZvsdUF');
    await failed;
    expect(game.id, 'q7ZvsdUF');
    expect(peak, 1);
  });
}
