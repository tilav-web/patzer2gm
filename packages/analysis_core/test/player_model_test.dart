import 'dart:convert';
import 'dart:math';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:test/test.dart';

/// Hamma yurishga baho beradi: birinchisi eng yaxshi, keyingisi [step]
/// santipiyonga yomonroq.
class _Engine implements ChessEngine {
  _Engine(this.step);

  final int step;
  int asked = 0;

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    asked++;
    return linesFor(
      Position.setupPosition(Rule.chess, Setup.parseFen(initialFen)),
      step,
    ).take(multiPv).toList();
  }

  @override
  void stop() {}

  @override
  Future<void> dispose() async {}
}

List<EngineLine> linesFor(Position position, int step) {
  final sign = position.turn == Side.white ? 1 : -1;
  return [
    for (final (i, move) in [
      for (final MapEntry(key: from, value: to) in position.legalMoves.entries)
        for (final square in to.squares) NormalMove(from: from, to: square),
    ].indexed)
      EngineLine(score: Score.cp(-i * step * sign), depth: 1, pv: [move.uci]),
  ];
}

void main() {
  var count = 0;
  ChessGame game(
    String moves, {
    String white = 'Dost',
    String black = 'Begona',
    String variant = 'standard',
    String status = 'resign',
  }) => ChessGame(
    id: 'g${++count}',
    variant: variant,
    speed: 'blitz',
    rated: true,
    status: status,
    createdAt: DateTime.utc(2026, 1, 1, count),
    white: ChessPlayer(name: white),
    black: ChessPlayer(name: black),
    moves: moves.split(' '),
  );
  Move move(String uci) => Move.parse(uci)!;

  group('debyut', () {
    test("faqat o'zining yurishlari, soni bilan eslanadi", () {
      final model = PlayerModel(
        username: 'dost',
        games: [
          game('e4 e5 Nf3'),
          game('e4 c5'),
          game('d4 d5'),
          game('c4 c5', white: 'Begona', black: 'Dost'),
          game('a4 a5', variant: 'atomic'),
          game('b4 b5', status: 'aborted'),
        ],
      );
      expect(model.knownMoves(Chess.initial), {
        move('e2e4'): 2,
        move('d2d4'): 1,
      });
      final afterE4 = Chess.initial.playUnchecked(move('e2e4'));
      expect(model.knownMoves(afterE4), isEmpty, reason: 'raqib yurishi');
      expect(model.recall(afterE4, Random(1)), isNull);
      final afterC4 = Chess.initial.playUnchecked(move('c2c4'));
      expect(model.recall(afterC4, Random(1)), move('c7c5'));

      final random = Random(1);
      final picked = [
        for (var i = 0; i < 300; i++) model.recall(Chess.initial, random),
      ];
      expect(
        picked.where((m) => m == move('e2e4')).length,
        inInclusiveRange(170, 230),
      );
    });

    test("foydalanuvchiga qarshi o'ynagani ko'proq hisoblanadi", () {
      final model = PlayerModel(
        username: 'Dost',
        rival: 'men',
        games: [
          game('e4 e5'),
          game('d4 d5', black: 'Men'),
        ],
      );
      final known = model.knownMoves(Chess.initial);
      expect(known[move('d2d4')], greaterThan(known[move('e2e4')]!));
    });

    test("rokirovka boshqa yurishlar kabi yoziladi", () {
      final model = PlayerModel(
        username: 'Dost',
        games: [game('e4 e5 Nf3 Nc6 Bc4 Bc5 O-O')],
      );
      final before = replayGame(game('e4 e5 Nf3 Nc6 Bc4 Bc5')).last.position;
      final castling = model.recall(before, Random(1))!;
      expect(castling, before.normalizeMove(castling));
      expect(before.isLegal(castling), isTrue);
    });
  });

  group('kuchi', () {
    final steps = replayGame(
      game('e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 d6 a4 a6 h3 h6 b4 Ba7 Qb3 Qe7'),
    );
    final options = MoveOptions.of(steps, linesFor(steps.last.position, 40));

    /// Har safar [index] yurishni tanlagan o'yinchi.
    PlayerSkill always(int Function(int i) index) => PlayerSkill.learn([
      for (var i = 0; i < 60; i++)
        StudiedMove(
          options: options,
          played: index(i),
          phase: GamePhase.middlegame,
          mistake: options.lost[index(i)] >= StudiedMove.mistakeLoss
              ? ReasonKind.pieceLost
              : null,
        ),
    ]);
    double loses(PlayerSkill skill) {
      var sum = 0.0;
      for (final (i, chance) in skill.probabilities(options).indexed) {
        sum += chance * options.lost[i];
      }
      return sum;
    }

    test("kuchli o'yinchi kam, kuchsizi ko'p yo'qotadi", () {
      final strong = always((_) => 0);
      final weak = always((i) => i % options.moves.length);
      expect(loses(strong), lessThan(loses(PlayerSkill.typical)));
      expect(loses(weak), greaterThan(loses(PlayerSkill.typical)));
      expect(strong.kinds, isEmpty);
      expect(strong.phases[GamePhase.middlegame], (moves: 60, mistakes: 0));
      expect(weak.kinds[ReasonKind.pieceLost], greaterThan(0));
      expect(
        weak.kinds[ReasonKind.pieceLost],
        weak.phases[GamePhase.middlegame]!.mistakes,
      );
      final chances = strong.probabilities(options);
      expect(chances.fold(0.0, (a, b) => a + b), closeTo(1, 1e-9));
    });

    test("ma'lumot bo'lmasa odatiy kuch, saqlanib tiklanadi", () {
      expect(
        PlayerSkill.learn(const []).probabilities(options),
        PlayerSkill.typical.probabilities(options),
      );
      final weak = always((i) => i % options.moves.length);
      final restored = PlayerSkill.tryParse(weak.toJson())!;
      expect(restored.probabilities(options), weak.probabilities(options));
      expect(restored.samples, 60);
      expect(restored.phases, weak.phases);
      expect(restored.kinds, weak.kinds);
      expect(PlayerSkill.tryParse({'strength': <num>[]}), isNull);
    });

    test("notanish pozitsiyada qonuniy yurish tanlanadi", () {
      final model = PlayerModel(username: 'Dost', games: const []);
      final position = steps.last.position;
      final lines = linesFor(position, 40);
      for (var seed = 0; seed < 50; seed++) {
        final chosen = model.improvise(steps, lines, Random(seed))!;
        expect(position.isLegal(chosen), isTrue);
      }
      expect(model.improvise(steps, const [], Random(1)), isNull);
    });

    test("yutilgan o'yinni matga olib boradi", () {
      final model = PlayerModel(username: 'Dost', games: const []);
      final won = [
        GameStep(
          position: Position.setupPosition(
            Rule.chess,
            Setup.parseFen('8/8/8/4k3/8/8/P7/R3K3 w - - 0 1'),
          ),
        ),
      ];
      // Hammasi yutuq: foizi bir xil.
      final lines = [
        for (final uci in ['a1d1', 'a1b1', 'a1c1', 'a2a3', 'e1e2', 'e1d2'])
          EngineLine(score: const Score.mate(9), depth: 9, pv: [uci]),
      ];
      final random = Random(1);
      final best = [
        for (var i = 0; i < 200; i++) model.improvise(won, lines, random),
      ].where((m) => m == move('a1d1')).length;
      expect(best, greaterThan(150));
    });

    test("farzin o'rniga rux tanlamaydi", () {
      final model = PlayerModel(username: 'Dost', games: const []);
      final steps = [
        GameStep(
          position: Position.setupPosition(
            Rule.chess,
            Setup.parseFen('3rr2k/P5pp/8/8/8/8/6PP/3RR2K w - - 0 1'),
          ),
        ),
      ];
      final lines = [
        for (final uci in ['a7a8q', 'a7a8r', 'a7a8n'])
          EngineLine(score: const Score.cp(0), depth: 9, pv: [uci]),
      ];
      for (var seed = 0; seed < 40; seed++) {
        expect(model.improvise(steps, lines, Random(seed)), move('a7a8q'));
      }
    });

    test("himoyasiz donani olish berib qo'yishdan ko'proq tashlanadi", () {
      Position at(String fen) =>
          Position.setupPosition(Rule.chess, Setup.parseFen(fen));
      final position = at('4k3/8/2p5/3n4/8/8/8/3QK3 w - - 0 1');
      expect(
        moveAppealOf(position, 'd1a4'),
        greaterThan(moveAppealOf(position, 'd1d5')),
      );
      final free = at('4k3/8/8/3n4/8/8/8/3QK3 w - - 0 1');
      expect(
        moveAppealOf(free, 'd1d5'),
        greaterThan(moveAppealOf(free, 'd1a4')),
      );
    });

    test("faqat o'z yurishlari va yoddan qilinmaganlari o'rganiladi", () async {
      final long = [for (final s in steps.skip(1)) s.san!].join(' ');
      final study = SkillStudy(
        username: 'Dost',
        games: [game(long), game('e4 e5')],
      );
      // 13-, 15- va 17-yurishlar: oqlarniki.
      expect(study.length, 3);
      final engine = _Engine(40);
      for (var i = 0; i < study.length; i++) {
        final studied = await study.examine(
          i,
          engine,
          const Duration(milliseconds: 1),
        );
        expect(studied!.options.moves[studied.played], isNotNull);
        expect(studied.phase, GamePhase.opening);
      }
      expect(engine.asked, greaterThanOrEqualTo(3));

      // Diskdan qaytgani ham xuddi shu kuchni beradi.
      final moves = [
        for (var i = 0; i < study.length; i++)
          (await study.examine(i, engine, Duration.zero))!,
      ];
      final saved = SavedStudy(studyId: study.id, next: 3, moves: moves);
      final json = jsonDecode(jsonEncode(saved.toJson())) as Map;
      final restored = SavedStudy.tryParse(json)!;
      expect(restored.studyId, study.id);
      final wanted = PlayerSkill.learn(moves).toJson();
      final found = PlayerSkill.learn(restored.moves).toJson();
      expect(found['phases'], wanted['phases']);
      expect(found['kinds'], wanted['kinds']);
      for (final (i, value) in (found['strength'] as List<double>).indexed) {
        expect(value, closeTo((wanted['strength'] as List<double>)[i], 0.01));
      }
      expect(SavedStudy.tryParse({...json, 'next': 1}), isNull);
      expect(
        SkillStudy(username: 'Dost', games: [game(long)], size: 2).id,
        isNot(study.id),
      );
      expect(
        SkillStudy(username: 'Dost', games: [game(long)], size: 2).length,
        2,
      );
    });
  });
}

double moveAppealOf(Position position, String uci) => MoveOptions.of(
  [GameStep(position: position)],
  [
    EngineLine(score: const Score.cp(0), depth: 1, pv: [uci]),
  ],
).appeal.single;
