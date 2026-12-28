import 'package:analysis_core/analysis_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/l10n/language.dart';
import 'package:patzer2gm/l10n/strings.dart';
import 'package:patzer2gm/screens/stats_screen.dart';
import 'package:patzer2gm/strong_net.dart';
import 'package:patzer2gm/theme.dart';

void main() {
  /// 40 ta odatdagi yurish va bittasi juda uzoq.
  final time = TimeUse(
    start: const Duration(minutes: 5),
    increment: Duration.zero,
    moves: [
      for (var i = 0; i < 40; i++)
        MoveTime(
          ply: 2 * i + 21,
          number: 11 + i,
          san: 'Nf3',
          spent: Duration(seconds: i == 7 ? 75 : 5),
          left: const Duration(minutes: 4),
        ),
    ],
  );

  PlayedGame game(TimeUse? time) => PlayedGame(
    id: 'g',
    playedAt: DateTime.utc(2026, 5, 3),
    result: GameResult.win,
    accuracy: 80,
    moves: const {GamePhase.middlegame: 40},
    time: time,
  );

  testWidgets("vaqt sarfi va uzoq o'ylangan yurish har tilda ko'rinadi", (
    tester,
  ) async {
    const user = ChessProfile(username: 'Men', gameCount: 1);
    final store = AppStore(MemoryStorage());
    await store.loadProfiles();
    await store.logIn(user);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final language in AppLanguage.values) {
      final strings = language.strings;
      for (final width in [320.0, 1280.0]) {
        tester.view.physicalSize = Size(width, 3000);
        await store.saveExercises('g', const [], played: game(time));
        await tester.pumpWidget(
          StringsScope(
            strings: strings,
            child: MaterialApp(
              key: UniqueKey(),
              theme: buildTheme(Brightness.light),
              home: StatsScreen(
                services: AppServices(
                  clients: [],
                  engineFactory: ({netPath, gentle = false}) async => null,
                  store: store,
                  strongNet: StrongNet(
                    directory: null,
                    sources: const [],
                    size: 1,
                    sha256Hex: '',
                  ),
                  readDevice: () async => const DeviceStatus(),
                ),
                user: user,
                recentGames: () async => const [],
                onChooseGames: () {},
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text(strings.timeUse), findsOneWidget);
        expect(find.text(strings.paceAdvice(null)), findsOneWidget);
        expect(
          find.text(strings.thinkTime(const Duration(seconds: 75))),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull, reason: '$language $width');
        // Soatsiz o'yinda bu bo'limlar yo'q.
        await store.saveExercises('g', const [], played: game(TimeUse.none));
        await tester.pump();
        expect(find.text(strings.timeUse), findsNothing);
        expect(find.text(strings.longThinks), findsNothing);
      }
    }
  });

  test("vaqt sarfi yozilmagan eski o'yin qayta ishlanadi", () async {
    final store = AppStore(MemoryStorage());
    await store.loadProfiles();
    await store.logIn(const ChessProfile(username: 'Men', gameCount: 1));
    const side = SideSummary(accuracy: 80, counts: {});
    await store.saveAnalysis(
      'g',
      const {},
      const GameSummary(white: side, black: side),
    );
    await store.saveExercises('g', const [], played: game(null));
    expect(await store.gamesWithoutTraining(), ['g']);
    await store.saveExercises('g', const [], played: game(TimeUse.none));
    expect(await store.gamesWithoutTraining(), isEmpty);
  });
}
