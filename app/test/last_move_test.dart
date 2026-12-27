import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patzer2gm/widgets/game_board.dart';

void main() {
  test('rokirovkada shoh turgan katak bo\'yaladi', () {
    final before = Chess.fromSetup(
      Setup.parseFen('r3k2r/pppppppp/8/8/8/8/PPPPPPPP/R3K2R w KQkq - 0 1'),
    );
    for (final (move, shown) in [
      ('e1h1', 'e1g1'),
      ('e1a1', 'e1c1'),
      ('e2e4', 'e2e4'),
    ]) {
      final played = Move.parse(move)!;
      expect(shownLastMove(before.play(played), played)!.uci, shown);
    }
  });
}
