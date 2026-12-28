import 'dart:convert';
import 'dart:io' as io;

import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/l10n/language.dart';
import 'package:patzer2gm/l10n/strings.dart';
import 'package:patzer2gm/puzzles/puzzle.dart';
import 'package:patzer2gm/puzzles/puzzle_controller.dart';
import 'package:patzer2gm/puzzles/puzzle_store.dart';
import 'package:patzer2gm/remote/remote_config.dart';
import 'package:patzer2gm/remote/server_api.dart';
import 'package:patzer2gm/remote/telemetry.dart';
import 'package:patzer2gm/screens/puzzles_screen.dart';
import 'package:patzer2gm/strong_net.dart';
import 'package:patzer2gm/theme.dart';

final _bundled = Puzzle.parseAll(
  io.File('assets/content/puzzles.json').readAsStringSync(),
);

/// Ikki yurishli: 1. Rxd8+ va mat. Ikkinchi yurishda ikkita mat bor.
final _twoMoves = Puzzle.fromJson({
  'id': 'ikki',
  'fen': '3r2k1/5ppp/8/8/8/8/5PPP/3RR1K1 b - - 0 1',
  'moves': 'h7h6 d1d8 g8h7 e1e8',
  'rating': 1200,
  'themes': ['fork', 'notanish'],
  'hint': {'uz': 'Rux', 'ru': 'Ладья', 'en': 'Rook'},
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = DateTime(2026, 12, 28, 23);

  PuzzleStore open(
    TextStorage storage, {
    ServerApi? api,
    RemoteConfig? config,
    List<Puzzle>? puzzles,
  }) => PuzzleStore(
    storage,
    api ?? ServerApi(),
    config ?? RemoteConfig(MemoryStorage(), ServerApi()),
    puzzles: puzzles ?? _bundled,
  );

  test('ilova ichidagi boshqotirmalar yechiladi', () {
    for (final puzzle in _bundled) {
      for (var i = 0; i < puzzle.steps; i++) {
        final position = puzzle.positionAt(i);
        expect(position.turn, puzzle.side, reason: puzzle.id);
        expect(position.isLegal(puzzle.moveAt(i)), isTrue, reason: puzzle.id);
      }
      final last = puzzle.steps - 1;
      final end = puzzle.positionAt(last).playUnchecked(puzzle.moveAt(last));
      final mates = {
        PuzzleTheme.mateIn1,
        PuzzleTheme.mateIn2,
        PuzzleTheme.mateIn3,
      };
      if (puzzle.themes.any(mates.contains)) {
        expect(end.isCheckmate, isTrue, reason: puzzle.id);
      }
    }
    final store = open(MemoryStorage());
    for (final theme in PuzzleTheme.values) {
      for (final level in PuzzleLevel.values) {
        expect(store.select(theme, level).length, greaterThan(50));
      }
    }
  });

  PuzzleController solve(PuzzleStore store, {DateTime? day}) {
    final c = PuzzleController(
      [_twoMoves, _bundled.first],
      store: store,
      telemetry: Telemetry(
        MemoryStorage(),
        ServerApi(),
        AppSettings(MemoryStorage()),
      ),
      day: day,
    );
    addTearDown(c.dispose);
    return c;
  }

  testWidgets('yechish: xato, maslahat, raqib javobi va oxiri', (tester) async {
    final store = open(MemoryStorage());
    final c = solve(store);
    expect(c.board.$1.turn, Side.black);
    c.play(Move.parse('d1d8')!);
    expect(c.phase, PuzzlePhase.opponent, reason: 'raqib hali yurmagan');
    await tester.pump(PuzzleController.moveDelay);
    expect(c.phase, PuzzlePhase.solving);
    c.play(Move.parse('e1e2')!);
    expect(c.phase, PuzzlePhase.wrong);
    c.retry();
    c.showHint();
    expect(c.showsHint, isTrue);
    c.play(Move.parse('d1d8')!);
    expect(c.phase, PuzzlePhase.opponent);
    expect(store.isSolved(_twoMoves), isFalse);
    await tester.pump(PuzzleController.moveDelay);
    expect(c.showsHint, isFalse);
    c.play(Move.parse('e1e8')!);
    expect(c.phase, PuzzlePhase.solved);
    expect(store.isSolved(_twoMoves), isTrue);
    c.next();
    expect(c.puzzle, _bundled.first);
    expect(c.phase, PuzzlePhase.opponent);
    await tester.pump(PuzzleController.moveDelay);
  });

  testWidgets("javob ko'rsatilsa, yechilgan hisoblanmaydi", (tester) async {
    final store = open(MemoryStorage());
    final c = solve(store, day: today);
    await tester.pump(PuzzleController.moveDelay);
    c.reveal();
    expect(c.phase, PuzzlePhase.showing);
    await tester.pump(PuzzleController.moveDelay);
    await tester.pump(PuzzleController.moveDelay);
    expect(c.phase, PuzzlePhase.solved);
    expect(c.isRevealed, isTrue);
    expect(store.isSolved(_twoMoves), isFalse);
    expect(store.isDailySolved(today), isTrue);
    expect(
      store.isDailySolved(today.add(const Duration(hours: 2))),
      isFalse,
      reason: 'ertasi kuni yangisi',
    );
  });

  test('boshqa yurish bilan mat ham qabul qilinadi', () {
    final puzzle = Puzzle.fromJson({
      'id': 'mat',
      'fen': '6k1/5ppp/8/8/8/8/5PPP/R3R1K1 b - - 0 1',
      'moves': 'g8h8 a1a8',
      'rating': 700,
      'themes': ['mateIn1'],
    });
    expect(
      puzzle.positionAt(0).playUnchecked(Move.parse('e1e8')!).isCheckmate,
      isTrue,
    );
    final store = open(MemoryStorage());
    final c = PuzzleController(
      [puzzle],
      store: store,
      telemetry: Telemetry(
        MemoryStorage(),
        ServerApi(),
        AppSettings(MemoryStorage()),
      ),
    );
    addTearDown(c.dispose);
    return Future<void>.delayed(PuzzleController.moveDelay * 1.2, () {
      c.play(Move.parse('e1e8')!);
      expect(c.phase, PuzzlePhase.solved);
      expect(store.isSolved(puzzle), isTrue);
    });
  });

  test('yechilganlari saqlanadi', () async {
    final storage = MemoryStorage();
    open(storage)
      ..markSolved(_bundled[3])
      ..markDailySolved(today);
    await pumpEventQueue();
    final again = open(storage);
    await again.load();
    expect(again.isSolved(_bundled[3]), isTrue);
    expect(again.solvedCount, 1);
    expect(again.isDailySolved(today), isTrue);
  });

  test("kun boshqotirmasi: serverniki, u jim bo'lsa ilovaniki", () async {
    String? days =
        '[{"day":"2026-12-28","puzzle":${jsonEncode({'id': 'server', 'fen': _twoMoves.fen, 'moves': 'h7h6 d1d8', 'rating': 1000, 'themes': <String>[]})}}]';
    final api = ServerApi(
      server: 'https://server',
      client: MockClient((request) async {
        if (days == null) throw http.ClientException("internet yo'q");
        return request.url.path == '/api/daily'
            ? http.Response(days, 200)
            : http.Response('{"features":{}}', 200);
      }),
    );
    final storage = MemoryStorage();
    Future<PuzzleStore> visit() async {
      final config = RemoteConfig(
        MemoryStorage(),
        api,
        platform: 'android',
        build: 1,
      );
      final store = open(storage, api: api, config: config);
      addTearDown(config.dispose);
      addTearDown(store.dispose);
      await store.load();
      store.start();
      await config.start();
      await pumpEventQueue();
      return store;
    }

    final store = await visit();
    expect(store.daily(today)!.id, 'server');
    final tomorrow = today.add(const Duration(days: 1));
    final own = store.daily(tomorrow)!;
    expect(own.level, PuzzleLevel.medium);
    expect(store.daily(tomorrow), own);
    expect(store.daily(today.add(const Duration(days: 2))), isNot(own));
    // Saqlangani internetsiz ham ishlaydi, buzuq javob uni almashtirmaydi.
    days = null;
    expect((await visit()).daily(today)!.id, 'server');
    days = '[{"day":"2026-12-28"}]';
    expect((await visit()).daily(today)!.id, 'server');
  });

  testWidgets("bo'lim hamma tilda va o'lchamda sig'adi, yechiladi", (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final language in AppLanguage.values) {
      final strings = language.strings;
      tester.view.physicalSize = const Size(320, 568);
      final services = AppServices(
        clients: const [],
        engineFactory: ({netPath, gentle = false}) async => null,
        store: AppStore(MemoryStorage()),
        strongNet: StrongNet(
          directory: null,
          sources: const [],
          size: 1,
          sha256Hex: '',
        ),
        readDevice: () async => const DeviceStatus(),
        puzzles: open(MemoryStorage()),
      );
      await tester.pumpWidget(
        StringsScope(
          strings: strings,
          child: MaterialApp(
            key: UniqueKey(),
            theme: buildTheme(Brightness.light),
            home: PuzzlesScreen(services: services),
          ),
        ),
      );
      expect(find.text(strings.dailyPuzzle), findsOneWidget);
      final (topic, _) = strings.puzzleTheme(PuzzleTheme.fork);
      await tester.ensureVisible(find.text(topic));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: language.name);
      await tester.tap(find.text(topic));
      await tester.pumpAndSettle();
      await tester.pump(PuzzleController.moveDelay);
      final puzzle = services.puzzles
          .select(PuzzleTheme.fork, PuzzleLevel.easy)
          .first;
      await tester.tap(find.text(strings.hint));
      await tester.pumpAndSettle();
      for (var i = 0; i < puzzle.steps; i++) {
        tester.widget<Chessboard>(find.byType(Chessboard)).onMove!(
          puzzle.moveAt(i),
        );
        await tester.pump(PuzzleController.moveDelay);
        await tester.pumpAndSettle();
      }
      expect(find.text(strings.next), findsOneWidget);
      expect(find.text(topic), findsWidgets);
      for (final size in const [Size(320, 568), Size(1280, 800)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$language $size');
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.textContaining('1/'), findsWidgets);
      await tester.pumpWidget(const SizedBox());
    }
  });
}
