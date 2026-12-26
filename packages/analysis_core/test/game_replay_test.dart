import 'dart:convert';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:test/test.dart';

void main() {
  final json = jsonDecode(
    File('test/fixtures/q7ZvsdUF.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  test("butun o'yin qayta o'ynaladi", () {
    final steps = replayGame(ChessGame.fromJson(json));
    expect(steps, hasLength(126));
    expect(steps.first.move, isNull);
    expect(steps[1].san, 'd4');
    expect(steps[1].mover, Side.white);
    expect(steps[2].mover, Side.black);
    expect(steps[2].clock, const Duration(milliseconds: 300030));
    expect(
      steps[1].position.fen,
      startsWith('rnbqkbnr/pppppppp/8/8/3P4/8/PPP1PPPP/RNBQKBNR b'),
    );
  });

  test("nostandart boshlang'ich pozitsiyada qora boshlashi mumkin", () {
    final steps = replayGame(
      ChessGame.fromJson({
        ...json,
        'variant': 'fromPosition',
        'initialFen': '4k3/4p3/8/8/8/8/4P3/4K3 b - - 0 1',
        'moves': 'e5 e4',
      }),
    );
    expect(steps[1].mover, Side.black);
  });

  test('buzilgan yurish xato beradi', () {
    expect(
      () => replayGame(ChessGame.fromJson({...json, 'moves': 'e4 Qh9'})),
      throwsFormatException,
    );
  });

  test('username turli yozuvlardan ajratiladi', () {
    for (final input in [
      'Some_User-1',
      ' @Some_User-1 ',
      'https://lichess.org/@/Some_User-1',
      'lichess.org/@/Some_User-1/download',
    ]) {
      expect(parseUsername(input)?.username, 'Some_User-1', reason: input);
    }
    for (final input in ['', 'a', 'ikki soz', 'https://example.com/x']) {
      expect(parseUsername(input)?.username, isNull, reason: input);
    }
  });
}
