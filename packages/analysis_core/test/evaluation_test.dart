import 'dart:convert';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:test/test.dart';

void main() {
  group("Lichess tahlil qilgan haqiqiy o'yin", () {
    final json = jsonDecode(
      File('test/fixtures/q7ZvsdUF.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final analysis = (json['analysis'] as List).cast<Map<String, dynamic>>();
    final scores = [
      const Score.cp(15),
      for (final a in analysis) Score.cp(a['eval'] as int),
    ];

    test('yurish baholari mos keladi', () {
      for (var i = 0; i < analysis.length; i++) {
        final expected = (analysis[i]['judgment'] as Map?)?['name'] as String?;
        final actual = judgeMove(
          before: scores[i],
          after: scores[i + 1],
          mover: i.isEven ? Side.white : Side.black,
        );
        expect(actual?.name, expected?.toLowerCase(), reason: 'yurish $i');
      }
    });

    test('aniqlik foizi mos keladi', () {
      final accuracy = gameAccuracy(scores);
      int expected(String side) =>
          json['players'][side]['analysis']['accuracy'] as int;
      expect(accuracy.white!.round(), expected('white'));
      expect(accuracy.black!.round(), expected('black'));
    });
  });

  group('mat holatlari', () {
    Judgment? judge(Score before, Score after, [Side mover = Side.white]) =>
        judgeMove(before: before, after: after, mover: mover);

    test("mat berib qo'yish", () {
      expect(judge(const Score.cp(0), const Score.mate(-3)), Judgment.blunder);
      expect(
        judge(const Score.cp(-800), const Score.mate(-3)),
        Judgment.mistake,
      );
      expect(
        judge(const Score.cp(-1200), const Score.mate(-3)),
        Judgment.inaccuracy,
      );
      expect(
        judge(const Score.cp(0), const Score.mate(3), Side.black),
        Judgment.blunder,
      );
    });

    test("matni qo'ldan chiqarish", () {
      expect(judge(const Score.mate(2), const Score.cp(100)), Judgment.blunder);
      expect(judge(const Score.mate(2), const Score.cp(800)), Judgment.mistake);
      expect(
        judge(const Score.mate(2), const Score.cp(1200)),
        Judgment.inaccuracy,
      );
      expect(
        judge(const Score.mate(2), const Score.mate(-2)),
        Judgment.blunder,
      );
    });

    test("cho'zilgan yoki qo'yilgan mat jazolanmaydi", () {
      expect(judge(const Score.mate(2), const Score.mate(5)), isNull);
      expect(
        judge(const Score.mate(1), const Score.checkmate(winner: Side.white)),
        isNull,
      );
    });
  });

  test("UCI bahosi oqlar nuqtayi nazariga o'tadi", () {
    expect(Score.fromUci(cp: 50, turn: Side.white).cp, 50);
    expect(Score.fromUci(cp: 50, turn: Side.black).cp, -50);
    expect(Score.fromUci(mate: 3, turn: Side.black).mate, -3);
    expect(
      winPercent(Score.fromUci(mate: 0, turn: Side.black), Side.white),
      greaterThan(95),
    );
  });

  test("juda qisqa o'yin", () {
    expect(gameAccuracy(const [Score.cp(15)]).white, isNull);
    final one = gameAccuracy(const [Score.cp(15), Score.cp(20)]);
    expect(one.white, closeTo(100, 0.001));
    expect(one.black, isNull);
  });
}
