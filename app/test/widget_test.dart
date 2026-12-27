// Alohida oynalar soxtasi uchun.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member

import 'dart:convert';
import 'dart:ui' show FlutterView, Scene, SemanticsUpdate;

import 'package:analysis_core/analysis_core.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/game_analysis.dart';
import 'package:patzer2gm/l10n/language.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/main.dart';
import 'package:patzer2gm/strong_net.dart';
import 'package:patzer2gm/screens/coach_screen.dart';
import 'package:patzer2gm/screens/favorites_screen.dart';
import 'package:patzer2gm/screens/game_screen.dart';
import 'package:patzer2gm/screens/games_screen.dart';
import 'package:patzer2gm/screens/main_screen.dart';
import 'package:patzer2gm/screens/play_screen.dart';
import 'package:patzer2gm/screens/settings_screen.dart';
import 'package:patzer2gm/screens/training_screen.dart';
import 'package:patzer2gm/theme.dart';
import 'package:patzer2gm/widgets/app_shell.dart';
import 'package:patzer2gm/widgets/coach_avatar.dart';
import 'package:patzer2gm/widgets/coach_card.dart';
import 'package:patzer2gm/widgets/coach_pager.dart';
import 'package:patzer2gm/widgets/eval_chart.dart';
import 'package:patzer2gm/widgets/game_card.dart';
import 'package:patzer2gm/widgets/game_window.dart';
import 'package:patzer2gm/widgets/glyph_badge.dart';
import 'package:patzer2gm/widgets/mistake_slider.dart';
import 'package:patzer2gm/widgets/move_list.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Move, Side, Square;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/src/foundation/_features.dart';
import 'package:flutter/src/widgets/_window.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> _game(int i) => {
  'id': 'game${i.toString().padLeft(4, '0')}',
  'rated': true,
  'variant': 'standard',
  'speed': 'blitz',
  'status': 'mate',
  'createdAt': 1700000000000 - i * 1000,
  'winner': 'black',
  'players': {
    'white': {
      'user': {'name': 'Raqib$i', 'id': 'raqib$i'},
      'rating': 1500,
    },
    'black': {
      'user': {'name': 'Tester', 'id': 'tester'},
      'rating': 1510,
    },
  },
  'moves': 'f3 e5 g4 Qh4#',
  'clocks': [18000, 17900, 17800, 17700],
  'lastFen': 'rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3',
};

/// 70 ta o'yini bor soxta Lichess.
class _FakeLichess {
  _FakeLichess({this.moves, this.count = 70});

  final int count;

  /// Berilsa, barcha o'yinlar shu yurishlardan iborat.
  final String? moves;
  final gameRequests = <Uri>[];
  final exportedIds = <String>[];
  int gamesStatus = 200;

  /// Ro'yxat ochilgandan keyin o'ynalgan yangi o'yinlar soni.
  int newer = 0;

  late final client = LichessClient(
    httpClient: MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/user/Tester' || path == '/api/user/Raqib0') {
        return http.Response(
          jsonEncode({
            'id': path.split('/').last.toLowerCase(),
            'username': path.split('/').last,
            'count': {'all': 70},
          }),
          200,
        );
      }
      if (path == '/api/games/export/_ids') {
        exportedIds.add(request.body);
        final ids = request.body.split(',');
        return http.Response(
          [
            for (var i = 0; i < 70; i++)
              if (ids.contains(_game(i)['id'])) jsonEncode(_game(i)),
          ].join('\n'),
          200,
        );
      }
      if (path.startsWith('/api/games/user/')) {
        gameRequests.add(request.url);
        if (gamesStatus != 200) return http.Response('', gamesStatus);
        final query = request.url.queryParameters;
        final until = int.parse(query['until'] ?? '9999999999999');
        final games = [for (var i = -newer; i < count; i++) _game(i)]
            .where((g) => (g['createdAt'] as int) <= until)
            .take(int.parse(query['max']!));
        return http.Response(
          games.map((g) => jsonEncode({...g, 'moves': ?moves})).join('\n'),
          200,
        );
      }
      return http.Response('', 404);
    }),
  );
}

/// `Tester` ning bitta o'yini bor soxta Chess.com.
final _chessCom = MockClient((request) async {
  const player = '/pub/player/tester';
  return switch (request.url.path) {
    player => http.Response(
      '{"username":"tester","url":"https://www.chess.com/member/Tester"}',
      200,
    ),
    '$player/games/archives' => http.Response(
      '{"archives":["https://api.chess.com$player/games/2026/12"]}',
      200,
    ),
    '$player/games/2026/12' => http.Response(
      jsonEncode({
        'games': [
          {
            'uuid': 'cc-1',
            'end_time': 1797773696,
            'rated': true,
            'time_class': 'rapid',
            'rules': 'chess',
            'pgn': '1. f3 e5 2. g4 Qh4# 0-1',
            'white': {
              'username': 'Tester',
              'rating': 900,
              'result': 'checkmated',
            },
            'black': {'username': 'Boshqa', 'rating': 950, 'result': 'win'},
          },
        ],
      }),
      200,
    ),
    _ => http.Response('', 404),
  };
});

/// `f3 e5 g4 Qh4#` uchun tayyor javoblar: 2-oq yurish qo'pol xato.
class _FakeEngine implements ChessEngine {
  int calls = 0;
  bool disposed = false;
  Duration delay = Duration.zero;
  Duration longest = Duration.zero;

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    calls++;
    if (moveTime > longest) longest = moveTime;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    EngineLine line(Score score, String pv) =>
        EngineLine(score: score, depth: 20, pv: pv.split(' '));
    return switch (moves.length) {
      0 => [line(const Score.cp(20), 'e2e4 e7e5')],
      1 => [line(const Score.cp(0), 'e7e5 e2e4')],
      2 => [line(const Score.cp(-10), 'e2e4 b8c6')],
      _ => [line(const Score.mate(-1), 'd8h4')],
    };
  }

  @override
  void stop() {}

  @override
  Future<void> dispose() async => disposed = true;
}

/// Chuqurroq qarasa, 2-yurishdan oldin ham mag'lubiyat turgan ekan.
class _SecondThoughts extends _FakeEngine {
  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    if (moves.length == 2 && moveTime >= const Duration(seconds: 5)) {
      return const [
        EngineLine(score: Score.mate(-2), depth: 30, pv: ['e2e4']),
      ];
    }
    return super.analyse(
      initialFen: initialFen,
      moves: moves,
      turn: turn,
      moveTime: moveTime,
    );
  }
}

/// `e4 d5 exd5`: hech kim xato qilmaydi.
class _CalmEngine extends _FakeEngine {
  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async => [
    EngineLine(
      score: const Score.cp(20),
      depth: 20,
      pv: [
        ['e2e4', 'd7d5', 'e4d5', 'd8d5'][moves.length],
      ],
    ),
  ];
}

/// Na3 yurishidan keyin f6 dagi ot e4 dagi himoyasiz piyodani oladi.
class _HangingPawnEngine extends _FakeEngine {
  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async => [
    if (moves.length < 3)
      EngineLine(
        score: const Score.cp(30),
        depth: 20,
        pv: [
          ['e2e4', 'g8f6', 'e4e5'][moves.length],
        ],
      )
    else
      const EngineLine(
        score: Score.cp(-150),
        depth: 20,
        pv: ['f6e4', 'd2d3', 'e4f6', 'g1f3', 'g7g6'],
      ),
  ];
}

Future<Widget> _app(
  _FakeLichess lichess, {
  ChessEngine? engine,
  TextStorage? storage,
  DeviceStatus device = const DeviceStatus(),
}) async {
  final store = AppStore(storage ?? MemoryStorage());
  await store.loadProfiles();
  return Patzer2GmApp(
    services: AppServices(
      clients: [
        lichess.client,
        ChessComClient(httpClient: _chessCom),
      ],
      engineFactory: ({netPath, gentle = false}) async => engine,
      store: store,
      strongNet: StrongNet(
        directory: null,
        sources: const [],
        size: 1,
        sha256Hex: '',
      ),
      readDevice: () async => device,
      settings: AppSettings(storage ?? MemoryStorage()),
    ),
  );
}

Future<void> _openGames(
  WidgetTester tester,
  _FakeLichess lichess, {
  ChessEngine? engine,
  String username = 'Tester',
  TextStorage? storage,
  DeviceStatus device = const DeviceStatus(),
}) async {
  await tester.pumpWidget(
    await _app(lichess, engine: engine, storage: storage, device: device),
  );
  await tester.enterText(find.byType(TextField), 'lichess.org/@/$username');
  await tester.ensureVisible(find.byType(FilledButton));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(FilledButton));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Bo'limga pastki yoki yon paneldan o'tadi.
Future<void> _openTab(WidgetTester tester, String title) async {
  await tester.tap(
    find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is NavigationBar || w is NavigationRail,
      ),
      matching: find.text(title),
    ),
  );
  await tester.pumpAndSettle();
}

/// Test shrifti haqiqiysidan ikki baravar keng: usiz har bir gap slaydlarga
/// bo'linib ketardi.
void _useNarrowText(WidgetTester tester) {
  tester.platformDispatcher.textScaleFactorTestValue = 0.6;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Haqiqiy oyna o'rnida: faqat ochilgan va yopilganini eslab qoladi.
class _FakeWindows extends Fake implements WindowingOwner {
  _FakeWindows(this._view);

  final TestFlutterView _view;
  final windows = <_FakeWindow>[];

  @override
  WindowController createWindowController({
    required WindowControllerDelegate delegate,
    Size? size,
    BoxConstraints? constraints,
    required bool resizable,
    String? title,
  }) {
    final window = _FakeWindow(
      _FakeView(_view, 100 + windows.length),
      title!,
      delegate,
    );
    windows.add(window);
    return window;
  }
}

class _FakeWindow extends WindowController {
  _FakeWindow(FlutterView view, this.title, this._delegate) : super.empty() {
    rootView = view;
  }

  final WindowControllerDelegate _delegate;

  @override
  final String title;

  @override
  bool isDestroyed = false;

  @override
  Size get contentSize => rootView.physicalSize;

  @override
  bool get isActivated => true;

  @override
  bool get isMaximized => false;

  @override
  bool get isMinimized => false;

  @override
  bool get isFullscreen => false;

  @override
  void destroy() {
    if (isDestroyed) return;
    isDestroyed = true;
    _delegate.onWindowDestroyed();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeView extends TestFlutterView {
  _FakeView(TestFlutterView view, this.viewId)
    : super(
        view: view,
        platformDispatcher: view.platformDispatcher,
        display: view.display,
      );

  @override
  final int viewId;

  @override
  void render(Scene scene, {Size? size}) {}

  @override
  void updateSemantics(SemanticsUpdate update) {}
}

void main() {
  testWidgets("barcha o'yinlar sahifalab yuklanadi", (tester) async {
    final lichess = _FakeLichess();
    await _openGames(tester, lichess);
    expect(find.text("Lichess · 70 ta o'yin"), findsOneWidget);
    expect(find.text('Raqib0 (1500)'), findsOneWidget);
    expect(find.text("G'alaba"), findsWidgets);
    expect(lichess.gameRequests, hasLength(1));

    for (
      var i = 0;
      i < 60 && find.text("Barcha o'yinlar yuklandi.").evaluate().isEmpty;
      i++
    ) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text("Barcha o'yinlar yuklandi."), findsOneWidget);
    expect(find.text('Raqib69 (1500)'), findsOneWidget);
    expect(lichess.gameRequests, hasLength(2));
  });

  // Telefon, telefon yonboshlagan, planshet, kompyuter.
  for (final size in const [
    Size(360, 640),
    Size(390, 844),
    Size(844, 390),
    Size(820, 1180),
    Size(1280, 720),
    Size(1920, 1080),
  ]) {
    testWidgets("o'yin ko'rib chiqiladi ($size)", (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final engine = _FakeEngine();
      await _openGames(
        tester,
        _FakeLichess(),
        engine: engine,
        username: 'Raqib0',
      );
      // Yonboshlagan telefonda birinchi karta pastroqda.
      if (find.text('Tester (1510)').evaluate().isEmpty) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
        await tester.pump();
      }
      await tester.ensureVisible(find.text('Tester (1510)').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tester (1510)').first);
      await tester.pumpAndSettle();

      StaticChessboard board() =>
          tester.widget(find.byType(StaticChessboard).last);
      expect(engine.calls, 8);
      expect(board().orientation, Side.white);
      expect(board().size, greaterThan(size.shortestSide * 0.5));
      expect(find.textContaining("1 ta qo'pol xato"), findsOneWidget);

      // Boshlovchi bitta tugma bilan o'z xatosiga o'tadi.
      await tester.tap(find.text('Muhim lahzalar (1)'));
      await tester.pumpAndSettle();
      expect(find.text("Qo'pol xato"), findsOneWidget);
      // Tik telefonda izoh sahifalarga bo'lingan va ekranga to'liq sig'adi.
      final paged = size.height > size.width;
      Future<void> openPage(String name) async {
        if (!paged) return;
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
      }

      if (size.height > 700 || !paged) {
        expect(find.text('Siz: Piyoda g4 ga yurdi'), findsOneWidget);
      }
      if (paged) {
        for (final page in tester.stateList<ScrollableState>(
          find.descendant(
            of: find.byType(CoachPager),
            matching: find.byType(Scrollable),
          ),
        )) {
          if (page.position.axis == Axis.vertical) {
            expect(page.position.maxScrollExtent, 0);
          }
        }
      }
      expect(
        find.text("Ehtiyot bo'ling: endi raqib 1 yurishda mat qila oladi."),
        findsOneWidget,
      );
      expect(
        {
          for (final a in board().shapes.whereType<Arrow>())
            '${a.orig.name}${a.dest.name}',
        },
        {'e2e4', 'd8h4', 'g2g4'},
      );
      await openPage('Yaxshisi');
      expect(find.text('Siz uchun yaxshiroq yurish'), findsOneWidget);
      expect(find.text('Piyoda e4 ga'), findsOneWidget);
      // O'z yurishi faqat bir marta, tepada yoziladi.
      expect(
        find.textContaining('Piyoda g4 ga'),
        paged ? findsNothing : findsOneWidget,
      );
      if (paged) {
        // Doskada faqat ochiq sahifaning chiziqlari.
        final arrows = {
          for (final a in board().shapes.whereType<Arrow>())
            '${a.orig.name}${a.dest.name}',
        };
        expect(arrows, contains('e2e4'));
        expect(arrows, isNot(contains('d8h4')));
      }
      await openPage('Javob');
      expect(board().settings.enableCoordinates, isTrue);

      // Raqib javobi doskada o'ynab ko'rsatiladi va o'yinga qaytiladi.
      final atMistake = board().fen;
      expect(find.text('Raqibning eng kuchli javobi'), findsOneWidget);
      final reply = paged
          ? find.byTooltip("Doskada o'ynab ko'rsatish")
          : find.text('Raqibning eng kuchli javobi');
      await tester.ensureVisible(reply);
      await tester.pumpAndSettle();
      await tester.tap(reply);
      await tester.pump(const Duration(seconds: 1));
      expect(board().fen, contains('6Pq'));
      expect(find.text('1 / 1'), findsOneWidget);
      expect(find.textContaining('Natija: mat'), findsOneWidget);
      await tester.pumpAndSettle();
      final back = find.text("O'yinga qaytish");
      await tester.ensureVisible(back);
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(board().fen, atMistake);
      // Qaytganda o'sha sahifa ochiq.
      expect(find.text('Raqibning eng kuchli javobi'), findsOneWidget);

      // Bir yurish oldin: tavsiya ham, aslida qilingan yurish ham ko'rinadi.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(board().fen, isNot(atMistake));
      expect({
        for (final a in board().shapes.whereType<Arrow>())
          '${a.orig.name}${a.dest.name}',
      }, containsAll(['e2e4', 'g2g4']));
      await tester.fling(
        find.byType(StaticChessboard).last,
        const Offset(-200, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(board().fen, atMistake);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(engine.disposed, isTrue);
    });
  }

  testWidgets("sig'magan izoh nuqtali slaydlarga bo'linadi", (tester) async {
    await _openGames(
      tester,
      _FakeLichess(moves: 'e4 Nf6 Na3'),
      engine: _HangingPawnEngine(),
      username: 'Raqib0',
    );
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 763);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nega'));
    await tester.pumpAndSettle();

    final pager = find.byType(PageView).last;
    String shown() => tester
        .widgetList<Text>(
          find.descendant(of: pager, matching: find.byType(Text)),
        )
        .map((t) => t.data)
        .join(' ');
    final count = int.parse(
      tester
          .widgetList<Semantics>(find.byType(Semantics))
          .map((s) => s.properties.label ?? '')
          .firstWhere(RegExp(r'^1/\d$').hasMatch)
          .substring(2),
    );
    expect(count, greaterThan(1));
    final read = [shown()];
    for (var i = 1; i < count; i++) {
      await tester.drag(pager, const Offset(-300, 0));
      await tester.pumpAndSettle();
      read.add(shown());
      for (final page in tester.stateList<ScrollableState>(
        find.descendant(of: pager, matching: find.byType(Scrollable)),
      )) {
        if (page.position.axis == Axis.vertical) {
          expect(page.position.maxScrollExtent, 0);
        }
      }
    }
    expect(read.join(' '), contains('e4 dagi piyodangizga hujum qilgan edi'));
    // Slaydlar bitta bo'limniki: doska o'zgarmaydi.
    expect(
      tester
          .widget<StaticChessboard>(find.byType(StaticChessboard).last)
          .shapes
          .whereType<Circle>()
          .single
          .orig,
      Square.e4,
    );
  });

  testWidgets("xatoning sababi doskada qizil bilan ko'rsatiladi", (
    tester,
  ) async {
    await _openGames(
      tester,
      _FakeLichess(moves: 'e4 Nf6 Na3'),
      engine: _HangingPawnEngine(),
      username: 'Raqib0',
    );
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pumpAndSettle();
    _useNarrowText(tester);
    tester.view.physicalSize = const Size(390, 763);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nega'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('e4 dagi piyodangizga hujum qilgan edi'),
      findsOneWidget,
    );
    final shapes = tester
        .widget<StaticChessboard>(find.byType(StaticChessboard).last)
        .shapes;
    expect(shapes.whereType<Circle>().single.orig, Square.e4);
    final arrow = shapes.whereType<Arrow>().single;
    expect((arrow.orig, arrow.dest), (Square.f6, Square.e4));
  });

  testWidgets("yurish g'oyasi izohda va doskada", (tester) async {
    await _openGames(
      tester,
      _FakeLichess(moves: 'e4 d5 exd5'),
      engine: _CalmEngine(),
      username: 'Raqib0',
    );
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pumpAndSettle();
    Set<String> arrows(Color color) => {
      for (final a
          in tester
              .widget<StaticChessboard>(find.byType(StaticChessboard).last)
              .shapes
              .whereType<Arrow>())
        if (a.color.withValues(alpha: 1) == color)
          '${a.orig.name}${a.dest.name}',
    };
    Future<void> next() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
    }

    await next();
    expect(find.textContaining('Markazni egallaydi'), findsOneWidget);
    expect(find.text("Raqibning g'oyasi"), findsNothing);

    // Raqib yurishida avval o'z javobi, g'oya esa so'ralganda chiziladi.
    await next();
    expect(find.text("E4 dagi piyodangizga hujum qiladi."), findsOneWidget);
    expect(arrows(ideaColor), isEmpty);
    expect(arrows(replyMoveColor), isNotEmpty);
    final show = find.text("Doskada ko'rsat");
    await tester.ensureVisible(show);
    await tester.pumpAndSettle();
    await tester.tap(show);
    await tester.pumpAndSettle();
    expect(arrows(ideaColor), {'d5e4'});
    expect(arrows(replyMoveColor), isEmpty);
    await tester.tap(find.text('Yashirish'));
    await tester.pumpAndSettle();
    expect(arrows(ideaColor), isEmpty);
    expect(arrows(replyMoveColor), isNotEmpty);
  });

  testWidgets("kompyuterda o'yin alohida oynada ochiladi", (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    enableGameWindows();
    final oldOwner = tester.binding.windowingOwner;
    final owner = _FakeWindows(tester.view);
    tester.binding.windowingOwner = owner;
    try {
      await _openGames(
        tester,
        _FakeLichess(),
        engine: _FakeEngine(),
        username: 'Raqib0',
      );
      Future<void> open(String text) async {
        await tester.ensureVisible(find.text(text).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(text).first);
        await tester.pumpAndSettle();
      }

      await open('Tester (1510)');
      expect(owner.windows.single.title, 'Raqib0 – Tester');
      // Ro'yxat o'z oynasida qoladi, o'yin oynasida ortga tugmasi yo'q.
      final screen = find.byType(GameScreen);
      expect(tester.viewOf(screen), owner.windows.single.rootView);
      expect(tester.viewOf(find.byType(GamesScreen)), tester.view);
      expect(find.byType(BackButton), findsNothing);

      // O'sha o'yin ikkinchi marta ochilmaydi, boshqasi ochiladi.
      await open('Tester (1510)');
      expect(owner.windows, hasLength(1));
      await tester.tap(find.text('Tester (1510)').at(1));
      await tester.pumpAndSettle();
      expect(owner.windows, hasLength(2));
      expect(screen, findsNWidgets(2));
      owner.windows.last.destroy();
      await tester.pumpAndSettle();
      expect(screen, findsOneWidget);

      // Mashq ham shu oynada ochiladi va o'yinga qaytadi.
      final practice = find.text('Xatolarni mashq qilish (1)');
      await tester.ensureVisible(practice);
      await tester.pumpAndSettle();
      await tester.tap(practice);
      await tester.pumpAndSettle();
      expect(
        tester.viewOf(find.byType(TrainingScreen)),
        owner.windows.first.rootView,
      );
      // Esc avval o'yinga qaytaradi, keyin faqat shu oynani yopadi.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(TrainingScreen), findsNothing);
      expect(screen, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(owner.windows.first.isDestroyed, isTrue);
      expect(find.byType(GamesScreen), findsOneWidget);

      // Yopilgan o'yin qayta ochiladi, profil almashsa oynalar yopiladi.
      expect(screen, findsNothing);
      await open('Tester (1510)');
      expect(screen, findsOneWidget);
      await tester
          .widget<GameWindows>(find.byType(GameWindows))
          .services
          .store
          .logOut();
      await tester.pumpAndSettle();
      expect(screen, findsNothing);
      expect(owner.windows.every((w) => w.isDestroyed), isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    } finally {
      tester.binding.windowingOwner = oldOwner;
      isWindowingEnabled = false;
      tester.view.reset();
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets("kompyuterda ustoz bilan o'yin ham alohida oynada", (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    enableGameWindows();
    final oldOwner = tester.binding.windowingOwner;
    final owner = _FakeWindows(tester.view);
    tester.binding.windowingOwner = owner;
    try {
      await _openGames(tester, _FakeLichess(), username: 'Raqib0');
      await _openTab(tester, "O'ynash");
      final tile = find.text("Ustoz bilan o'yin");
      await tester.tap(tile);
      await tester.pumpAndSettle();
      final coach = find.byType(CoachScreen);
      expect(owner.windows.single.title, "Ustoz bilan o'yin");
      expect(tester.viewOf(coach), owner.windows.single.rootView);
      expect(tester.viewOf(find.byType(PlayScreen)), tester.view);

      // Kartaning o'zi ochiq oynadagi o'yinni almashtirmaydi.
      final first = tester.state(coach);
      await tester.tap(tile.first);
      await tester.pumpAndSettle();
      expect(owner.windows, hasLength(1));
      expect(tester.state(coach), same(first));

      // Boshqa joydan boshlangan o'yin esa shu oynaning o'zida ochiladi.
      final context = tester.element(find.byType(PlayScreen));
      await openCoach(
        context,
        services: tester.widget<GameWindows>(find.byType(GameWindows)).services,
        game: CoachGame(side: Side.black),
      );
      await tester.pumpAndSettle();
      expect(owner.windows, hasLength(1));
      expect(tester.widget<CoachScreen>(coach).game?.side, Side.black);

      owner.windows.single.destroy();
      await tester.pumpAndSettle();
      expect(coach, findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    } finally {
      tester.binding.windowingOwner = oldOwner;
      isWindowingEnabled = false;
      tester.view.reset();
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets("alohida oyna ochilmasa, o'yin shu oynada ochiladi", (
    tester,
  ) async {
    await _openGames(tester, _FakeLichess(), username: 'Raqib0');
    await tester.ensureVisible(find.text('Tester (1510)').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsNothing);
  });

  testWidgets("Esc ortga qaytaradi, asosiy sahifani yopmaydi", (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _openGames(tester, _FakeLichess());
    Future<void> esc() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Sevimlilar'));
    await tester.pumpAndSettle();
    expect(find.byType(FavoritesScreen), findsOneWidget);
    await esc();
    expect(find.byType(FavoritesScreen), findsNothing);
    expect(find.byType(GamesScreen), findsOneWidget);

    // Ustidagi oynacha yopiladi, sahifa qoladi.
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    await esc();
    expect(find.byType(BottomSheet), findsNothing);

    // Matn kiritilayotganda ham ishlaydi: qidiruv tozalanadi.
    await tester.enterText(find.byType(TextField), 'Raqib7');
    await tester.pumpAndSettle();
    await esc();
    expect(find.text('Raqib7'), findsNothing);

    await esc();
    await esc();
    expect(find.byType(GamesScreen), findsOneWidget);
  });

  testWidgets("tepaga qaytish tugmasi pastda chiqadi", (tester) async {
    for (final size in const [Size(360, 640), Size(1280, 720)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await _openGames(tester, _FakeLichess());
      final button = find.byTooltip('Tepaga qaytish');
      final list = find.byType(CustomScrollView);
      ScrollPosition position() => tester
          .state<ScrollableState>(
            find.descendant(of: list, matching: find.byType(Scrollable)).first,
          )
          .position;
      expect(button, findsNothing);
      await tester.drag(list, const Offset(0, -2500));
      await tester.pumpAndSettle();
      expect(position().pixels, greaterThan(size.height));
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(position().pixels, 0);
      expect(button, findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
    tester.view.reset();
  });

  testWidgets('sozlamalar darhol kuchga kiradi va saqlanadi', (tester) async {
    final storage = MemoryStorage();
    await _openGames(tester, _FakeLichess(), storage: storage);
    await _openTab(tester, 'Sozlamalar');
    BuildContext context() => tester.element(find.byType(SettingsScreen));

    await tester.tap(find.text("Qorong'i"));
    await tester.pumpAndSettle();
    expect(Theme.of(context()).brightness, Brightness.dark);
    await tester.tap(find.text('Jigarrang'));
    await tester.pumpAndSettle();
    expect(context().boardTheme, BoardTheme.brown);

    final reopened = AppSettings(storage);
    await reopened.load();
    expect(reopened.themeMode, ThemeMode.dark);
    expect(reopened.board, BoardTheme.brown);
  });

  testWidgets('raqib yurishi va belgilar izohi', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _openGames(tester, _FakeLichess(), engine: _FakeEngine());
    await tester.tap(find.text('Raqib0 (1500)'));
    await tester.pumpAndSettle();

    // O'yinni burgan yurish xulosada turadi va bosilsa o'sha joyga o'tadi.
    await tester.tap(find.text("O'yin shu yerda burildi"));
    await tester.pumpAndSettle();
    expect(find.text('Raqib: Piyoda g4 ga yurdi'), findsOneWidget);
    // Raqib adashdi: ustoz foydalanuvchi tomonida, shuning uchun xursand.
    final coach = tester.widget<CoachAvatar>(find.byType(CoachAvatar));
    expect(coach.mood, CoachMood.proud);
    // Ustoz foydalanuvchi o'ynagan rangda.
    expect(coach.side, Side.black);
    expect(find.textContaining('% → 100%'), findsOneWidget);
    // Har bir tavsiya kimniki ekani aytiladi.
    expect(find.text('Raqib uchun yaxshiroq yurish'), findsOneWidget);
    expect(find.text('Sizning eng kuchli javobingiz'), findsOneWidget);
    // Tavsiya o'yindagi yurishning o'zi: ikkinchi marta yozilmaydi.
    expect(find.text("O'yinda aynan shunday yurdingiz"), findsOneWidget);
    expect(find.textContaining("O'yinda siz:"), findsNothing);
    // Raqibga tavsiya doskada chizilmaydi.
    expect(
      tester
          .widget<StaticChessboard>(find.byType(StaticChessboard).last)
          .shapes
          .whereType<Arrow>()
          .map((a) => '${a.orig.name}${a.dest.name}'),
      ['d8h4'],
    );
    // Izoh to'liq ko'rinadi, grafik darhol ostida, qolgan joy jadvalniki.
    Rect rect(Type type) => tester.getRect(find.byType(type));
    void expectNoGap() {
      expect(
        rect(EvalChart).top - rect(CoachCard).bottom,
        inInclusiveRange(0, 20),
      );
      expect(
        rect(MoveTable).top - rect(EvalChart).bottom,
        inInclusiveRange(0, 20),
      );
    }

    expectNoGap();
    final table = rect(MoveTable);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expectNoGap();
    expect(rect(MoveTable).bottom, table.bottom);
    expect(rect(MoveTable).height, isNot(table.height));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();

    // Raqib xatosi foydalanuvchi nuqtayi nazaridan tushuntiriladi.
    expect(find.textContaining('endi siz 1 yurishda mat'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.help_outline));
    await tester.pumpAndSettle();
    expect(find.text('Yashil chiziq'), findsOneWidget);
  });

  testWidgets('tahlil saqlanadi va qayta hisoblanmaydi', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final storage = MemoryStorage();
    final first = _FakeEngine();
    await _openGames(
      tester,
      _FakeLichess(),
      engine: first,
      username: 'Raqib0',
      storage: storage,
    );
    expect(find.byType(GlyphBadge), findsNothing);
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pumpAndSettle();
    expect(first.calls, 8);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // Faqat ko'rilgan o'yinda: bitta "??", slaydda ham o'sha xato.
    final blunder = find.descendant(
      of: find.byType(GameCard),
      matching: find.byTooltip("Qo'pol xato"),
    );
    expect(blunder, findsOneWidget);

    // Ilova qayta ochildi: profil ham, tahlil ham esda.
    await tester.pumpWidget(const SizedBox());
    final second = _FakeEngine();
    await tester.pumpWidget(
      await _app(_FakeLichess(), engine: second, storage: storage),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text("Lichess · 70 ta o'yin"), findsOneWidget);
    expect(blunder, findsOneWidget);
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pumpAndSettle();
    expect(find.textContaining("1 ta qo'pol xato"), findsOneWidget);
    expect(second.calls, 0);

    // Chuqur tahlil to'xtatiladi, keyin qolgan joyidan davom etadi.
    second.delay = const Duration(seconds: 1);
    // Faqat xato atrofidagi ikki pozitsiya: qolgani kitobda bor.
    final deep = find.text('Chuqurroq tahlil (~10 soniya)');
    await tester.tap(deep);
    await tester.pump();
    await tester.tap(find.text("To'xtatish"));
    await tester.pump();
    expect(find.text("To'xtayapti..."), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(second.calls, 1);
    expect(find.text('Chuqur tahlil natijasi'), findsNothing);
    await tester.tap(deep);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(second.calls, 2);
    expect(find.textContaining('Chuqurroq tahlil'), findsNothing);
    expect(find.textContaining("Hech narsa o'zgarmadi"), findsOneWidget);
  });

  testWidgets("chuqur tahlil o'zgartirgan yurishlar ko'rsatiladi", (
    tester,
  ) async {
    final storage = MemoryStorage();
    await _openGames(
      tester,
      _FakeLichess(),
      engine: _SecondThoughts(),
      storage: storage,
    );
    await tester.tap(find.text('Raqib0 (1500)'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Chuqurroq tahlil'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Chuqurroq tahlil'));
    await tester.pumpAndSettle();
    expect(find.text("1 ta xato bekor bo'ldi."), findsOneWidget);
    final change = find.textContaining('2. g4 · xato emas ekan');
    await tester.ensureVisible(change);
    await tester.tap(change);
    await tester.pumpAndSettle();

    // Yurishda ham turadi, yopilsa faqat o'yin boshida qoladi.
    await tester.ensureVisible(find.byTooltip('Yopish'));
    await tester.tap(find.byTooltip('Yopish'));
    await tester.pumpAndSettle();
    expect(find.text('Chuqur tahlil natijasi'), findsNothing);
    await tester.tap(find.byTooltip('Oldingi yurish'));
    await tester.tap(find.byTooltip('Oldingi yurish'));
    await tester.tap(find.byTooltip('Oldingi yurish'));
    await tester.pumpAndSettle();
    expect(find.text('Chuqur tahlil natijasi'), findsOneWidget);
  });

  testWidgets("til almashsa, ochiq sahifa ham o'zgaradi", (tester) async {
    final storage = MemoryStorage();
    await _openGames(tester, _FakeLichess(), storage: storage);
    await _openTab(tester, 'Sozlamalar');
    await tester.tap(find.text('Русский'));
    await tester.pumpAndSettle();
    expect(find.text('Настройки'), findsNWidgets(2));
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsNWidgets(2));
    await _openTab(tester, 'Home');
    expect(find.text('Lichess · 70 games'), findsOneWidget);

    final saved = AppSettings(storage);
    await saved.load();
    expect(saved.language, AppLanguage.en);
  });

  testWidgets("tahlil darajasi va o'zi boshlanishi sozlanadi", (tester) async {
    final storage = MemoryStorage();
    await storage.write(
      'settings',
      '{"analysisLevel":"thorough","autoAnalyse":false}',
    );
    final engine = _FakeEngine();
    final app = await _app(_FakeLichess(), engine: engine, storage: storage);
    final settings = (app as Patzer2GmApp).services.settings;
    await settings.load();
    await tester.pumpWidget(app);
    await tester.enterText(find.byType(TextField), 'Tester');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Raqib0 (1500)'));
    await tester.pumpAndSettle();
    expect(engine.calls, 0);
    await tester.tap(find.textContaining('Tahlilni boshlash'));
    await tester.pumpAndSettle();
    expect(engine.calls, 8);
    expect(engine.longest, const Duration(seconds: 1));

    // Tugagan tahlil daraja almashsa ham tayyor hisoblanadi.
    settings.analysisLevel = AnalysisLevel.fast;
    await tester.pumpAndSettle();
    expect(find.textContaining('Tahlilni boshlash'), findsNothing);
  });

  Future<void> openMenu(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('Profil menyusi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  testWidgets('sevimlilar, profillar va chiqish', (tester) async {
    final storage = MemoryStorage();
    await _openGames(tester, _FakeLichess(), storage: storage);
    // Profilga kirgach orqaga qaytadigan joy yo'q.
    expect(find.byType(BackButton), findsNothing);
    await tester.tap(find.byTooltip("Sevimlilarga qo'shish").first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sevimlilar (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Raqib0 (1500)'), findsOneWidget);
    expect(find.text('Raqib1 (1500)'), findsNothing);
    await tester.tap(find.byTooltip('Sevimlilardan olish'));
    await tester.pumpAndSettle();
    expect(find.text("Hali sevimli o'yin yo'q"), findsOneWidget);
    await tester.tap(find.text("O'yin tanlash"));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip("Sevimlilarga qo'shish").first);
    await tester.pumpAndSettle();

    await openMenu(tester, "Profil qo'shish");
    expect(find.byType(BackButton), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Raqib0');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('Raqib0'), findsOneWidget);
    expect(find.text('Sevimlilar'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);

    await openMenu(tester, 'Tester');
    expect(find.text('Sevimlilar (1)'), findsOneWidget);

    await openMenu(tester, 'Profildan chiqish');
    expect(find.textContaining("1 ta sevimli o'yin"), findsOneWidget);
    await tester.tap(find.text('Bekor qilish'));
    await tester.pumpAndSettle();
    expect(find.text('Sevimlilar (1)'), findsOneWidget);
    await openMenu(tester, 'Profildan chiqish');
    await tester.tap(find.text('Chiqish va tozalash'));
    await tester.pumpAndSettle();
    // Qolgan profil ochiladi, chiqilganining ma'lumoti yo'q.
    expect(find.text('Raqib0'), findsOneWidget);
    expect(await storage.read('users/tester/favorites'), isNull);

    await openMenu(tester, 'Profildan chiqish');
    await tester.tap(find.text('Chiqish va tozalash'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets("o'yindagi xato mashqqa aylanadi", (tester) async {
    final storage = MemoryStorage();
    Future<void> tapSquare(String name) async {
      final board = tester.getRect(find.byType(Chessboard));
      final square = Square.fromName(name);
      final cell = board.width / 8;
      await tester.tapAt(
        board.bottomLeft +
            Offset((square.file + 0.5) * cell, -(square.rank + 0.5) * cell),
      );
      await tester.pump();
    }

    Future<void> move(String from, String to) async {
      await tapSquare(from);
      await tapSquare(to);
      await tester.pumpAndSettle();
    }

    await _openGames(
      tester,
      _FakeLichess(),
      engine: _FakeEngine(),
      username: 'Raqib0',
      storage: storage,
    );
    expect(find.textContaining('shu yerda mashqqa aylanadi'), findsOneWidget);
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pumpAndSettle();
    expect(find.text('Xatolarni mashq qilish (1)'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Xato asosiy sahifadagi slaydda ham chiqadi va mashqni ochadi.
    expect(find.text("Tester bilan o'yinda"), findsOneWidget);
    expect(find.text("Raqib matini ko'rmaslik"), findsOneWidget);
    expect(find.text('Piyoda g4 ga yurdi'), findsOneWidget);
    await tester.tap(find.text("To'g'risini topish"));
    await tester.pumpAndSettle();
    expect(find.text('Yaxshiroq yurishni toping'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await _openTab(tester, 'Mashq');
    expect(find.text('1 ta mashq tayyor'), findsOneWidget);
    expect(find.text('1 ta yangi'), findsOneWidget);
    expect(find.text("Raqib matini ko'rmaslik"), findsOneWidget);
    expect(find.text("O'yin boshi"), findsOneWidget);
    expect(find.text('Vaqt tanqisligidagi xatolar'), findsNothing);
    await tester.tap(find.text('Boshlash'));
    await tester.pumpAndSettle();
    expect(find.text("O'yinda siz: Piyoda g4 ga yurdi"), findsOneWidget);
    await move('g2', 'g4');
    expect(find.text("Bu o'yindagi xatoning o'zi"), findsOneWidget);
    await tester.tap(find.text('Qayta urinish'));
    await tester.pumpAndSettle();
    // Saqlangan variantlarda yo'q yurishni dvijok tekshiradi.
    await move('a2', 'a3');
    expect(find.text('Bu ham yaxshi yurish!'), findsOneWidget);
    expect(find.text('Eng kuchlisi: Piyoda e4 ga.'), findsOneWidget);

    // Birinchi urinishda topilmagani mashg'ulot oxirida qaytadi.
    await tester.tap(find.text('Keyingi'));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
    await tester.tap(find.text('Maslahat'));
    await tester.pumpAndSettle();
    expect(find.textContaining('piyoda.'), findsOneWidget);
    await move('e2', 'e4');
    expect(find.text('Barakalla, topdingiz!'), findsOneWidget);
    await tester.tap(find.text("Davomini ko'rsat"));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.tap(find.text('Yakunlash'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 ta mashqdan 0 tasini'), findsOneWidget);
    await tester.tap(find.text('Tugatish'));
    await tester.pumpAndSettle();
    expect(find.text('Bugungi mashqlar bajarildi.'), findsOneWidget);
    expect(find.text('Ertaga'), findsOneWidget);

    // Mavzu muddatidan oldin ham ochiladi.
    await tester.ensureVisible(find.text("Raqib matini ko'rmaslik"));
    await tester.tap(find.text("Raqib matini ko'rmaslik"));
    await tester.pumpAndSettle();
    expect(find.text("O'yinda siz: Piyoda g4 ga yurdi"), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Bugungi mashqlar bajarildi.'), findsOneWidget);
    expect(await storage.list('users/raqib0/training'), hasLength(1));
  });

  testWidgets('eski tahlillardan ham mashq yasaladi', (tester) async {
    final storage = MemoryStorage();
    await _openGames(
      tester,
      _FakeLichess(),
      engine: _FakeEngine(),
      username: 'Raqib0',
      storage: storage,
    );
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await storage.deleteFolder('users/raqib0/training');

    for (var opening = 0; opening < 2; opening++) {
      final lichess = _FakeLichess();
      await tester.pumpWidget(await _app(lichess, storage: storage));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text("Tester bilan o'yinda"), findsOneWidget);
      expect(lichess.exportedIds, opening == 0 ? ['game0000'] : isEmpty);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets("PGN qo'shiladi, tahlil qilinadi va o'chiriladi", (tester) async {
    final storage = MemoryStorage();
    await _openGames(
      tester,
      _FakeLichess(),
      engine: _FakeEngine(),
      storage: storage,
    );
    await openMenu(tester, "PGN o'yinlar");
    await tester.tap(find.text("PGN qo'shish"));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '''
[White "Aliyev, Ali"]
[Black "Mehmon"]
[Result "0-1"]
[Date "2025.03.02"]

1. f3 e5 2. g4 Qh4# 0-1

[White "Mehmon"]
[Black "Soliyev"]
[Result "*"]

1. e4 *
''');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("1 ta o'yin topildi."), findsOneWidget);
    expect(find.textContaining("1 ta o'yinning natijasi"), findsOneWidget);
    // Profil nomi uchramadi: tanlanmaguncha qo'shib bo'lmaydi.
    expect(find.text("O'yinchini tanlang"), findsOneWidget);
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.text('Aliyev, Ali · Oq'));
    await tap(find.text("1 ta o'yinni qo'shish"));
    expect(find.text("1 ta o'yin qo'shildi."), findsOneWidget);
    expect(find.text('Mart 2025'), findsOneWidget);
    // Soati yozilmagan.
    expect(find.text('2 yurish · 2-mart'), findsOneWidget);
    expect(find.text("Mag'lubiyat"), findsOneWidget);

    await tester.tap(find.text('Mehmon'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Tahlil qilinmagan'), findsNothing);
    expect(await storage.list('users/tester/training'), hasLength(1));

    // Mashqlari qayta yasalganda saytdan so'ralmaydi.
    await tester.pumpWidget(const SizedBox());
    await storage.deleteFolder('users/tester/training');
    final lichess = _FakeLichess();
    await tester.pumpWidget(await _app(lichess, storage: storage));
    await tester.pumpAndSettle();
    expect(find.byType(PageView), findsOneWidget);
    expect(lichess.exportedIds, isEmpty);

    await openMenu(tester, 'Profildan chiqish');
    expect(find.textContaining("PGN'dan qo'shgan 1 ta"), findsOneWidget);
    await tester.tap(find.text('Bekor qilish'));
    await tester.pumpAndSettle();

    await openMenu(tester, "PGN o'yinlar");
    await tester.tap(find.byTooltip("O'chirish"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mehmon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("O'chirish"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("O'chirish").last);
    await tester.pumpAndSettle();
    expect(find.text("Boshqa joydagi o'yiningiz bormi?"), findsOneWidget);
    for (final folder in ['analyses', 'summaries', 'training']) {
      expect(await storage.list('users/tester/$folder'), isEmpty);
    }
  });

  testWidgets('zaryad kam: chuqur tahlil ogohlantiradi', (tester) async {
    final engine = _FakeEngine();
    await _openGames(
      tester,
      _FakeLichess(),
      engine: engine,
      device: const DeviceStatus(battery: 12),
    );
    await tester.tap(find.text('Raqib0 (1500)'));
    await tester.pumpAndSettle();
    expect(engine.calls, 8);
    await tester.ensureVisible(find.textContaining('Chuqurroq tahlil'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Chuqurroq tahlil'));
    await tester.pumpAndSettle();
    expect(find.text('Zaryad kam: 12%'), findsOneWidget);
    expect(engine.calls, 8);
    await tester.ensureVisible(find.text('Baribir davom etish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baribir davom etish'));
    await tester.pumpAndSettle();
    expect(engine.calls, 10);

    // Tahlil tozalanadi va qaytadan boshlanadi.
    await tester.tap(find.byTooltip('Yana'));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Tahlilni o'chirish"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("O'chirish"));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Tahlilni boshlash'));
    await tester.pumpAndSettle();
    expect(engine.calls, 18);
  });

  testWidgets('joy kam: eskilari tozalanib, tahlil boshlanadi', (tester) async {
    final storage = MemoryStorage();
    for (var i = 0; i < 25; i++) {
      await storage.write('users/tester/analyses/eski$i', '{}');
    }
    final engine = _FakeEngine();
    await _openGames(
      tester,
      _FakeLichess(),
      engine: engine,
      storage: storage,
      device: const DeviceStatus(freeBytes: 50 * 1024 * 1024),
    );
    await tester.tap(find.text('Raqib0 (1500)'));
    await tester.pumpAndSettle();
    expect(find.text('Qurilmada joy kam: 50 MB qoldi'), findsOneWidget);
    expect(engine.calls, 0);
    final clean = find.text('Eskilarini tozalab, boshlash');
    await tester.ensureVisible(clean);
    await tester.pumpAndSettle();
    await tester.tap(clean);
    await tester.pumpAndSettle();
    expect(engine.calls, 8);
    expect(await storage.list('users/tester/analyses'), hasLength(21));
  });

  testWidgets("xatolar tushunarli ko'rsatiladi", (tester) async {
    final lichess = _FakeLichess()..gamesStatus = 429;
    await tester.pumpWidget(await _app(lichess));
    await tester.enterText(find.byType(TextField), 'yoq_odam');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(
      find.text("Lichess'da bunday foydalanuvchi topilmadi."),
      findsOneWidget,
    );

    await _openGames(tester, lichess);
    expect(find.text('Qayta urinish'), findsOneWidget);
    expect(lichess.gameRequests, hasLength(1));

    lichess.gamesStatus = 200;
    await tester.tap(find.text('Qayta urinish'));
    await tester.pumpAndSettle();
    expect(find.text('Raqib0 (1500)'), findsOneWidget);
  });

  testWidgets("dvijok bo'lmasa ham o'yin ko'riladi", (tester) async {
    await _openGames(tester, _FakeLichess());
    await tester.tap(find.text('Raqib0 (1500)'));
    await tester.pumpAndSettle();
    expect(find.text('Bu qurilmada Stockfish hali ulanmagan.'), findsOneWidget);
    expect(find.byType(StaticChessboard), findsWidgets);
  });

  testWidgets("tanlangan o'yinlar tahlili va statistika", (tester) async {
    final engine = _FakeEngine();
    await _openGames(
      tester,
      _FakeLichess(),
      engine: engine,
      username: 'Raqib0',
    );
    await _openTab(tester, 'Statistika');
    expect(find.text("Hali statistika yo'q"), findsOneWidget);
    await tester.tap(find.text("O'yinlarni tanlash"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("O'zim tanlayman"));
    await tester.pumpAndSettle();
    expect(find.text('0 / 10 tanlandi'), findsOneWidget);

    // Bosilgan o'yin ochilmaydi, belgilanadi.
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pump();
    expect(find.text('1 / 10 tanlandi'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsNothing);

    await tester.tap(find.text("10 ta o'yin tahlili"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("O'zim tanlayman"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tester (1510)').first);
    await tester.pump();
    await tester.tap(find.text('Tahlil qilish').last);
    await tester.pumpAndSettle();
    expect(engine.calls, 8);
    expect(find.text("1 ta o'yin tahlil qilindi"), findsOneWidget);
    await tester.tap(find.text("Statistikani ko'rish"));
    await tester.pumpAndSettle();
    expect(
      find.text("1 ta tahlil qilingan o'yin, 1 ta jiddiy xato"),
      findsOneWidget,
    );
    expect(find.textContaining("Hali o'yin kam"), findsOneWidget);
    expect(find.text("Raqib matini ko'rmaslik"), findsWidgets);
    await tester.tap(find.text('Mashq qilish (1)'));
    await tester.pumpAndSettle();
    expect(find.byType(Chessboard), findsOneWidget);
  });

  testWidgets("bo'limlar holatini saqlaydi, orqaga asosiysiga qaytaradi", (
    tester,
  ) async {
    await _openGames(tester, _FakeLichess());
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'raqib6');
    await tester.pumpAndSettle();
    await _openTab(tester, 'Mashq');
    expect(find.text("Hali mashq yo'q"), findsOneWidget);
    expect(find.byType(GamesScreen), findsNothing);
    await _openTab(tester, "O'ynash");
    expect(find.byType(PlayScreen), findsOneWidget);

    // Orqaga: avval asosiy bo'lim, qidiruv esa joyida qoladi.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(GamesScreen), findsOneWidget);
    expect(find.text('raqib6'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('raqib6'), findsNothing);

    // O'yin belgilanayotganda panel o'rnida o'sha ishning tugmalari turadi.
    await _openTab(tester, 'Mashq');
    await tester.tap(find.text("O'yinlarni tanlash"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("O'zim tanlayman"));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    await tester.tap(find.byTooltip('Bekor qilish'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);

    // Keng oynada panel yonda, holat saqlanadi.
    final state = tester.state(find.byType(GamesScreen));
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.state(find.byType(GamesScreen)), same(state));
    expect(find.byType(MainScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("xatolar slaydi o'zi almashadi, qo'l tegsa to'xtaydi", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 763);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    _useNarrowText(tester);
    final store = AppStore(MemoryStorage());
    await store.logIn(
      const ChessProfile(site: ChessSite.lichess, username: 'Men'),
    );
    Exercise mistake(int i, String fen) => Exercise(
      gameId: 'game$i',
      ply: 3,
      opponent: 'Raqib$i',
      playedAt: DateTime.utc(2026, 1, 10 - i),
      fen: fen,
      previousMove: null,
      playedMove: Move.parse('g2g4')!,
      before: const [
        EngineLine(score: Score.cp(0), depth: 20, pv: ['e2e4']),
      ],
      after: const [
        EngineLine(score: Score.mate(-1), depth: 20, pv: ['d8h4']),
      ],
      opponentGlyph: null,
    );
    const fens = [
      'rnbqkbnr/pppp1ppp/8/4p3/8/5P2/PPPPP1PP/RNBQKBNR w KQkq - 0 2',
      'rnbqkbnr/ppp2ppp/3p4/4p3/8/N4P2/PPPPP1PP/R1BQKBNR w KQkq - 0 3',
      'rnbqkbnr/1ppp1ppp/p7/4p3/8/P4P2/1PPPP1PP/RNBQKBNR w KQkq - 0 3',
    ];
    for (final i in [1, 2]) {
      await store.saveExercises('game$i', [mistake(i, fens[i])]);
    }
    final services = (await _app(_FakeLichess()) as Patzer2GmApp).services;
    await tester.pumpWidget(
      AppShell(
        settings: services.settings,
        home: Scaffold(
          body: Center(
            child: MistakeSlider(
              services: AppServices(
                clients: const [],
                engineFactory: ({netPath, gentle = false}) async => null,
                store: store,
                strongNet: services.strongNet,
                readDevice: services.readDevice,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> wait() async {
      await tester.pump(MistakeSlider.interval);
      await tester.pumpAndSettle();
    }

    expect(find.text('1 / 2'), findsOneWidget);
    await wait();
    expect(find.text('2 / 2'), findsOneWidget);

    // Yangi xato boshiga qo'shildi: ko'rilayotgani almashib qolmaydi.
    await store.saveExercises('game0', [mistake(0, fens[0])]);
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);

    // Oxiridan keyin boshiga qaytadi.
    await wait();
    expect(find.text('1 / 3'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-250, 0));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    await wait();
    expect(find.text('2 / 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Keyingi xato'));
    await tester.pumpAndSettle();
    expect(find.text('3 / 3'), findsOneWidget);

    // Ishlangani takrorlash kunigacha slayddan chiqadi.
    Future<void> solve() async {
      final now = DateTime.now();
      final e = store.exercises.lastWhere((e) => e.isDue(now));
      await store.saveExercise(e.solved(clean: true, now: now));
      await tester.pumpAndSettle();
    }

    await solve();
    expect(find.text('2 / 2'), findsOneWidget);
    await solve();
    await solve();
    expect(find.textContaining('hammasini ishladingiz'), findsOneWidget);
    expect(store.exercises, hasLength(3));

    // Yuzta xatoda ham faqat ko'rinib turgan slaydlar quriladi.
    for (var i = 0; i <= 100; i++) {
      // Bu pozitsiya yuqorida ishlab bo'lingan.
      if (i == 63) continue;
      // a, b va c piyodalar turli qatorda: hammasi boshqa pozitsiya.
      final rows = [
        for (final row in ['1111p111', '11111111', '11111P11', '111PP1PP'])
          row.split(''),
      ];
      for (final (column, row) in [i % 4, i ~/ 4 % 4, i ~/ 16 % 4].indexed) {
        rows[row][column] = 'P';
      }
      final black = i < 64 ? 'pppp1ppp/8' : '1ppp1ppp/p7';
      await store.saveExercises('many$i', [
        mistake(
          i,
          'rnbqkbnr/$black/${rows.map((r) => r.join()).join('/')}/RNBQKBNR w '
          'KQkq - 0 2',
        ),
      ]);
    }
    await tester.pumpAndSettle();
    expect(find.textContaining(' / 100'), findsOneWidget);
    expect(
      find.byType(StaticChessboard, skipOffstage: false).evaluate().length,
      lessThan(6),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets("debyut statistikasi va o'yinlari", (tester) async {
    await _openGames(tester, _FakeLichess());
    await _openTab(tester, 'Statistika');
    await tester.tap(find.text('Debyutlar'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Oxirgi 70 ta o'yin"), findsOneWidget);
    await tester.tap(find.text('Barnes Opening').first);
    await tester.pumpAndSettle();
    expect(find.text('Barnes Opening'), findsOneWidget);
    expect(find.byType(GameCard), findsWidgets);
  });

  testWidgets("oxirgi o'yinlar va mag'lubiyatlar", (tester) async {
    Future<void> choose(String username, String choice) async {
      await _openGames(
        tester,
        _FakeLichess(),
        engine: _FakeEngine(),
        username: username,
      );
      await tester.tap(find.text("10 ta o'yin tahlili"));
      await tester.pumpAndSettle();
      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
    }

    await choose('Tester', "Oxirgi 10 ta o'yin");
    expect(find.text("10 ta o'yin tahlil qilindi"), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    // Tester hamma o'yinda yutgan: qolgan sahifa ham ko'riladi.
    await choose('Tester', "Oxirgi 10 ta mag'lubiyat");
    expect(find.text("Tahlil qilinmagan mos o'yin topilmadi."), findsOneWidget);
  });

  testWidgets('tahlil paytida profil almashtirish va chiqish', (tester) async {
    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> menu(String item) async {
      await tester.tap(find.byTooltip('Profil menyusi'));
      await settle();
      await tester.tap(find.text(item).last);
      await settle();
    }

    final storage = MemoryStorage();
    final engine = _FakeEngine()..delay = const Duration(milliseconds: 200);
    await _openGames(tester, _FakeLichess(), engine: engine, storage: storage);
    await tester.tap(find.text("10 ta o'yin tahlili"));
    await settle();
    await tester.tap(find.text("Oxirgi 10 ta o'yin"));
    await settle();
    expect(find.text("Tahlil: 0 / 10 o'yin tayyor"), findsOneWidget);

    await menu('Profildan chiqish');
    expect(find.textContaining("ketayotgan tahlil to'xtaydi"), findsOneWidget);
    await tester.tap(find.text('Bekor qilish'));
    await settle();

    // Rad etilsa, tahlil davom etadi.
    await menu("Profil qo'shish");
    await tester.tap(find.text('Bekor qilish'));
    await settle();
    expect(find.text("To'xtatish"), findsOneWidget);

    await menu("Profil qo'shish");
    await tester.tap(find.text("To'xtatib, o'tish"));
    await settle();
    final calls = engine.calls;
    await tester.enterText(find.byType(TextField), 'Raqib0');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.textContaining("Tahlil to'xtagan"), findsNothing);
    expect(engine.calls, calls);

    await menu('Tester');
    await tester.pumpAndSettle();
    expect(find.textContaining("Tahlil to'xtagan"), findsOneWidget);
    await tester.tap(find.textContaining("o'yinni davom ettirish"));
    await settle();
    await menu('Profildan chiqish');
    await tester.tap(find.text('Chiqish va tozalash'));
    await tester.pumpAndSettle();
    expect(find.text('Raqib0'), findsOneWidget);
    expect(await storage.list('users/tester'), isEmpty);
    expect(await storage.list('users/tester/analyses'), isEmpty);
  });

  testWidgets("qidirish, filtr va tartib", (tester) async {
    final lichess = _FakeLichess();
    await _openGames(tester, lichess);
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    // Birinchi sahifada yo'q o'yin ham topiladi.
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'raqib6');
    await settle();
    expect(find.text('Raqib6 (1500)'), findsOneWidget);
    expect(find.text("70 ta o'yin ko'rildi, 11 tasi mos."), findsOneWidget);
    expect(find.text("10 ta o'yin tahlili"), findsNothing);
    expect(lichess.gameRequests, hasLength(2));

    // "Orqaga" avval qidiruvni tozalaydi.
    await tester.binding.handlePopRoute();
    await settle();
    expect(find.text("10 ta o'yin tahlili"), findsOneWidget);
    expect(find.text('raqib6'), findsNothing);

    // Tester hammasini yutgan.
    await tester.ensureVisible(find.byTooltip('Saralash va filtr'));
    await tester.tap(find.byTooltip('Saralash va filtr'));
    await settle();
    await tester.tap(find.widgetWithText(ChoiceChip, "Mag'lubiyat"));
    await tester.pump();
    await tester.tap(find.text("Ko'rsatish"));
    await settle();
    expect(find.text("Mos o'yin topilmadi."), findsOneWidget);
    await tester.tap(find.widgetWithText(InputChip, "Mag'lubiyat"));
    await settle();
    expect(find.text('Raqib0 (1500)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Sinovlar odatda Android sifatida ishlaydi: tegish barmoq bilan.
  testWidgets("maydon tashqarisiga tegilsa, klaviatura yopiladi", (
    tester,
  ) async {
    await _openGames(tester, _FakeLichess());
    // Fokus olgan maydon ko'rinadigan joyga surilib bo'lsin.
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.ensureVisible(find.byType(TextField));
    await tester.tap(find.byType(TextField));
    await settle();
    expect(tester.testTextInput.isVisible, isTrue);

    // Maydonning o'ziga qayta tegish yopmaydi.
    await tester.tap(find.byType(TextField));
    await settle();
    expect(tester.testTextInput.isVisible, isTrue);

    final field = tester.getRect(find.byType(TextField));
    await tester.tapAt(field.bottomLeft + const Offset(4, 12));
    await settle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets("pastga tortib yangi o'yinlar yuklanadi", (tester) async {
    final lichess = _FakeLichess(count: 1000);
    await _openGames(tester, lichess);
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> pull() async {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
      await settle();
    }

    await pull();
    expect(find.text("Yangi o'yin yo'q."), findsOneWidget);
    expect(lichess.gameRequests, hasLength(2));

    lichess.newer = 2;
    await pull();
    expect(find.text("2 ta yangi o'yin qo'shildi."), findsOneWidget);
    // Kartalar ikki ustunda: avval qator, keyin ustun.
    double place(String name) {
      final at = tester.getTopLeft(
        find.text('$name (1500)', skipOffstage: false),
      );
      return at.dy * 1000 + at.dx;
    }

    expect(place('Raqib-2'), lessThan(place('Raqib-1')));
    expect(place('Raqib-1'), lessThan(place('Raqib0')));

    // Xatoda eski ro'yxat joyida qoladi.
    lichess.gamesStatus = 500;
    await pull();
    expect(find.text('Lichess xatosi: 500.'), findsOneWidget);
    expect(find.text('Raqib-2 (1500)', skipOffstage: false), findsOneWidget);
    lichess.gamesStatus = 200;

    // Bir sahifadan ko'p yangi o'yin: orada bo'shliq qolmaydi. F5 ham ishlaydi.
    lichess.newer = 120;
    await tester.sendKeyEvent(LogicalKeyboardKey.f5);
    await settle();
    await tester.enterText(find.byType(TextField), 'raqib-60');
    await settle();
    expect(find.text('Raqib-60 (1500)', skipOffstage: false), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("oyna balandligi o'zgarsa, ortiqcha sahifa yuklanmaydi", (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 914);
    addTearDown(tester.view.reset);
    final lichess = _FakeLichess(count: 1000);
    await _openGames(tester, lichess);
    // Klaviatura chiqqandagidek, har bir pikselda.
    for (var inset = 0.0; inset < 200; inset++) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump();
    }
    expect(lichess.gameRequests, hasLength(1));
  });

  testWidgets("mos o'yin bo'lmasa, qidiruv cheksiz yuklamaydi", (tester) async {
    final lichess = _FakeLichess(count: 1000);
    await _openGames(tester, lichess);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), "yo'q odam");
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(lichess.gameRequests, hasLength(6));
    expect(find.text("Hozircha mos o'yin topilmadi."), findsOneWidget);
    await tester.tap(find.text("Eskiroqlarini ham ko'rish"));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(lichess.gameRequests, hasLength(11));
  });

  testWidgets('Chess.com profili', (tester) async {
    final storage = MemoryStorage();
    final engine = _FakeEngine();
    await _openGames(tester, _FakeLichess(), engine: engine, storage: storage);
    await openMenu(tester, "Profil qo'shish");
    await tester.tap(find.text('Chess.com'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'yoq_odam');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(
      find.text("Chess.com'da bunday foydalanuvchi topilmadi."),
      findsOneWidget,
    );

    // Lichess tanlangan bo'lsa ham, havola qaysi saytligini bildiradi.
    await tester.tap(find.text('Lichess'));
    await tester.enterText(
      find.byType(TextField),
      'https://www.chess.com/member/Tester',
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.text('Chess.com'), findsOneWidget);
    expect(find.text('Boshqa (950)'), findsOneWidget);
    expect(find.text("Mag'lubiyat"), findsOneWidget);
    await tester.tap(find.text('Boshqa (950)'));
    await tester.pumpAndSettle();
    expect(engine.calls, 8);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text("Boshqa bilan o'yinda"), findsOneWidget);

    // Username bir xil, lekin ma'lumotlari alohida.
    expect(await storage.list('users/chess.com@tester/analyses'), hasLength(1));
    expect(await storage.list('users/tester/analyses'), isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      await _app(_FakeLichess(), engine: engine, storage: storage),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Boshqa (950)'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Boshqa (950)'), findsOneWidget);
    await openMenu(tester, 'Lichess');
    expect(find.text("Lichess · 70 ta o'yin"), findsOneWidget);
    expect(find.text('Raqib0 (1500)'), findsOneWidget);
  });
}
