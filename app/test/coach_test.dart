import 'dart:math';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' hide File;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/coach_controller.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/game_analysis.dart';
import 'package:patzer2gm/l10n/language.dart';
import 'package:patzer2gm/screens/coach_screen.dart';
import 'package:patzer2gm/strong_net.dart';

EngineLine line(Score score, String pv) =>
    EngineLine(score: score, depth: 20, pv: pv.split(' '));

/// Yozilgan pozitsiyalarga tayyor javob, qolganiga teng baho.
class _Engine implements ChessEngine {
  _Engine(this.answers);

  final Map<String, EngineLine> answers;
  final asked = <String>[];
  int stops = 0;
  bool disposed = false;
  bool broken = false;

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    asked.add(moves.join(' '));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (broken || disposed) throw const EngineException('uzildi');
    return [
      answers[moves.join(' ')] ??
          line(const Score.cp(0), turn == Side.white ? 'b1c3' : 'b8c6'),
    ];
  }

  @override
  void stop() => stops++;

  @override
  Future<void> dispose() async => disposed = true;
}

const _times = CoachTimes(
  ponder: Duration(milliseconds: 5),
  minPonder: Duration.zero,
  reply: Duration(milliseconds: 5),
  pause: Duration(milliseconds: 5),
);

/// `1. f3 e5 2. g4??` va undan keyingi mat.
Map<String, EngineLine> _foolsMate() => {
  '': line(const Score.cp(20), 'e2e4 e7e5'),
  'f2f3': line(const Score.cp(-20), 'e7e5 e2e4'),
  'f2f3 e7e5': line(const Score.cp(-20), 'e2e4 b8c6'),
  'f2f3 e7e5 g2g4': line(const Score.mate(-1), 'd8h4'),
};

AppServices _services(List<ChessEngine?> engines) {
  var opened = 0;
  return AppServices(
    clients: [],
    engineFactory: ({netPath, gentle = false}) async =>
        engines[min(opened++, engines.length - 1)],
    store: AppStore(MemoryStorage()),
    strongNet: StrongNet(
      directory: null,
      sources: const [],
      size: 1,
      sha256Hex: '',
    ),
    readDevice: () async => const DeviceStatus(),
  );
}

void main() {
  Move move(String uci) => Move.parse(uci)!;

  Future<void> settle(CoachController c, CoachPhase phase) async {
    for (var i = 0; i < 200 && c.phase != phase; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(c.phase, phase);
  }

  CoachController start(ChessEngine? engine, {Side side = Side.white}) {
    final c = CoachController(
      services: _services([engine]),
      game: CoachGame(side: side),
      times: _times,
      random: Random(1),
    );
    addTearDown(c.dispose);
    return c;
  }

  test("xatoda to'xtab ogohlantiradi, qaytarilsa davom etadi", () async {
    final engine = _Engine(_foolsMate());
    final c = start(engine);
    await c.play(move('f2f3'));
    await settle(c, CoachPhase.thinking);
    expect(c.game.moves, ['f2f3', 'e7e5']);

    await c.play(move('g2g4'));
    expect(c.phase, CoachPhase.warned);
    expect(c.game.moves, hasLength(2));
    expect(c.board.move, move('g2g4'));
    expect(c.verdict!.review.replyMove, move('d8h4'));

    c.rethink();
    expect(c.phase, CoachPhase.thinking);
    expect(c.rejected, isNotNull);
    expect(c.board.position.fen, c.game.position.fen);

    // O'sha xato yana yurilsa, dvijok qayta so'ralmaydi.
    final asked = engine.asked.length;
    await c.play(move('g2g4'));
    expect(c.phase, CoachPhase.warned);
    expect(engine.asked, hasLength(asked));
    expect(c.game.warnings, hasLength(1));

    c.rethink();
    await c.play(move('e2e4'));
    await settle(c, CoachPhase.thinking);
    expect(c.game.moves, ['f2f3', 'e7e5', 'e2e4', 'b8c6']);
    expect(c.rejected, isNull);
  });

  test("baribir yurilsa, aytganini bajaradi va o'yin tugaydi", () async {
    final c = start(_Engine(_foolsMate()));
    await c.play(move('f2f3'));
    await settle(c, CoachPhase.thinking);
    await c.play(move('g2g4'));
    await c.insist();
    expect(c.phase, CoachPhase.over);
    expect(c.game.winner, Side.black);
    expect(c.game.moves.last, 'd8h4');

    c.takeBack();
    expect(c.phase, CoachPhase.thinking);
    expect(c.game.moves, ['f2f3', 'e7e5']);
  });

  test("o'yin saqlanadi, tanbeh mashqqa aylanadi", () async {
    final services = _services([_Engine(_foolsMate()), _Engine(_foolsMate())]);
    final store = services.store;
    await store.logIn(const ChessProfile(username: 'Men', gameCount: 1));
    CoachController open(CoachGame game) =>
        CoachController(services: services, game: game, times: _times);
    var c = open(CoachGame(side: Side.white));
    await Future<void>.delayed(Duration.zero);
    expect(store.coachGame, isNull);
    await c.play(move('f2f3'));
    await settle(c, CoachPhase.thinking);
    await c.play(move('g2g4'));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final id = c.game.id;
    final exercise = store.exercisesOf(id).single;
    expect(exercise.playedMove, move('g2g4'));
    expect(exercise.bestMove, move('e2e4'));
    // Mashqdagi natija keyingi tanbehlarda yo'qolmaydi, statistika esa toza.
    expect(store.stats.games, isEmpty);
    expect(await store.gamesWithoutTraining(), isEmpty);
    c.dispose();

    // Ilova qayta ochildi.
    await store.logIn(const ChessProfile(username: 'Boshqa', gameCount: 1));
    expect(store.coachGame, isNull);
    await store.logIn(const ChessProfile(username: 'Men', gameCount: 1));
    expect(store.coachGame!.moves, ['f2f3', 'e7e5']);
    expect(store.coachGame!.warnings, hasLength(1));

    c = open(store.coachGame!);
    addTearDown(() => c.dispose());
    await c.play(move('g2g4'));
    await c.insist();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(store.coachGame, isNull);
    expect(store.coachGames().single.id, id);
    expect(store.coachGames().single.moves.last, 'Qh4#');

    c.takeBack();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(store.coachGame!.moves, hasLength(2));
    expect(store.coachGames(), isEmpty);
  });

  test("ustoz bilan o'yin tahlili mashq va statistikaga tegmaydi", () async {
    final store = AppStore(MemoryStorage());
    await store.logIn(const ChessProfile(username: 'Men', gameCount: 1));
    final game = CoachGame(side: Side.white);
    for (final uci in ['f2f3', 'e7e5', 'g2g4', 'd8h4']) {
      game.reply(move(uci));
    }
    await saveGame(
      store,
      game: game.toGame(username: 'Men'),
      side: Side.white,
      analyzer: GameAnalyzer(steps: game.steps),
    );
    await store.loadTraining();
    expect(store.stats.games, isEmpty);
    expect(await store.gamesWithoutTraining(), isEmpty);
  });

  test("yordam avval donani, keyin yurishni ko'rsatadi", () async {
    final c = start(_Engine(_foolsMate()));
    expect(c.advice, isNull);
    final asking = c.askHelp();
    expect(c.isHelpComing, isTrue);
    await asking;
    expect(c.help, 1);
    expect(c.advice, move('e2e4'));
    await c.askHelp();
    expect(c.help, 2);
    await c.play(move('e2e4'));
    await settle(c, CoachPhase.thinking);
    expect(c.help, 0);
  });

  test("qora o'ynalsa, kompyuter boshlaydi", () async {
    final c = start(_Engine(_foolsMate()), side: Side.black);
    expect(c.phase, CoachPhase.checking);
    expect(c.canTakeBack, isFalse);
    await settle(c, CoachPhase.thinking);
    expect(c.game.moves, ['e2e4']);
    expect(c.canTakeBack, isFalse);
  });

  test("dvijok uzilsa, qaytadan ochib davom etadi", () async {
    final broken = _Engine({})..broken = true;
    final good = _Engine(_foolsMate());
    final c = CoachController(
      services: _services([broken, good]),
      game: CoachGame(side: Side.white),
      times: _times,
    );
    addTearDown(c.dispose);
    await c.play(move('f2f3'));
    await settle(c, CoachPhase.failed);
    expect(broken.disposed, isTrue);
    c.retry();
    expect(c.phase, CoachPhase.thinking);
    await c.play(move('f2f3'));
    await settle(c, CoachPhase.thinking);
    expect(c.game.moves, ['f2f3', 'e7e5']);
  });

  test("dvijok yo'q qurilmada xato aytiladi", () async {
    final c = start(null);
    await c.play(move('e2e4'));
    await settle(c, CoachPhase.failed);
  });

  test("ekran o'yin o'rtasida yopilsa, dvijok yopiladi", () async {
    final engine = _Engine(_foolsMate());
    final services = _services([engine]);
    final c = CoachController(
      services: services,
      game: CoachGame(side: Side.white),
      times: _times,
    );
    final playing = c.play(move('f2f3'));
    await Future<void>.delayed(const Duration(milliseconds: 2));
    expect(services.engines.isBusy, isTrue);
    c.dispose();
    await playing;
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(engine.disposed, isTrue);
    expect(services.engines.isBusy, isFalse);
  });

  /// Har yurishda ahvol biroz yomonlashadi: 0, -120, -240 ...
  Map<String, EngineLine> slowDecline() => {
    '': line(const Score.cp(0), 'e2e4'),
    'a2a3': line(const Score.cp(-80), 'e7e5'),
    'a2a3 e7e5': line(const Score.cp(-80), 'e2e4'),
    'a2a3 e7e5 b2b3': line(const Score.cp(-170), 'd7d5'),
    'a2a3 e7e5 b2b3 d7d5': line(const Score.cp(-170), 'e2e4'),
    'a2a3 e7e5 b2b3 d7d5 c2c3': line(const Score.cp(-270), 'c7c5'),
  };

  test(
    'asta yomonlashsa, eng qimmat yurishga qaytarishni taklif qiladi',
    () async {
      Future<CoachController> decline() async {
        final c = start(_Engine(slowDecline()));
        await c.play(move('a2a3'));
        await settle(c, CoachPhase.thinking);
        await c.play(move('b2b3'));
        await settle(c, CoachPhase.declined);
        return c;
      }

      final back = await decline();
      expect(back.costlyMove, 2);
      back.returnToCostly();
      expect(back.phase, CoachPhase.thinking);
      expect(back.game.moves, ['a2a3', 'e7e5']);
      // Nimadan qochish kerakligi ham ko'rinadi.
      expect(back.rejected!.current.move, move('b2b3'));

      final on = await decline();
      on.playOn();
      expect(on.phase, CoachPhase.thinking);
      expect(on.game.moves, hasLength(4));
    },
  );

  test("mayda noaniqlik o'yinni to'xtatmay darhol aytiladi", () async {
    final c = start(_Engine(slowDecline()));
    await c.play(move('a2a3'));
    await settle(c, CoachPhase.thinking);
    expect(c.slip!.current.move, move('a2a3'));
    expect(c.judged!.glyph, MoveGlyph.inaccuracy);
    expect(c.punishment, isNotNull);
    c.openLine();
    expect(c.board.move, move('a2a3'));
    c.closeLine();
    expect(c.board.move, move('e7e5'));
    c.takeBack();
    expect(c.slip, isNull);
  });

  test("xatoning davomi qadam-baqadam ko'rsatiladi", () async {
    final c = start(_Engine(_foolsMate()));
    await c.play(move('f2f3'));
    await settle(c, CoachPhase.thinking);
    await c.play(move('g2g4'));
    expect(c.score, const Score.mate(-1));
    c.openLine();
    expect(c.lineStep, 0);
    c
      ..previousInLine()
      ..nextInLine();
    expect(c.isLineOver, isTrue);
    expect(c.board.position.isCheckmate, isTrue);
    expect(c.baseline!.fen, c.game.position.fen);
    c.nextInLine();
    expect(c.lineStep, 1);
    c.closeLine();
    expect(c.phase, CoachPhase.warned);
    expect(c.board.move, move('g2g4'));

    // Qayta o'ylashda ham ochsa bo'ladi, bu payt yurib bo'lmaydi.
    c
      ..rethink()
      ..openLine();
    expect(c.isLineOpen, isTrue);
    await c.play(move('e2e4'));
    expect(c.phase, CoachPhase.thinking);
    expect(c.game.moves, hasLength(2));
    c.closeLine();
    await c.play(move('e2e4'));
    await settle(c, CoachPhase.thinking);
    expect(c.punishment, isNull);
  });

  test("yurishining sababini aytadi va yaxshi yurishni maqtaydi", () async {
    final engine = _Engine({
      ..._foolsMate(),
      'e2e4': line(const Score.cp(30), 'g8f6 b1c3'),
    });
    final c = start(engine);
    await c.play(move('e2e4'));
    await settle(c, CoachPhase.thinking);
    expect(c.praised, isNull);
    expect(c.judged!.current.move, move('e2e4'));
    expect(c.showsWhy, isFalse);
    c.askWhy();
    expect(c.showsWhy, isTrue);
    expect(c.replyIdeas.first.kind, IdeaKind.attack);
  });

  test("ustoz o'z yurishi haqida 'raqib' demaydi", () {
    for (final kind in IdeaKind.values) {
      final idea = MoveIdea(
        kind,
        piece: Role.rook,
        targets: const [Role.queen, Role.knight],
        material: 3,
        threat: const NormalMove(from: Square.a1, to: Square.a8),
        squares: (3, 9),
      );
      final said = [
        for (final l in AppLanguage.values) l.strings.coach.myIdea(idea),
      ];
      expect(said[0].toLowerCase(), isNot(contains('raqib')));
      expect(said[1].toLowerCase(), isNot(contains('соперник')));
      expect(
        said[2].toLowerCase(),
        isNot(matches(RegExp('opponent|their|enemy'))),
      );
    }
  });

  testWidgets("rang tanlanadi, tanbeh va tugmalar ko'rinadi", (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final engine = _Engine(_foolsMate());
    await tester.pumpWidget(
      MaterialApp(
        home: CoachScreen(services: _services([engine]), times: _times),
      ),
    );
    await tester.tap(find.text("O'yinni boshlash"));
    await tester.pumpAndSettle();
    expect(find.text("O'yinni siz boshlaysiz."), findsOneWidget);

    final board = tester.getRect(find.byKey(const ValueKey('coach-board')));
    Future<void> tapSquare(String name) async {
      final s = board.width / 8;
      await tester.tapAt(
        board.topLeft +
            Offset(
              (name.codeUnitAt(0) - 97 + 0.5) * s,
              (8 - int.parse(name[1]) + 0.5) * s,
            ),
      );
      await tester.pump();
    }

    Future<void> playMove(String from, String to) async {
      await tapSquare(from);
      await tapSquare(to);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();
    }

    await playMove('f2', 'f3');
    expect(find.text('Mening yurishim: Piyoda e5 ga.'), findsOneWidget);
    await tester.tap(find.text('Nega bunday yurdingiz?'));
    await tester.pumpAndSettle();
    expect(
      find.text("Markazni egallaydi va donalarga yo'l ochadi."),
      findsOneWidget,
    );
    await playMove('g2', 'g4');
    expect(find.text("To'xtang!"), findsOneWidget);
    expect(
      find.text("Hozir farzinim h4 ga yursa, mat bo'lasiz."),
      findsOneWidget,
    );
    await tester.tap(find.text("Qayta o'ylayman"));
    await tester.pumpAndSettle();
    expect(find.text('Boshqa yurish toping'), findsOneWidget);
    await tester.tap(find.text('Yordam'));
    await tester.pumpAndSettle();
    expect(find.text('Belgilangan donani yuring: piyoda.'), findsOneWidget);
    await playMove('g2', 'g4');
    await tester.tap(find.text('Baribir yuraman'));
    await tester.pumpAndSettle();
    expect(find.text('Mat'), findsOneWidget);
    expect(find.text('Siz oqlarda · Tanbehlar: 1 ta.'), findsOneWidget);
    await tester.tap(find.text("Yana o'ynash"));
    await tester.pumpAndSettle();
    expect(find.text("O'yinni boshlash"), findsOneWidget);
    expect(engine.disposed, isTrue);
  });

  testWidgets("tugamagan va oldingi o'yinlar boshida ko'rinadi", (
    tester,
  ) async {
    final services = _services([_Engine(_foolsMate())]);
    final store = services.store;
    await store.logIn(const ChessProfile(username: 'Men', gameCount: 1));
    final lost = CoachGame(side: Side.white, createdAt: DateTime.utc(2026));
    for (final uci in ['f2f3', 'e7e5', 'g2g4', 'd8h4']) {
      lost.reply(move(uci));
    }
    await store.saveCoachGame(lost);
    final open = CoachGame(side: Side.white)
      ..reply(move('f2f3'))
      ..reply(move('e7e5'));
    await store.saveCoachGame(open);
    await tester.pumpWidget(
      MaterialApp(
        home: CoachScreen(services: services, times: _times),
      ),
    );
    await tester.scrollUntilVisible(find.text("Oldingi o'yinlar (1)"), 100);
    await tester.tap(find.text("Oldingi o'yinlar (1)"));
    await tester.pumpAndSettle();
    expect(find.text('Stockfish'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Yangisi eskisini o'chiradi: avval so'raladi.
    await tester.tap(find.text("Yangi o'yin"));
    await tester.pumpAndSettle();
    expect(find.text("Yangi o'yin boshlansinmi?"), findsOneWidget);
    await tester.tap(find.text('Bekor qilish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Davom ettirish (2-yurish)'));
    await tester.pumpAndSettle();
    expect(find.text('Mening yurishim: Piyoda e5 ga.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  group('tanbeh matni', () {
    /// Uchala tildagi matn: o'zbek, rus, ingliz.
    List<String> say(
      String fen,
      String san,
      EngineLine was, [
      EngineLine? now,
    ]) {
      final position = Chess.fromSetup(Setup.parseFen(fen));
      final verdict =
          CoachGame(
            side: position.turn,
            start: [GameStep(position: position)],
          ).judge(
            position.parseSan(san)!,
            before: [was],
            after: now == null ? null : [now],
          );
      expect(verdict.isWarning, isTrue);
      return [
        for (final l in AppLanguage.values) l.strings.coach.warning(verdict),
      ];
    }

    test('vilka', () {
      expect(
        say(
          '4k3/8/8/8/1n6/8/7P/R3K3 w - - 0 1',
          'h3',
          line(const Score.cp(150), 'e1d2 b4a6'),
          line(const Score.cp(-400), 'b4c2 e1d2 c2a1 d2c1'),
        ),
        [
          "Hozir otim c2 ga kisht bilan yursa, birdaniga ruxingizga va "
              "shohingizga hujum qiladi. Siz taxminan bitta rux yo'qotasiz.",
          'Если мой конь пойдёт на c2 с шахом, я нападу сразу на вашу ладью '
              'и вашего короля. Вы потеряете примерно ладью.',
          'If my knight goes to c2 with check, I attack your rook and king at '
              'once. You lose about a rook.',
        ],
      );
    });

    test("ochilgan yo'l", () {
      expect(
        say(
          '4k1b1/8/4p3/8/2Q5/8/7P/4K3 w - - 0 1',
          'h3',
          line(const Score.cp(500), 'c4e6'),
          line(const Score.cp(-300), 'e6e5 h3h4 g8c4'),
        ).first,
        startsWith(
          "Hozir piyodam e5 ga yursa, orqasidagi filimning yo'li ochilib, "
          'farziningizga hujum qiladi.',
        ),
      );
    });

    test("dona olinayotganda boshqa hujum aytilmaydi", () {
      expect(
        say(
          '4k3/8/8/6b1/8/P3B3/3P4/4K2N w - - 0 1',
          'a4',
          line(const Score.cp(400), 'e3g5'),
          line(const Score.cp(-100), 'g5e3 a4a5'),
        ).first,
        "Hozir filim e3 dagi filingizni olsa, siz taxminan bitta ot yoki fil "
        "yo'qotasiz.",
      );
    });

    test('olinadigan dona, uzoq mat va imkoniyat', () {
      expect(
        say(
          '4k3/8/2p5/8/8/8/3Q3P/4K3 w - - 0 1',
          'Qd5',
          line(const Score.cp(900), 'd2d1 c6c5'),
          line(const Score.cp(-100), 'c6d5 e1f2 e8d7'),
        ),
        [
          "Hozir piyodam d5 dagi farziningizni olsa, siz taxminan bitta "
              "farzin yo'qotasiz.",
          'Сейчас моя пешка возьмёт вашего ферзя на d5, и вы потеряете '
              'примерно ферзя.',
          'Now my pawn takes your queen on d5 and you lose about a queen.',
        ],
      );
      expect(
        say(
          'rnbqkbnr/pppp1ppp/8/4p3/8/5P2/PPPPP1PP/RNBQKBNR w KQkq - 0 2',
          'g4',
          line(const Score.cp(0), 'e2e4'),
          line(const Score.mate(-3), 'd8h4'),
        ).last,
        'Now my queen goes to h4 and it is checkmate.',
      );
      expect(
        say(
          '6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1',
          'h3',
          line(const Score.mate(1), 'a1a8'),
          line(const Score.cp(500), 'h7h6'),
        ).first,
        'Hozir sizda 1 yurishda mat qilish imkoni bor. Shohimga yaxshilab '
        'qarang.',
      );
      // Yutuq boy berildi, lekin xavf ham bor: xavf aytiladi.
      expect(
        say(
          'r1b4r/pp1pppkp/2n3p1/3n4/2B1P3/4BP2/PqP3PP/R2QK2R w KQ - 0 12',
          'exd5',
          line(const Score.cp(0), 'c4d5 b2c3 e1f2 f7f6'),
          line(const Score.cp(-250), 'b2c3 e1f2 c3c4 d5c6 b7c6'),
        ).first,
        'Hozir farzinim c3 ga kisht bilan yursa, birdaniga shohingizga va '
        'filingizga hujum qiladi. Ahvolingiz ancha yomonlashadi.',
      );
    });
  });
}
