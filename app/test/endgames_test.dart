import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/endgames/endgame_controller.dart';
import 'package:patzer2gm/endgames/endgame_lessons.dart';
import 'package:patzer2gm/engine_host.dart';
import 'package:patzer2gm/l10n/language.dart';
import 'package:patzer2gm/l10n/strings.dart';
import 'package:patzer2gm/screens/endgame_lesson_screen.dart';
import 'package:patzer2gm/screens/endgames_screen.dart';
import 'package:patzer2gm/strong_net.dart';
import 'package:patzer2gm/theme.dart';

const _times = EndgameTimes(
  check: Duration(milliseconds: 1),
  recheck: Duration(milliseconds: 9),
  pause: Duration(milliseconds: 1),
);

/// Yurishlarga qarab baho va javob. Javob berilmasa, birinchi qoidali yurish.
class _Engine implements ChessEngine {
  _Engine(this.answer);

  final (Score, String?) Function(List<String> moves, Duration time) answer;
  bool disposed = false;

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    final (score, reply) = answer(moves, moveTime);
    Position position = Chess.fromSetup(Setup.parseFen(initialFen));
    for (final move in moves) {
      position = position.playUnchecked(Move.parse(move)!);
    }
    final first = position.legalMoves.entries.firstWhere(
      (e) => e.value.isNotEmpty,
    );
    return [
      EngineLine(
        score: score,
        depth: 20,
        pv: [reply ?? NormalMove(from: first.key, to: first.value.first!).uci],
      ),
    ];
  }

  @override
  void stop() {}

  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  Move move(String uci) => Move.parse(uci)!;

  EndgameController start(EndgameLesson lesson, List<ChessEngine?> engines) {
    var opened = 0;
    final c = EndgameController(
      lesson,
      engines: EngineHost(
        ({netPath, gentle = false}) async => engines[opened++ % engines.length],
      ),
      times: _times,
    )..startPractice();
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle(EndgameController c) async {
    for (var i = 0; i < 200; i++) {
      if (c.phase != EndgamePhase.practice ||
          (c.state != PracticeState.checking &&
              c.state != PracticeState.replying)) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    fail('Tugamadi: ${c.state}');
  }

  test("namuna yo'llar qoidali va maqsadga olib boradi", () {
    for (final lesson in EndgameLesson.values) {
      final steps = lesson.steps;
      expect(steps.first.before.turn, lesson.side);
      for (final step in steps) {
        // Yozuv aniq bo'lsin: shoh va mat belgilari bilan.
        expect(step.before.makeSan(step.move).$2, step.san, reason: '$lesson');
        for (final (from, _) in step.arrows) {
          expect(step.after.board.pieceAt(from), isNotNull, reason: '$lesson');
        }
      }
      final last = steps.last.after;
      switch (lesson.goal) {
        case EndgameGoal.mate:
          expect(last.isCheckmate, isTrue, reason: '$lesson');
        case EndgameGoal.win:
          expect(last.board.queens, isNot(SquareSet.empty));
        case EndgameGoal.draw:
          expect(last.isCheckmate, isFalse);
      }
    }
  });

  test("har tilda har darsning o'z yurishlari izohlangan", () {
    for (final language in AppLanguage.values) {
      for (final lesson in EndgameLesson.values) {
        final text = language.strings.endgameTexts[lesson]!;
        final own = lesson.steps.where((s) => s.before.turn == lesson.side);
        expect(text.moves.length, own.length, reason: '$language $lesson');
        for (final part in [text.name, text.why, text.careful, ...text.moves]) {
          expect(part.trim(), isNotEmpty);
        }
      }
    }
  });

  test(
    "natijani boy bergan yurish qaytariladi, boshqasi qabul qilinadi",
    () async {
      final c = start(EndgameLesson.pawnSquare, [
        _Engine(
          (moves, _) => moves.first == 'g1f2'
              ? (const Score.cp(0), null)
              : (const Score.mate(12), 'f5e6'),
        ),
      ]);
      await c.play(move('g1f2'));
      await settle(c);
      expect(c.state, PracticeState.wrong);
      expect(c.board.$1.fen, EndgameLesson.pawnSquare.start.fen);
      expect(c.tried, move('g1f2'));
      await c.play(move('a4a5'));
      await settle(c);
      expect(c.state, PracticeState.thinking);
      expect(c.position.board.pieceAt(Square.e6)?.role, Role.king);
      expect(c.played, 1);
    },
  );

  test('farzin chiqib, tirik qolsa yutuq hisoblanadi', () async {
    final replies = {1: 'f5e6', 3: 'e6d7', 5: 'd7c7', 7: 'c7d7'};
    final c = start(EndgameLesson.pawnSquare, [
      _Engine((moves, _) => (const Score.mate(9), replies[moves.length])),
    ]);
    for (final uci in ['a4a5', 'a5a6', 'a6a7', 'a7a8q']) {
      expect(c.phase, EndgamePhase.practice);
      await c.play(move(uci));
      await settle(c);
    }
    expect(c.phase, EndgamePhase.finished);
    expect(c.played, 4);
  });

  test("bahosi chegaradagi yurish uzoqroq tekshiriladi", () async {
    final asked = <Duration>[];
    final c = start(EndgameLesson.pawnSquare, [
      _Engine((_, time) {
        asked.add(time);
        return (Score.cp(time == _times.check ? 150 : 700), 'f5e6');
      }),
    ]);
    await c.play(move('a4a5'));
    await settle(c);
    expect(asked, [_times.check, _times.recheck]);
    expect(c.played, 1);
  });

  test('yutish darsida uch marta takror durang', () async {
    final replies = {1: 'g6h6', 3: 'h6g6', 5: 'g6h6', 7: 'h6g6'};
    final c = start(EndgameLesson.queenMate, [
      _Engine((moves, _) => (const Score.mate(9), replies[moves.length])),
    ]);
    for (final uci in ['e1e2', 'e2e1', 'e1e2', 'e2e1']) {
      expect(c.state, PracticeState.thinking);
      await c.play(move(uci));
      await settle(c);
    }
    expect(c.state, PracticeState.drawn);
    c.startPractice();
    expect(c.state, PracticeState.thinking);
    expect(c.played, 0);
  });

  test('durang darsida yetarlicha chidash kifoya', () async {
    final c = start(EndgameLesson.philidor, [
      _Engine(
        (moves, _) =>
            (const Score.cp(0), moves.length % 4 == 1 ? 'h7b7' : 'b7h7'),
      ),
    ]);
    // Takror bo'lmasin: rux qator bo'ylab yuradi.
    for (final uci in ['a2a6', 'a6b6', 'b6c6']) {
      await c.play(move(uci));
      await settle(c);
      expect(c.phase, EndgamePhase.practice, reason: uci);
    }
    // Shu yerdan takrorlab ham durang qilsa bo'ladi.
    for (final uci in ['c6g6', 'g6c6', 'c6g6', 'g6c6', 'c6g6', 'g6c6']) {
      if (c.phase == EndgamePhase.finished) break;
      await c.play(move(uci));
      await settle(c);
    }
    expect(c.phase, EndgamePhase.finished);
  });

  test("dvijok uzilsa, o'sha joydan davom etadi", () async {
    final good = _Engine((_, _) => (const Score.mate(9), 'f5e6'));
    final broken = _Engine((_, _) => throw const EngineException('uzildi'));
    final c = start(EndgameLesson.pawnSquare, [broken, good, good]);
    await c.play(move('a4a5'));
    expect(c.state, PracticeState.failed);
    expect(broken.disposed, isTrue);
    c.retry();
    await c.askHint();
    expect(c.state, PracticeState.failed, reason: 'f5e6 oqning yurishi emas');
    c.retry();
    await c.play(move('a4a5'));
    await settle(c);
    expect(c.state, PracticeState.thinking);
    expect(c.played, 1);
  });

  test("mashqdan chiqilsa, kechikkan javob tashlab yuboriladi", () async {
    final c = start(EndgameLesson.pawnSquare, [
      _Engine((_, _) => (const Score.mate(9), 'f5e6')),
    ]);
    final playing = c.play(move('a4a5'));
    c.back();
    await playing;
    expect(c.phase, EndgamePhase.study);
    c.startPractice();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(c.state, PracticeState.thinking);
    expect(c.played, 0);
  });

  AppServices services(ChessEngine? engine) => AppServices(
    clients: [],
    engineFactory: ({netPath, gentle = false}) async => engine,
    store: AppStore(MemoryStorage()),
    strongNet: StrongNet(
      directory: null,
      sources: const [],
      size: 1,
      sha256Hex: '',
    ),
    readDevice: () async => const DeviceStatus(),
  );

  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    AppLanguage language = AppLanguage.uz,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      StringsScope(
        strings: language.strings,
        child: MaterialApp(
          key: UniqueKey(),
          theme: buildTheme(Brightness.light),
          home: screen,
        ),
      ),
    );
  }

  testWidgets("darsni o'qib, dvijokka qarshi mat qo'yib, belgisini oladi", (
    tester,
  ) async {
    const strings = Strings();
    const lesson = EndgameLesson.ladder;
    final text = strings.endgameTexts[lesson]!;
    final steps = lesson.steps;
    final all = services(
      _Engine(
        (moves, _) => (
          const Score.mate(5),
          moves.length < steps.length ? steps[moves.length].move.uci : null,
        ),
      ),
    );
    await open(tester, EndgamesScreen(services: all));
    await tester.tap(find.text(text.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text(strings.startLesson));
    await tester.pumpAndSettle();
    for (final (i, _) in steps.indexed) {
      if (i.isEven) expect(find.text(text.moves[i ~/ 2]), findsOneWidget);
      await tester.tap(find.text(strings.next));
      await tester.pumpAndSettle();
    }
    expect(find.text(text.careful), findsOneWidget);
    await tester.tap(find.text(strings.tryYourself));
    await tester.pumpAndSettle();
    for (final (i, step) in steps.indexed) {
      if (i.isOdd) continue;
      tester.widget<Chessboard>(find.byType(Chessboard)).onMove!(step.move);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }
    expect(find.text(strings.endgameDone(EndgameGoal.mate)), findsOneWidget);
    expect(all.settings.learnedEndgames, {lesson});
    expect(all.settings.learnedOpenings, isEmpty);
    await tester.tap(find.text(strings.finish));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets("hamma tilda va o'lchamda sig'adi, pat aytiladi", (tester) async {
    for (final language in AppLanguage.values) {
      await open(
        tester,
        EndgameLessonScreen(
          lesson: EndgameLesson.queenMate,
          services: services(_Engine((_, _) => (const Score.cp(0), null))),
          times: _times,
        ),
        language: language,
      );
      final strings = language.strings;
      await tester.tap(find.text(strings.startLesson));
      for (var i = 0; i < EndgameLesson.queenMate.steps.length; i++) {
        await tester.pumpAndSettle();
        await tester.tap(find.text(strings.next));
      }
      await tester.pumpAndSettle();
      await tester.tap(find.text(strings.tryYourself));
      await tester.pumpAndSettle();
      tester.widget<Chessboard>(find.byType(Chessboard)).onMove!(move('e1a1'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text(strings.winSlip), findsOneWidget);
      for (final size in const [Size(320, 568), Size(1280, 800)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$language $size');
      }
      await open(
        tester,
        EndgamesScreen(services: services(null)),
        language: language,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  test("o'rganilgan endshpillar saqlanadi", () async {
    final storage = MemoryStorage();
    AppSettings(storage).addLearnedEndgame(EndgameLesson.lucena);
    await Future<void>.delayed(Duration.zero);
    final again = AppSettings(storage);
    await again.load();
    expect(again.learnedEndgames, {EndgameLesson.lucena});
  });
}
