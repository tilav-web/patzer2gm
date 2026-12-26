import 'dart:math' as math;

import 'package:dartchess/dartchess.dart' show Side;

/// Pozitsiya bahosi, doim oqlar nuqtayi nazaridan.
///
/// UCI dvijoklari bahoni yuradigan tomon nuqtayi nazaridan beradi, shuning
/// uchun ularning natijasi [Score.fromUci] orqali o'tkaziladi.
class Score {
  const Score.cp(int this.cp) : mate = null, _whiteMates = false;

  /// [moves] musbat bo'lsa oqlar, manfiy bo'lsa qoralar mat qiladi.
  const Score.mate(int moves)
    : assert(moves != 0, 'Tugagan mat uchun Score.checkmate ishlating'),
      cp = null,
      mate = moves,
      _whiteMates = moves > 0;

  /// Doskada mat turibdi.
  const Score.checkmate({required Side winner})
    : cp = null,
      mate = 0,
      _whiteMates = winner == Side.white;

  /// `info score cp|mate` qiymatini oqlar nuqtayi nazariga o'tkazadi.
  factory Score.fromUci({int? cp, int? mate, required Side turn}) {
    final sign = turn == Side.white ? 1 : -1;
    if (cp != null) return Score.cp(cp * sign);
    if (mate == null) throw ArgumentError('cp yoki mate berilishi kerak');
    if (mate == 0) return Score.checkmate(winner: turn.opposite);
    return Score.mate(mate * sign);
  }

  final int? cp;
  final int? mate;
  final bool _whiteMates;

  /// Mat ±1000 santipiyon deb olinadi, oddiy baho ham shu chegarada qoladi.
  int get cappedCp {
    final value = cp;
    if (value == null) return _whiteMates ? 1000 : -1000;
    return value.clamp(-1000, 1000);
  }

  /// `+1.25`, `-0.40`, `M3`, `-M2` ko'rinishida.
  String get text {
    final value = cp;
    if (value != null) {
      return '${value > 0 ? '+' : ''}${(value / 100).toStringAsFixed(2)}';
    }
    if (mate == 0) return _whiteMates ? '1-0' : '0-1';
    return '${_whiteMates ? '' : '-'}M${mate!.abs()}';
  }

  bool isMateFor(Side side) =>
      mate != null && _whiteMates == (side == Side.white);

  int _cpFor(Side side) => (cp ?? 0) * (side == Side.white ? 1 : -1);
}

enum Judgment { inaccuracy, mistake, blunder }

/// Santipiyondan yutish imkoniyati, -1..+1.
double winningChances(int cp) => 2 / (1 + math.exp(-0.00368208 * cp)) - 1;

/// [side] uchun yutish ehtimoli, 0..100.
double winPercent(Score score, Side side) {
  final white = 50 + 50 * winningChances(score.cappedCp);
  return side == Side.white ? white : 100 - white;
}

/// [mover] yurishining bahosi. Yaxshi yurish uchun `null`.
///
/// Qoidalar Lichess'ning `Advice.scala` fayliga mos.
Judgment? judgeMove({
  required Score before,
  required Score after,
  required Side mover,
}) {
  if (before.cp != null && after.cp != null) {
    final loss =
        winningChances(before._cpFor(mover)) -
        winningChances(after._cpFor(mover));
    if (loss >= 0.3) return Judgment.blunder;
    if (loss >= 0.2) return Judgment.mistake;
    if (loss >= 0.1) return Judgment.inaccuracy;
    return null;
  }

  // Majburiy mat berib qo'yildi.
  if (before.cp != null && after.isMateFor(mover.opposite)) {
    final previous = before._cpFor(mover);
    if (previous < -999) return Judgment.inaccuracy;
    if (previous < -700) return Judgment.mistake;
    return Judgment.blunder;
  }

  // Majburiy mat qo'ldan chiqdi.
  if (before.isMateFor(mover) && !after.isMateFor(mover)) {
    final current = after._cpFor(mover);
    if (current > 999) return Judgment.inaccuracy;
    if (current > 700) return Judgment.mistake;
    return Judgment.blunder;
  }
  return null;
}

/// Bitta yurish aniqligi, 0..100. Qiymatlar yurgan tomonning yutish foizi.
double moveAccuracy(double before, double after) {
  if (after >= before) return 100;
  final raw =
      103.1668100711649 * math.exp(-0.04354415386753951 * (before - after)) -
      3.166924740191411 +
      1;
  return raw.clamp(0, 100).toDouble();
}

/// O'yin aniqligi. [scores] boshlang'ich pozitsiya va har bir yurishdan
/// keyingi bahodan iborat. Tomon yurish qilmagan bo'lsa, qiymati `null`.
({double? white, double? black}) gameAccuracy(
  List<Score> scores, {
  Side firstMover = Side.white,
}) {
  if (scores.length < 2) return (white: null, black: null);

  final percents = [for (final s in scores) winPercent(s, Side.white)];
  final window = ((percents.length - 1) ~/ 10).clamp(2, 8);
  final first = percents.sublist(0, window);
  final weights = [
    for (var i = 0; i < window - 2; i++) _weight(first),
    for (var i = 0; i + window <= percents.length; i++)
      _weight(percents.sublist(i, i + window)),
  ];

  double? accuracyOf(Side side) {
    var weighted = 0.0, weightSum = 0.0, inverseSum = 0.0;
    var count = 0;
    for (var i = side == firstMover ? 0 : 1; i + 1 < scores.length; i += 2) {
      final accuracy = moveAccuracy(
        winPercent(scores[i], side),
        winPercent(scores[i + 1], side),
      );
      weighted += accuracy * weights[i];
      weightSum += weights[i];
      inverseSum += 1 / math.max(1, accuracy);
      count++;
    }
    if (count == 0) return null;
    return (weighted / weightSum + count / inverseSum) / 2;
  }

  return (white: accuracyOf(Side.white), black: accuracyOf(Side.black));
}

double _weight(List<double> values) {
  final mean = values.reduce((a, b) => a + b) / values.length;
  final variance =
      values.fold(0.0, (sum, v) => sum + (v - mean) * (v - mean)) /
      values.length;
  return math.sqrt(variance).clamp(0.5, 12).toDouble();
}
