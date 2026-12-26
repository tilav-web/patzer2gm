import 'dart:convert';
import 'dart:math';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/coach_controller.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/friend.dart';
import 'package:patzer2gm/friend_studies.dart';
import 'package:patzer2gm/screens/coach_screen.dart';
import 'package:patzer2gm/screens/friend_screen.dart';
import 'package:patzer2gm/screens/friends_screen.dart';
import 'package:patzer2gm/strong_net.dart';

const _me = ChessProfile(username: 'Men');
const _friend = ChessProfile(username: 'Dost');

var _count = 0;
ChessGame _game(
  String moves, {
  String white = 'Dost',
  String black = 'Begona',
  String? winner,
  String variant = 'standard',
}) => ChessGame(
  id: 'g${++_count}',
  variant: variant,
  speed: 'blitz',
  rated: true,
  status: 'resign',
  createdAt: DateTime.utc(2026, 1, 1, _count),
  white: ChessPlayer(name: white),
  black: ChessPlayer(name: black),
  moves: moves.split(' '),
  winner: winner,
  clocks: const [Duration(seconds: 1)],
);

const _long =
    'e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 d6 a4 a6 h3 h6 b4 Ba7 Qb3 Qe7 Na3 Be6';

class _Client extends SiteClient {
  _Client(this.games, {this.between = const []});

  final List<ChessGame> games;
  final List<ChessGame> between;

  @override
  ChessSite get site => ChessSite.lichess;

  @override
  Future<ChessProfile> user(String username) async =>
      username.toLowerCase() == 'dost'
      ? _friend
      : throw const SiteException(404);

  @override
  Future<List<ChessGame>> userGames(
    String username, {
    int max = 20,
    DateTime? until,
  }) async => games;

  @override
  Future<List<ChessGame>> gamesBetween(
    String username,
    String opponent, {
    int max = 100,
  }) async => between;

  @override
  Future<List<ChessGame>> gamesByIds(List<String> ids) async => const [];
}

/// Hamma yurishga baho beradi, birinchisi eng yaxshi.
class _Engine implements ChessEngine {
  _Engine(this.delay, {this.gentle = false, this.failsAfter});

  final Duration delay;
  final bool gentle;

  /// Shuncha so'rovdan keyin javob bermay qo'yadi.
  final int? failsAfter;
  int asked = 0;
  bool disposed = false;

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    if (asked == failsAfter) throw const EngineException('Javob yo\'q');
    asked++;
    await Future<void>.delayed(delay);
    var position = Position.setupPosition(
      Rule.chess,
      Setup.parseFen(initialFen),
    );
    for (final uci in moves) {
      position = position.playUnchecked(Move.parse(uci)!);
    }
    final sign = position.turn == Side.white ? 1 : -1;
    return [
      for (final (i, move) in [
        for (final MapEntry(key: from, value: to)
            in position.legalMoves.entries)
          for (final square in to.squares) NormalMove(from: from, to: square),
      ].take(multiPv).indexed)
        EngineLine(score: Score.cp(-i * 5 * sign), depth: 1, pv: [move.uci]),
    ];
  }

  @override
  void stop() {}

  @override
  Future<void> dispose() async => disposed = true;
}

AppServices _services({
  SiteClient? client,
  List<_Engine>? engines,
  TextStorage? storage,
  DeviceStatus device = const DeviceStatus(),
  Duration delay = Duration.zero,
  int? failsAfter,
}) {
  final services = AppServices(
    clients: [client ?? _Client(const [])],
    engineFactory: ({netPath, gentle = false}) async {
      final engine = _Engine(delay, gentle: gentle, failsAfter: failsAfter);
      engines?.add(engine);
      return engine;
    },
    store: AppStore(storage ?? MemoryStorage()),
    strongNet: StrongNet(
      directory: null,
      sources: const [],
      size: 1,
      sha256Hex: '',
    ),
    readDevice: () async => device,
  );
  addTearDown(services.friends.dispose);
  return services;
}

const _times = CoachTimes(
  ponder: Duration(milliseconds: 5),
  minPonder: Duration.zero,
  reply: Duration(milliseconds: 5),
  pause: Duration(milliseconds: 5),
  glance: Duration(milliseconds: 1),
);

void main() {
  Move move(String uci) => Move.parse(uci)!;

  Future<void> until(bool Function() isDone) async {
    for (var i = 0; i < 600 && !isDone(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(isDone(), isTrue);
  }

  group("o'rganish", () {
    test("o'yinlari yuklanadi, kuchi o'rganiladi va saqlanadi", () async {
      final storage = MemoryStorage(), engines = <_Engine>[];
      final mutual = _game('d4 d5', black: 'Men');
      final services = _services(
        client: _Client(
          [_game(_long), _game('a4 a5', variant: 'atomic')],
          between: [mutual],
        ),
        engines: engines,
        storage: storage,
      );
      await services.store.logIn(_me);
      final added = await services.friends.fetch(
        const ChessProfile(username: 'dost'),
      );
      expect(added.games, hasLength(2), reason: 'faqat oddiy shaxmat');
      expect(added.games.first.clocks, isEmpty);
      expect(added.gamesWith(_me), 1);
      expect(added.skill, isNull);
      await until(() => services.store.friend('dost')?.skill != null);
      final skill = services.store.friend('dost')!.skill!;
      // 13-, 15-, 17- va 19-yurishlar.
      expect(skill.samples, 4);
      expect(services.friends.stateOf(added), isNull);
      await until(() => engines.single.disposed);
      expect(engines.single.gentle, isTrue, reason: 'fonda bitta oqim');
      expect(services.engines.background, isNull);

      final again = AppStore(storage);
      await again.loadProfiles();
      await again.loadFriends();
      expect(again.friends.single.skill!.samples, 4);
      expect(again.friends.single.games.map((g) => g.id), contains(mutual.id));
    });

    test("ekranga dvijok kerak bo'lsa bo'shatadi, keyin davom etadi", () async {
      final services = _services(
        client: _Client([_game(_long)]),
        delay: const Duration(milliseconds: 20),
      );
      final studies = FriendStudies(
        store: services.store,
        engines: services.engines,
        clientOf: services.clientOf,
        readDevice: services.readDevice,
        pollTime: const Duration(milliseconds: 5),
      );
      addTearDown(studies.dispose);
      await services.store.logIn(_me);
      final friend = await studies.fetch(_friend);
      await until(() => studies.stateOf(friend) == StudyState.running);
      final screen = (await services.engines.open())!;
      await until(() => studies.stateOf(friend) == StudyState.waiting);
      await screen.dispose();
      await until(() => services.store.friend('dost')?.skill != null);
      expect(services.store.friend('dost')!.skill!.samples, 4);
    });

    test("o'rganilayotganda o'chirilsa, qaytib paydo bo'lmaydi", () async {
      final services = _services(client: _Client([_game(_long)]));
      await services.store.logIn(_me);
      final friend = await services.friends.fetch(_friend);
      await until(() => services.friends.stateOf(friend) == StudyState.running);
      await services.friends.remove(friend);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(services.store.friends, isEmpty);
      expect(services.engines.background, isNull);
    });

    test("zaryad kam bo'lsa kutadi, so'ralganda davom etadi", () async {
      final services = _services(
        client: _Client([_game(_long)]),
        device: const DeviceStatus(battery: 10),
      );
      await services.store.logIn(_me);
      final friend = await services.friends.fetch(_friend);
      await until(
        () => services.friends.stateOf(friend) == StudyState.lowBattery,
      );
      services.friends.resume();
      await until(() => services.store.friend('dost')?.skill != null);
    });

    /// Har biri to'rttadan yurish beradi.
    List<ChessGame> many() => [for (var i = 0; i < 15; i++) _game(_long)];

    test("ilova yopilsa, qolgan joyidan davom etadi", () async {
      final storage = MemoryStorage(), games = many();
      final first = _services(
        client: _Client(games),
        storage: storage,
        delay: const Duration(milliseconds: 5),
      );
      await first.store.logIn(_me);
      final friend = await first.friends.fetch(_friend);
      await until(() => first.friends.progressOf(friend) > 0.5);
      // Ilova shu payt yopilsa, diskda qoladigani.
      final disk = MemoryStorage();
      for (final name in [
        'profiles',
        'users/men/friends/dost',
        'users/men/friend_studies/dost',
      ]) {
        await disk.write(name, (await storage.read(name))!);
      }
      await until(() => first.friends.stateOf(friend) == null);
      final saved = SavedStudy.tryParse(
        jsonDecode((await disk.read('users/men/friend_studies/dost'))!),
      )!;
      expect(saved.next, greaterThanOrEqualTo(25));

      final engines = <_Engine>[];
      final second = _services(storage: disk, engines: engines);
      await second.store.loadProfiles();
      await second.friends.load();
      await until(() => second.store.friend('dost')?.skill != null);
      expect(second.store.friend('dost')!.skill!.samples, 60);
      expect(engines.single.asked, lessThanOrEqualTo(2 * (60 - 25)));
      await until(() => second.friends.stateOf(friend) == null);
      expect(await disk.list('users/men/friend_studies'), isEmpty);
    });

    test("dvijok to'xtab qolsa, o'zi davom ettiradi", () async {
      final engines = <_Engine>[];
      final services = _services(
        client: _Client(many()),
        engines: engines,
        failsAfter: 40,
      );
      await services.store.logIn(_me);
      final friend = await services.friends.fetch(_friend);
      await until(
        () =>
            services.store.friend('dost')?.skill != null ||
            services.friends.stateOf(friend) == StudyState.failed,
      );
      expect(services.store.friend('dost')!.skill?.samples, 60);
      expect(engines.length, greaterThan(1));
      expect(engines.every((e) => e.disposed), isTrue);
    });

    test("dvijok umuman ishlamasa, qayta-qayta urinmaydi", () async {
      final engines = <_Engine>[];
      final services = _services(
        client: _Client(many()),
        engines: engines,
        failsAfter: 0,
      );
      await services.store.logIn(_me);
      final friend = await services.friends.fetch(_friend);
      await until(() => services.friends.stateOf(friend) == StudyState.failed);
      expect(engines, hasLength(2));
    });

    test("o'yini yo'q o'yinchi qo'shilmaydi", () async {
      final services = _services(
        client: _Client([_game('a4 a5', variant: 'atomic')]),
      );
      await services.store.logIn(_me);
      await expectLater(
        services.friends.fetch(_friend),
        throwsA(isA<NoGamesException>()),
      );
      expect(services.store.friends, isEmpty);
    });
  });

  group("o'yin", () {
    final friend = Friend(
      profile: _friend,
      games: [
        for (var i = 0; i < 3; i++)
          _game('e4 c5 Nf3 d6', white: 'Begona', black: 'Dost'),
        _game('e4 c5 d4 cxd4', white: 'Begona', black: 'Dost'),
      ],
      addedAt: DateTime.utc(2026),
    );

    Future<(CoachController, AppStore, List<_Engine>)> start({
      required bool warns,
    }) async {
      final engines = <_Engine>[];
      final services = _services(engines: engines);
      await services.store.logIn(_me);
      await services.store.saveFriend(friend);
      final c = CoachController(
        services: services,
        game: CoachGame(side: Side.white, friend: _friend, warns: warns),
        friend: friend.model(),
        times: _times,
        random: Random(1),
      );
      addTearDown(c.dispose);
      return (c, services.store, engines);
    }

    test("jim o'yinda o'z yurishini takrorlaydi, dvijoksiz", () async {
      final (c, store, engines) = await start(warns: false);
      await c.play(move('e2e4'));
      await until(() => c.phase == CoachPhase.thinking);
      expect(c.game.moves, ['e2e4', 'c7c5']);
      expect(c.replyHistory, (same: 4, all: 4));
      expect(engines, isEmpty);
      expect((c.score, c.judged, c.help), (null, null, 0));
      await c.askHelp();
      expect(c.help, 0);

      // Notanish joyda dvijok nomzod beradi.
      await c.play(move('h2h4'));
      await until(() => c.phase == CoachPhase.thinking);
      expect(c.game.moves, hasLength(4));
      expect(c.replyHistory.all, 0);
      expect(engines.single.asked, 1);
      expect(store.friendGame(_friend), c.game);
      expect(store.coachGame, isNull);
    });

    test("ustoz ogohlantirsa ham, javobni do'st uslubida beradi", () async {
      final (c, _, _) = await start(warns: true);
      await until(() => c.phase == CoachPhase.thinking);
      await c.play(move('e2e4'));
      await until(
        () => c.phase == CoachPhase.thinking || c.phase == CoachPhase.warned,
      );
      if (c.phase == CoachPhase.warned) await c.insist();
      expect(c.game.moves, ['e2e4', 'c7c5']);
    });

    test("tugamagan o'yin saqlanadi, do'st bilan birga o'chadi", () async {
      final storage = MemoryStorage();
      final store = AppStore(storage);
      await store.logIn(_me);
      await store.saveFriend(friend);
      final open = CoachGame(side: Side.white, friend: _friend, warns: false)
        ..reply(move('f2f3'))
        ..reply(move('e7e5'));
      await store.saveCoachGame(open);
      final lost = CoachGame(
        side: Side.white,
        friend: _friend,
        createdAt: DateTime.utc(2026),
      );
      for (final uci in ['f2f3', 'e7e5', 'g2g4', 'd8h4']) {
        lost.reply(move(uci));
      }
      await store.saveCoachGame(lost);
      await store.saveCoachGame(open);
      expect(store.coachGames(), isEmpty);
      expect(store.coachGames(_friend).single.black.name, 'Dost (bot)');

      final again = AppStore(storage);
      await again.loadProfiles();
      await again.loadFriends();
      final restored = again.friendGame(_friend)!;
      expect(restored.moves, ['f2f3', 'e7e5']);
      expect(restored.warns, isFalse);
      expect(restored.friend!.id, 'dost');
      expect(restored.again().friend, restored.friend);

      await again.removeFriend(_friend);
      expect(again.friendGame(_friend), isNull);
      expect(again.coachGames(_friend), isEmpty);
      // Oynada ochiq qolgan o'yin ham qaytadan yozilmaydi.
      await again.saveCoachGame(restored);
      expect(await storage.list('users/men/friend_games'), isEmpty);
      expect(await storage.list('users/men/friends'), isEmpty);
    });
  });

  group('ekranlar', () {
    /// O'rganish boshqa oqimda bo'ladi, shuning uchun u oldindan tayyor.
    Friend ready() => Friend(
      profile: _friend,
      games: [
        for (var i = 0; i < 12; i++) _game('e4 e5 Nf3', winner: 'white'),
        for (var i = 0; i < 6; i++)
          _game('e4 c5 Nf3', white: 'Begona', black: 'Dost', winner: 'white'),
      ],
      addedAt: DateTime.utc(2026),
      skill: PlayerSkill.tryParse({
        'strength': [-0.1, -2, 0.2],
        'samples': 600,
        'phases': {
          'opening': [20, 1],
          'middlegame': [400, 40],
          'endgame': [180, 9],
        },
        'kinds': {'pieceLost': 30, 'fork': 10},
      }),
    );

    Future<AppServices> show(
      WidgetTester tester,
      Widget Function(AppServices services) screen, {
      Friend? friend,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final services = _services();
      await services.store.logIn(_me);
      if (friend != null) await services.store.saveFriend(friend);
      await tester.pumpWidget(MaterialApp(home: screen(services)));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      return services;
    }

    testWidgets(
      "xato username aytiladi, tez-tez uchragan raqib taklif etiladi",
      (tester) async {
        await show(
          tester,
          (services) => FriendsScreen(
            services: services,
            recent: [
              _game('e4 e5', white: 'Men', black: 'Tanish'),
              _game('e4 e5', white: 'Tanish', black: 'Men'),
              _game('e4 e5', white: 'Men', black: 'Birmarta'),
            ],
          ),
        );
        expect(find.widgetWithText(ActionChip, 'Tanish'), findsOneWidget);
        expect(find.text('Birmarta'), findsNothing);
        await tester.enterText(find.byType(TextField), 'yoqodam');
        await tester.tap(find.text("Qo'shish"));
        await tester.pumpAndSettle();
        expect(
          find.text("Lichess'da bunday foydalanuvchi topilmadi."),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets("zaif joylari ko'rinadi, o'yin boshlanadi va o'chiriladi", (
      tester,
    ) async {
      final services = await show(
        tester,
        (services) => FriendsScreen(services: services),
        friend: ready(),
      );
      await tester.tap(find.text('Dost'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FriendScreen), findsOneWidget);
      expect(find.text('Dost uslubida'), findsOneWidget);
      expect(find.text("Qoralarda · 6 ta o'yin · 0% ochko"), findsOneWidget);
      expect(find.text('Himoyasiz qolgan dona'), findsOneWidget);

      await tester.ensureVisible(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      final play = find.text("O'ynash");
      await tester.ensureVisible(play);
      await tester.pumpAndSettle();
      await tester.tap(play);
      await tester.pumpAndSettle();
      final screen = tester.widget<CoachScreen>(find.byType(CoachScreen));
      expect(screen.game!.side, Side.white, reason: "do'st qoralarda zaif");
      expect(screen.game!.moves.take(2), ['e2e4', 'c7c5']);
      expect(screen.game!.warns, isFalse);
      expect(find.text('Shu yerdan davom etamiz.'), findsOneWidget);
      expect(find.text('Hududlar'), findsNothing);
      expect(find.text('Yordam'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text("O'chirish"));
      await tester.pumpAndSettle();
      expect(find.byType(FriendsScreen), findsOneWidget);
      expect(services.store.friends, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });
}
