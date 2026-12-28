import 'dart:math' as math;

import 'package:dartchess/dartchess.dart' show Side;

import 'chess_game.dart';
import 'game_replay.dart';

/// Yurish qanday sur'atda qilingani.
enum Pace {
  /// Vaqt yetarli bo'lsa ham juda tez.
  rushed,
  normal,

  /// Odatdagidan ancha uzoq o'ylangan.
  long,

  /// Vaqt tanqisligida, qancha o'ylangani ahamiyatsiz.
  low,
}

/// Foydalanuvchining bitta yurishiga ketgan vaqt.
class MoveTime {
  const MoveTime({
    required this.ply,
    required this.number,
    required this.san,
    required this.spent,
    required this.left,
  });

  final int ply;

  /// O'yin yozuvidagi yurish raqami.
  final int number;
  final String san;
  final Duration spent;

  /// O'ylashni boshlaganda qolgan vaqt.
  final Duration left;
}

/// Bitta o'yinda foydalanuvchi vaqtini qanday sarflagani.
class TimeUse {
  const TimeUse({
    required this.start,
    required this.increment,
    required this.moves,
  });

  static const none = TimeUse(
    start: Duration.zero,
    increment: Duration.zero,
    moves: [],
  );

  factory TimeUse.of({
    required ChessGame game,
    required Side side,
    required List<GameStep> steps,
  }) {
    final own = [
      for (var i = 1; i < steps.length; i++)
        if (steps[i].mover == side)
          if (steps[i].clock case final clock?) (ply: i, clock: clock),
    ];
    if (game.speed == 'correspondence' ||
        own.length < 2 ||
        own.first.clock == Duration.zero) {
      return none;
    }
    final increment = game.increment ?? _guessIncrement(steps);
    return TimeUse(
      // Birinchi yurishdan keyingi vaqt boshlang'ich vaqtga deyarli teng.
      start: own.first.clock,
      increment: increment,
      moves: [
        for (var i = 1; i < own.length; i++)
          MoveTime(
            ply: own[i].ply,
            number: steps[own[i].ply - 1].position.fullmoves,
            san: steps[own[i].ply].san!,
            // Raqib vaqt qo'shib bergan bo'lsa, ayirma manfiy chiqadi.
            spent: _atLeastZero(own[i - 1].clock - own[i].clock + increment),
            left: own[i - 1].clock,
          ),
      ],
    );
  }

  /// Sayt aytmagan bo'lsa: darhol yurilganda soat qo'shimcha vaqtcha oshadi.
  static Duration _guessIncrement(List<GameStep> steps) {
    var most = Duration.zero;
    for (var i = 3; i < steps.length; i++) {
      final now = steps[i].clock, before = steps[i - 2].clock;
      if (now != null && before != null && now - before > most) {
        most = now - before;
      }
    }
    return most;
  }

  static Duration _atLeastZero(Duration d) => d.isNegative ? Duration.zero : d;

  /// O'yin shuncha yurishga cho'ziladi deb olinadi.
  static const _expectedMoves = 40;

  /// Bir yurishga to'g'ri keladigan vaqtdan shuncha marta kam yoki ko'p.
  static const _rushedPart = 3;
  static const _longTimes = 3;
  static const _lowShare = 0.1;

  /// Bungacha yurishlar yoddan tez qilinadi va sur'atni o'lchashga yaramaydi.
  static const _openingMoves = 10;

  final Duration start;
  final Duration increment;

  /// Birinchisidan tashqari hamma yurishlari: undan oldin soat yurmaydi.
  final List<MoveTime> moves;

  Duration get _share => start ~/ _expectedMoves + increment;

  /// O'yin boshidan keyingi yurishlar.
  Iterable<MoveTime> get counted =>
      moves.where((m) => m.number > _openingMoves);

  bool isLong(MoveTime move) => move.spent >= _share * _longTimes;

  Pace paceOf(MoveTime move) =>
      move.left.inMilliseconds < start.inMilliseconds * _lowShare
      ? Pace.low
      : move.spent < _share ~/ _rushedPart
      ? Pace.rushed
      : isLong(move)
      ? Pace.long
      : Pace.normal;

  Map<String, Object?> toJson() => {
    'start': start.inMilliseconds,
    'increment': increment.inMilliseconds,
    'moves': [
      for (final m in moves)
        [m.ply, m.number, m.san, m.spent.inMilliseconds, m.left.inMilliseconds],
    ],
  };

  /// Yo'q yoki buzilgan yozuv uchun `null`.
  static TimeUse? tryParse(Object? json) {
    if (json case {
      'start': final int start,
      'increment': final int increment,
      'moves': final List<Object?> moves,
    }) {
      return TimeUse(
        start: Duration(milliseconds: math.max(0, start)),
        increment: Duration(milliseconds: increment),
        moves: [
          for (final move in moves)
            if (move case [
              final int ply,
              final int number,
              final String san,
              final int spent,
              final int left,
            ])
              MoveTime(
                ply: ply,
                number: number,
                san: san,
                spent: Duration(milliseconds: spent),
                left: Duration(milliseconds: left),
              ),
        ],
      );
    }
    return null;
  }
}
