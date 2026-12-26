import 'dart:convert';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:test/test.dart';

final _now = DateTime.utc(2026, 12, 27);

PgnImport _import(String text) => parsePgnGames(text, now: _now);

const _lichess = '''
[Event "Rated blitz game"]
[Site "https://lichess.org/abcdefgh"]
[White "Ali"]
[Black "Vali"]
[Result "0-1"]
[UTCDate "2026.11.05"]
[UTCTime "10:20:30"]
[WhiteElo "1500"]
[BlackElo "?"]
[TimeControl "180+2"]
[Opening "Barnes Opening"]
[Termination "Normal"]

1. f3 { [%clk 0:03:00] } 1... e5 { [%clk 0:02:59] } 2. g4?? (2. e4 Nc6) { [%clk 0:02:50] } 2... Qh4# { [%clk 0:02:40] } 0-1
''';

void main() {
  test("o'yin barcha ma'lumoti bilan o'qiladi", () {
    final import = _import(_lichess);
    final game = import.games.single;
    expect(game.moves, ['f3', 'e5', 'g4', 'Qh4#']);
    expect(game.white.name, 'Ali');
    expect(game.white.rating, 1500);
    expect(game.black.rating, isNull);
    expect(game.winner, 'black');
    expect(game.status, 'mate');
    expect(game.speed, 'blitz');
    expect(game.variant, 'standard');
    expect(game.openingName, 'Barnes Opening');
    expect(game.createdAt, DateTime.utc(2026, 11, 5, 10, 20, 30));
    expect(game.clocks.first, const Duration(minutes: 3));
    expect(game.lastFen, startsWith('rnb1kbnr/'));
    expect(ChessGame.isImportedId(game.id), isTrue);
    expect(replayGame(game), hasLength(5));
  });

  test("bir nechta o'yin: takror, buzilgan va tugamagani ajraladi", () {
    final import = _import('''
$_lichess
$_lichess
[White "Ali"]
[Black "Soli"]
[Result "1-0"]
1. e4 e5 2. Ke4 1-0
[White "Ali"]
[Black "Soli"]
[Result "1-0"]

1. e4 e5 2. Nf3 1-0

[White "Ali"]
[Black "Soli"]
[Result "*"]

1. e4 e5 *

[White "Ali"]
[Black "Soli"]
[Result "1-0"]
''');
    expect(import.games, hasLength(2));
    // Yurib bo'lmaydigan yurish va yurishsiz o'yin.
    expect(import.unreadable, 2);
    expect(import.unfinished, 1);
  });

  test("faqat yurishlar yozilgan matn", () {
    final game = _import('1. e4 e5 2. 0-0 1-0');
    expect(game.unreadable, 1);
    final short = _import('1. e4 e5 2. Nf3 Nc6 3. Bc4 Bc5 4. 0-0 1/2-1/2');
    expect(short.games.single.moves.last, 'O-O');
    expect(short.games.single.status, 'draw');
    expect(short.games.single.createdAt, _now);
    expect(short.games.single.speed, '');
  });

  test("PGN bo'lmagan matn", () {
    expect(_import('').games, isEmpty);
    expect(_import('').unreadable, 0);
    expect(_import("salom, bu o'yin emas").games, isEmpty);
    expect(_import("salom, bu o'yin emas").unreadable, 1);
    expect(_import('[FEN "axlat"]\n\n1. e4 1-0').unreadable, 1);
    expect(_import('[Variant "Duck"]\n\n1. e4 1-0').unreadable, 1);
  });

  test("boshqa pozitsiyadan boshlangan o'yin", () {
    final game = _import('''
[FEN "4k3/8/8/3q4/4P3/8/8/4K3 w - - 0 1"]
[Date "2025.??.??"]
[TimeControl "1/259200"]
[Result "1-0"]
[Termination "Ali won by resignation"]

1. exd5 1-0''').games.single;
    expect(game.variant, 'fromPosition');
    expect(game.speed, 'correspondence');
    expect(game.status, 'resign');
    expect(game.createdAt, DateTime(2025).toUtc());
    expect(replayGame(game), hasLength(2));
  });

  test("o'yinchi tanlansa, faqat uning o'yinlari o'z tomoni bilan", () {
    final import = _import('''
$_lichess
[White "Vali"]
[Black "Soli"]
[Result "1-0"]

1. e4 e5 2. Nf3 1-0
''');
    final me = import.players.first;
    expect(me.name, 'Vali');
    expect(me.games, 2);
    final games = import.gamesOf(me);
    expect(games.map((g) => g.ownSide), [Side.black, Side.white]);
    // Profil nomi boshqa bo'lsa ham tomoni to'g'ri, saqlangandan keyin ham.
    final saved = ChessGame.fromJson(
      jsonDecode(jsonEncode(games.first.toJson())) as Map<String, dynamic>,
    );
    expect(saved.sideOf('boshqa'), Side.black);
    expect(import.gamesOf(import.players[1]), hasLength(1));
  });

  test("ismsiz o'yinda tomon tanlanadi", () {
    final import = _import('1. e4 e5 2. Nf3 1-0');
    expect(import.players.map((p) => p.side), [Side.white, Side.black]);
    expect(import.gamesOf(import.players.last).single.ownSide, Side.black);
  });

  test("UTF-8 bo'lmagan fayl ham o'qiladi", () {
    expect(decodePgn(utf8.encode('Ўзбек')), 'Ўзбек');
    expect(decodePgn(latin1.encode('Müller')), 'Müller');
  });
}
