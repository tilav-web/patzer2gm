import 'dart:convert';

import 'package:analysis_core/analysis_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

const _start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';

Map<String, Object?> _game(
  String id,
  DateTime end, {
  String white = 'win',
  String black = 'checkmated',
  String timeClass = 'blitz',
  String rules = 'chess',
  String setup = _start,
}) => {
  'uuid': id,
  'url': 'https://www.chess.com/game/live/1',
  'end_time': end.millisecondsSinceEpoch ~/ 1000,
  'rated': true,
  'time_class': timeClass,
  'rules': rules,
  'initial_setup': setup,
  'fen': 'r1bqkb1r/pppp1Qpp/2n2n2/4p3/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 0 4',
  'eco': 'https://www.chess.com/openings/Bishops-Opening-Berlin-Defense-3...Nf6-4.Qxf7',
  'pgn':
      '[Event "Live Chess"]\n[White "Erik"]\n\n'
      '1. e4 {[%clk 0:02:59.9]} 1... e5 {[%clk 0:02:58]} '
      '2. Qh5 {[%clk 0:02:57]} 2... Nc6 {[%clk 0:02:56]} '
      '3. Bc4 {[%clk 0:02:55]} 3... Nf6 {[%clk 0:02:54]} '
      '4. Qxf7# {[%clk 0:02:53]} 1-0\n',
  'white': {'username': 'Erik', 'rating': 1500, 'result': white},
  'black': {'username': 'Raqib', 'rating': 1490, 'result': black},
};

void main() {
  test("o'yin Lichess ko'rinishiga o'tadi", () {
    final json = _game('a', DateTime.utc(2026, 12, 5));
    final game = parseChessComGame(json)!;
    expect(game.moves, ['e4', 'e5', 'Qh5', 'Nc6', 'Bc4', 'Nf6', 'Qxf7#']);
    expect(replayGame(game).last.position.isCheckmate, isTrue);
    expect(
      (game.variant, game.speed, game.status),
      ('standard', 'blitz', 'mate'),
    );
    expect(game.winner, 'white');
    expect(game.sideOf('erik').name, 'white');
    expect(game.openingName, 'Bishops Opening Berlin Defense');
    expect(
      parseChessComGame({
        ...json,
        'eco': 'https://www.chess.com/openings/Modern-Defense-with-1-e4...3.Nf3-d6',
      })!.openingName,
      'Modern Defense with 1 e4',
    );
    expect(game.initialFen, isNull);
    expect(game.clocks, hasLength(7));
    expect(
      game.clocks.first,
      const Duration(minutes: 2, seconds: 59, milliseconds: 900),
    );
    expect(ChessGame.fromJson(game.toJson()).toJson(), game.toJson());

    final daily = parseChessComGame(
      _game(
        'b',
        DateTime.utc(2026, 12, 5),
        white: 'repetition',
        black: 'repetition',
        timeClass: 'daily',
        rules: 'chess960',
        setup: 'bnrnqkrb/pppppppp/8/8/8/8/PPPPPPPP/BNRNQKRB w KQkq - 0 1',
      ),
    )!;
    expect(
      (daily.variant, daily.speed, daily.status, daily.winner),
      ('chess960', 'correspondence', 'draw', null),
    );
    expect(daily.clocks, isEmpty);
    expect(daily.initialFen, startsWith('bnrnqkrb'));
    expect(parseChessComGame({...json}..remove('pgn')), isNull);
  });

  test('sahifalar oylar chegarasidan silliq o\'tadi', () async {
    final months = {
      // Uch o'yin aynan bir soniyada tugagan.
      '2026/10': [for (var i = 0; i < 3; i++) DateTime.utc(2026, 10, 9)],
      '2026/12': [
        for (var day = 1; day <= 4; day++) DateTime.utc(2026, 12, day),
      ],
    };
    final requests = <String>[];
    final client = ChessComClient(
      httpClient: MockClient((request) async {
        final path = request.url.path;
        requests.add(path);
        if (path.endsWith('/archives')) {
          return http.Response(
            jsonEncode({
              'archives': [
                for (final month in months.keys)
                  'https://api.chess.com/pub/player/erik/games/$month',
              ],
            }),
            200,
          );
        }
        final month = path.split('/games/').last;
        return http.Response(
          jsonEncode({
            'games': [
              for (final (i, end) in months[month]!.indexed)
                _game('$month-$i', end),
            ],
          }),
          200,
        );
      }),
    );
    final ids = <String>[];
    DateTime? until;
    while (true) {
      final page = await client.userGames('Erik', max: 2, until: until);
      ids.addAll(page.map((g) => g.id));
      if (page.length < 2) break;
      until = page.last.createdAt.subtract(const Duration(milliseconds: 1));
    }
    expect(ids, [
      '2026/12-3',
      '2026/12-2',
      '2026/12-1',
      '2026/12-0',
      '2026/10-2',
      '2026/10-1',
      '2026/10-0',
    ]);
    // Har oy bir marta yuklanadi.
    expect(requests, [
      '/pub/player/erik/games/archives',
      '/pub/player/erik/games/2026/12',
      '/pub/player/erik/games/2026/10',
    ]);
  });

  test('profil va havolalar', () async {
    final client = ChessComClient(
      httpClient: MockClient(
        (request) async => http.Response(
          '{"username":"erik","url":"https://www.chess.com/member/Erik"}',
          request.url.path == '/pub/player/erik' ? 200 : 404,
        ),
      ),
    );
    final profile = await client.user('ERIK');
    expect(profile.username, 'Erik');
    expect(profile.id, 'chess.com@erik');
    final restored = ChessProfile.fromKey(profile.key);
    expect((restored.site, restored.username), (ChessSite.chessCom, 'Erik'));
    expect(const ChessProfile(username: 'Erik').id, 'erik');

    expect(parseUsername('https://www.chess.com/member/Erik?a=1'), (
      username: 'Erik',
      site: ChessSite.chessCom,
    ));
    expect(parseUsername('lichess.org/@/Erik/all'), (
      username: 'Erik',
      site: ChessSite.lichess,
    ));
    expect(parseUsername(' @Erik '), (username: 'Erik', site: null));
    expect(parseUsername('chess.com/club/erik'), isNull);
    expect(parseUsername('erik!'), isNull);
  });
}
