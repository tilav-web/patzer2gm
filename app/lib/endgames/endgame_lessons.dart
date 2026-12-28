import 'package:dartchess/dartchess.dart';

import '../openings/opening_lessons.dart';

/// Mashqda nimaga erishish kerak.
enum EndgameGoal {
  mate,

  /// Mat shart emas: farzin chiqarish yoki raqibni yolg'iz qoldirish yetarli.
  win,

  /// Kuchliroq raqibga yutqazmaslik.
  draw,
}

/// Ilova o'rgatadigan endshpillar, osonidan qiyiniga. Matnlari
/// `l10n/endgame_texts_*.dart` da. Hamma yo'llar Stockfish bilan tekshirilgan.
enum EndgameLesson {
  ladder(
    EndgameGoal.mate,
    '8/8/8/4k3/8/8/6K1/R6R w - - 0 1',
    'Ra4 Kd5 Rh5+ Kc6 Ra6+ Kb7 Rg6 Kc7 Rh7+ Kd8 Rg8#',
    {
      0: ['a4h4'],
      2: ['h5a5'],
      4: ['a6h6'],
      8: ['h7a7'],
    },
  ),
  queenMate(
    EndgameGoal.mate,
    '8/8/6k1/8/8/5K2/8/4Q3 w - - 0 1',
    'Qe5 Kf7 Qd6 Kg7 Qe6 Kh7 Qf6 Kg8 Qe7 Kh8 Kf4 Kg8 Kg5 Kh8 Kg6 Kg8 Qg7#',
    {
      8: ['e7h7'],
    },
  ),
  rookMate(
    EndgameGoal.mate,
    '8/6k1/8/4K3/8/8/8/1R6 w - - 0 1',
    'Rb6 Kf7 Kf5 Kg7 Kg5 Kh7 Ra6 Kg7 Ra7+ Kg8 Kg6 Kh8 Ra8#',
    {
      0: ['b6h6'],
      8: ['a7h7'],
    },
  ),
  pawnSquare(
    EndgameGoal.win,
    '8/8/8/5k2/P7/8/8/6K1 w - - 0 1',
    'a5 Ke6 a6 Kd7 a7 Kc7 a8=Q',
    {
      0: ['a5a8'],
    },
  ),
  opposition(
    EndgameGoal.win,
    '8/3k4/8/8/3K4/3P4/8/8 w - - 0 1',
    'Kd5 Ke7 Kc6 Ke6 d4 Ke7 d5 Kd8 Kd6 Kc8 Ke7 Kc7 d6+ Kc8 d7+ Kb7 d8=Q',
    {
      8: ['d6c7', 'd6d7', 'd6e7'],
      10: ['e7d7', 'e7d8'],
    },
  ),
  pawnDefence(
    EndgameGoal.draw,
    '8/8/8/3k4/3P4/3K4/8/8 b - - 0 1',
    'Kd6 Ke4 Ke6 d5+ Kd6 Kd4 Kd7 Ke5 Ke7 d6+ Kd7 Kd5 Kd8 Ke6 Ke8 d7+ Kd8 Kd6',
    {},
  ),
  queenVersusPawn(
    EndgameGoal.win,
    '8/8/8/1K6/8/8/3pk3/7Q w - - 0 1',
    'Qe4+ Kf2 Qd3 Ke1 Qe3+ Kd1 Kc4 Kc2 Qc3+ Kd1 Kd3 Ke1 Qxd2+',
    {
      2: ['d3d2'],
      6: ['c4d3'],
    },
  ),
  lucena(
    EndgameGoal.win,
    '1K6/1P1k4/8/8/8/8/r7/2R5 w - - 0 1',
    'Rd1+ Ke7 Rd4 Ra1 Kc7 Rc1+ Kb6 Rb1+ Kc6 Rc1+ Kb5 Rb1+ Rb4 Rxb4+ Kxb4 '
        'Kd7 b8=Q',
    {
      2: ['d4b4'],
      12: ['b4b1'],
    },
  ),
  philidor(
    EndgameGoal.draw,
    '4k3/7R/8/3KP3/8/8/r7/8 b - - 0 1',
    'Ra6 Rb7 Rg6 e6 Rg1 Kd6 Rd1+ Ke5 Re1+ Kf6 Rf1+',
    {
      0: ['a6h6'],
      4: ['g1g8'],
    },
  );

  const EndgameLesson(this.goal, this.fen, this._moves, this._arrows);

  final EndgameGoal goal;
  final String fen;

  /// Namuna yo'l, SAN.
  final String _moves;

  /// Yurishdan keyin ko'rsatiladigan chiziqlar, yurish tartibi bo'yicha.
  final Map<int, List<String>> _arrows;

  Position get start => Chess.fromSetup(Setup.parseFen(fen));

  /// Foydalanuvchi shu rangda o'ynaydi va birinchi bo'lib yuradi.
  Side get side => start.turn;

  List<OpeningStep> get steps => lessonSteps(start, _moves, _arrows);
}
