import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

/// Ilova o'rgatadigan debyutlar. Matnlari `l10n/opening_texts_*.dart` da.
enum OpeningLesson {
  italian(Side.white, 'e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 d6 O-O O-O', {
    2: ['f3e5'],
    4: ['c4f7'],
    5: ['c5f2'],
    6: ['c3d4'],
    7: ['f6e4'],
    8: ['d3e4'],
  }),
  spanish(Side.white, 'e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3', {
    2: ['f3e5'],
    3: ['c6e5'],
    4: ['b5c6', 'c6e5'],
    5: ['a6b5'],
    7: ['f6e4'],
    10: ['e1e4'],
    11: ['b5a4'],
    12: ['b3f7'],
    14: ['c3d4'],
  }),
  scotch(Side.white, 'e4 e5 Nf3 Nc6 d4 exd4 Nxd4 Nf6 Nc3 Bb4 Nxc6 bxc6 Bd3', {
    2: ['f3e5'],
    4: ['d4e5'],
    7: ['f6e4'],
    8: ['c3e4'],
    9: ['b4c3'],
    12: ['d3e4'],
  }),
  queensGambit(Side.white, 'd4 d5 c4 dxc4 e3 Nf6 Bxc4 e6 Nf3 c5 O-O', {
    2: ['c4d5'],
    4: ['f1c4'],
    6: ['c4f7'],
    9: ['c5d4'],
  }),
  london(Side.white, 'd4 d5 Bf4 Nf6 e3 e6 Nf3 c5 c3 Nc6 Nbd2 Bd6 Bg3 O-O Bd3', {
    4: ['e3d4'],
    6: ['f3e5'],
    7: ['c5d4'],
    8: ['c3d4'],
    11: ['d6f4'],
    14: ['d3h7'],
  }),
  english(
    Side.white,
    'c4 e5 Nc3 Nf6 g3 d5 cxd5 Nxd5 Bg2 Nb6 Nf3 Nc6 O-O Be7 d3',
    {
      0: ['c4d5'],
      2: ['c3d5'],
      5: ['d5c4'],
      8: ['g2d5'],
      10: ['f3e5'],
      14: ['c1e3'],
    },
  ),
  twoKnights(Side.black, 'e4 e5 Nf3 Nc6 Bc4 Nf6 d3 Be7 O-O O-O Re1 d6', {
    2: ['f3e5'],
    3: ['c6e5'],
    4: ['c4f7'],
    5: ['f6e4'],
    6: ['d3e4'],
    11: ['d6e5'],
  }),
  sicilian(Side.black, 'e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6 Be3 e5 Nb3 Be6', {
    1: ['c5d4'],
    3: ['d6e5'],
    4: ['d4c5'],
    7: ['f6e4'],
    8: ['c3e4'],
    9: ['a6b5'],
    11: ['e5d4'],
  }),
  french(Side.black, 'e4 e6 d4 d5 e5 c5 c3 Nc6 Nf3 Qb6 Be2 cxd4 cxd4 Nge7', {
    3: ['d5e4'],
    5: ['c5d4'],
    6: ['c3d4'],
    7: ['c6d4'],
    9: ['b6b2'],
    13: ['e7f5'],
  }),
  caroKann(
    Side.black,
    'e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5 Ng3 Bg6 Nf3 Nd7 Bd3 Bxd3 Qxd3 e6',
    {
      1: ['c6d5'],
      3: ['d5e4'],
      4: ['c3e4'],
      7: ['f5e4'],
      8: ['g3f5'],
      11: ['d7f6'],
      12: ['d3g6'],
    },
  ),
  scandinavian(
    Side.black,
    'e4 d5 exd5 Qxd5 Nc3 Qa5 d4 Nf6 Nf3 c6 Bc4 Bf5 O-O e6',
    {
      1: ['d5e4'],
      4: ['c3d5'],
      9: ['a5d8'],
      10: ['c4f7'],
      13: ['f8d6'],
    },
  ),
  queensGambitDeclined(
    Side.black,
    'd4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O Nf3 h6 Bh4 b6',
    {
      2: ['c4d5'],
      3: ['e6d5'],
      4: ['c3d5'],
      5: ['f6d5'],
      6: ['g5f6'],
      7: ['e7f6'],
      11: ['h6g5'],
      13: ['c8b7'],
    },
  ),
  slav(
    Side.black,
    'd4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4 Bf5 e3 e6 Bxc4 Bb4 O-O O-O',
    {
      2: ['c4d5'],
      3: ['c6d5'],
      6: ['c3d5'],
      8: ['a4b5'],
      9: ['f5e4'],
      10: ['f1c4'],
      13: ['b4c3'],
    },
  ),
  kingsIndian(
    Side.black,
    'd4 Nf6 c4 g6 Nc3 Bg7 e4 d6 Nf3 O-O Be2 e5 O-O Nc6 d5 Ne7',
    {
      1: ['f6e4'],
      6: ['e4d5'],
      7: ['d6e5'],
      11: ['e5d4'],
      13: ['c6d4'],
      14: ['d5c6'],
    },
  );

  const OpeningLesson(this.side, this._moves, this._arrows);

  /// Foydalanuvchi shu rangda o'ynaydi.
  final Side side;

  /// Asosiy yo'l, SAN.
  final String _moves;

  /// Yurishdan keyin ko'rsatiladigan chiziqlar, yurish tartibi bo'yicha.
  final Map<int, List<String>> _arrows;

  /// Ro'yxatdagi kichik doska: debyut tanib olinadigan joy.
  Position get face => steps[math.min(5, _moves.split(' ').length) - 1].after;

  List<OpeningStep> get steps => lessonSteps(Chess.initial, _moves, _arrows);
}

/// [start] dan [moves] (SAN) bo'yicha dars qadamlari.
List<OpeningStep> lessonSteps(
  Position start,
  String moves,
  Map<int, List<String>> arrows,
) {
  final steps = <OpeningStep>[];
  var position = start;
  for (final (i, san) in moves.split(' ').indexed) {
    final move = position.parseSan(san)! as NormalMove;
    final next = position.playUnchecked(move);
    steps.add(
      OpeningStep(
        before: position,
        move: move,
        san: san,
        after: next,
        arrows: _parseArrows(arrows[i] ?? const []),
      ),
    );
    position = next;
  }
  return steps;
}

/// Darsdagi bitta yurish.
class OpeningStep {
  const OpeningStep({
    required this.before,
    required this.move,
    required this.san,
    required this.after,
    required this.arrows,
  });

  final Position before;
  final NormalMove move;
  final String san;
  final Position after;
  final List<(Square, Square)> arrows;

  /// `3. Bc4` yoki `3... Bc5`.
  String get title =>
      '${before.fullmoves}${before.turn == Side.white ? '.' : '...'} $san';
}

/// Har qanday debyutga tegishli qoidalar, har biri bitta holatda.
enum OpeningRule {
  centre('rnbqkbnr/pppppppp/8/8/3PP3/8/PPP2PPP/RNBQKBNR b KQkq - 0 1', [
    'e4d5',
    'e4f5',
    'd4c5',
    'd4e5',
  ]),
  develop(
    'r1bqk1nr/pppp1ppp/2n5/2b1p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4',
    ['g1f3', 'f1c4', 'b8c6', 'f8c5'],
  ),
  castle(
    'r1bq1rk1/pppp1ppp/2n2n2/2b1p3/2B1P3/3P1N2/PPP2PPP/RNBQ1RK1 w - - 1 6',
    ['e1g1', 'e8g8'],
  ),
  queenLater(
    'r1bqkb1r/pppp1p1p/2n2np1/4p3/2B1P3/5Q2/PPPP1PPP/RNB1K1NR w KQkq - 2 5',
    ['d1h5', 'h5f3'],
  ),
  oneMove('r1bqkbnr/pppp1ppp/8/8/2BpP3/8/PPPP1PPP/RNBQ1RK1 b kq - 1 5', [
    'b8c6',
    'c6d4',
  ]),
  safety('r1bqkbnr/pppp1ppp/2n5/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR b KQkq - 3 3', [
    'h5f7',
    'c4f7',
  ]);

  const OpeningRule(this.fen, this._arrows);

  final String fen;
  final List<String> _arrows;

  List<(Square, Square)> get arrows => _parseArrows(_arrows);
}

List<(Square, Square)> _parseArrows(List<String> arrows) => [
  for (final a in arrows)
    (Square.fromName(a.substring(0, 2)), Square.fromName(a.substring(2))),
];
