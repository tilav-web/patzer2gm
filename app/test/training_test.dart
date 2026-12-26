import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/screens/training_screen.dart';
import 'package:patzer2gm/strong_net.dart';

Exercise _exercise(
  String fen,
  String played,
  String best, {
  String gameId = 'fork',
}) => Exercise(
  gameId: gameId,
  ply: 1,
  opponent: 'Raqib',
  playedAt: DateTime(2026, 12, 1),
  fen: fen,
  previousMove: null,
  playedMove: Move.parse(played)!,
  before: [
    EngineLine(score: const Score.cp(500), depth: 20, pv: best.split(' ')),
  ],
  after: const [EngineLine(score: Score.cp(0), depth: 20, pv: [])],
  opponentGlyph: null,
);

/// Vilka, keyin rux olinadi.
Exercise _fork({String gameId = 'fork'}) => _exercise(
  'r3k3/8/8/3N4/8/8/8/4K3 w - - 0 20',
  'd5f4',
  'd5c7 e8d7 c7a8',
  gameId: gameId,
);

class _Engine implements ChessEngine {
  _Engine(this.score);

  final Score? score;
  bool disposed = false;

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async => score == null
      ? throw const EngineException('uzildi')
      : [EngineLine(score: score!, depth: 10, pv: const [])];

  @override
  void stop() {}

  @override
  Future<void> dispose() async => disposed = true;
}

void main() {
  late AppStore store;

  Future<void> open(
    WidgetTester tester,
    List<Exercise> exercises, {
    List<ChessEngine?> engines = const [null],
  }) async {
    store = AppStore(MemoryStorage());
    await store.loadProfiles();
    await store.logIn(const ChessProfile(username: 'Men', gameCount: 1));
    for (final e in exercises) {
      await store.saveExercises(e.gameId, [e]);
    }
    var opened = 0;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: TrainingScreen(
          services: AppServices(
            clients: [
              LichessClient(
                httpClient: MockClient((_) async => http.Response('', 404)),
              ),
            ],
            engineFactory: ({netPath, gentle = false}) async =>
                engines[opened++ % engines.length],
            store: store,
            strongNet: StrongNet(
              directory: null,
              sources: const [],
              size: 1,
              sha256Hex: '',
            ),
            readDevice: () async => const DeviceStatus(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapSquare(WidgetTester tester, String name) async {
    final board = tester.getRect(find.byType(Chessboard));
    final square = Square.fromName(name);
    final cell = board.width / 8;
    await tester.tapAt(
      board.bottomLeft +
          Offset((square.file + 0.5) * cell, -(square.rank + 0.5) * cell),
    );
    await tester.pump();
  }

  Future<void> move(WidgetTester tester, String from, String to) async {
    await tapSquare(tester, from);
    await tapSquare(tester, to);
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Exercise saved() => store.exercisesOf('fork').single;

  testWidgets('yechim ikki yurishli: raqib javob beradi', (tester) async {
    await open(tester, [_fork()]);
    await move(tester, 'd5', 'c7');
    expect(find.text("To'g'ri!"), findsOneWidget);
    expect(saved().box, 0);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text("To'g'ri! Endi davomini toping"), findsOneWidget);
    expect(find.textContaining('Raqib javobi: Shoh d7'), findsOneWidget);
    await move(tester, 'c7', 'a8');
    expect(find.text('Barakalla, topdingiz!'), findsOneWidget);
    expect(find.textContaining('1. Ot c7'), findsOneWidget);
    expect(find.textContaining('2. Ot a8'), findsOneWidget);
    expect(saved().box, 1);
    // Yangi mashq boshidan boshlanadi.
    await tapText(tester, 'Yakunlash');
    expect(find.textContaining('1 ta mashqdan 1 tasini'), findsOneWidget);
  });

  testWidgets("o'ng tugma chizadi, yurish qilmaydi", (tester) async {
    await open(tester, [_fork()]);
    Set<String> arrows() => {
      for (final a
          in tester
              .widget<Chessboard>(find.byType(Chessboard))
              .shapes
              .whereType<Arrow>())
        '${a.orig.name}${a.dest.name}',
    };
    final before = arrows();
    final board = tester.getRect(find.byType(Chessboard));
    final cell = board.width / 8;
    // d5 dan c7 ga: to'g'ri javob, lekin o'ng tugma bilan.
    final gesture = await tester.startGesture(
      board.topLeft + Offset(3.5 * cell, 3.5 * cell),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await gesture.moveTo(board.topLeft + Offset(2.5 * cell, 1.5 * cell));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(arrows(), {...before, 'd5c7'});
    expect(find.text("To'g'ri!"), findsNothing);
    // Keyin odatdagidek yuriladi va chiziq o'chadi.
    await move(tester, 'd5', 'c7');
    expect(find.text("To'g'ri!"), findsOneWidget);
    expect(arrows(), isNot(contains('d5c7')));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
  });

  testWidgets("raqib javobini kutayotganda chiqib ketish", (tester) async {
    await open(tester, [_fork()]);
    await move(tester, 'd5', 'c7');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dvijok ishlamasa, yurish xato hisoblanmaydi', (tester) async {
    final broken = _Engine(null);
    await open(
      tester,
      [_fork()],
      engines: [broken, _Engine(const Score.cp(-300))],
    );
    await move(tester, 'd5', 'b6');
    expect(find.text("Yurishni tekshirib bo'lmadi"), findsOneWidget);
    expect(broken.disposed, isTrue);
    // Ikkinchi urinishda dvijok qayta ochiladi.
    await tapText(tester, 'Qayta urinish');
    await move(tester, 'd5', 'b6');
    expect(find.text('Bu yurish yaxshi emas'), findsOneWidget);
  });

  testWidgets("tekshirilmay ochilgan javob natijani o'zgartirmaydi", (
    tester,
  ) async {
    await open(tester, [_fork()]);
    await move(tester, 'd5', 'b6');
    await tapText(tester, "Javobni ko'rsat");
    expect(find.text("To'g'ri javob"), findsOneWidget);
    expect((saved().box, saved().due), (0, null));
    expect(find.text('Yakunlash'), findsOneWidget);
  });

  testWidgets('keraksiz mashq olib tashlanadi va qaytariladi', (tester) async {
    // Bir xil xato ikki o'yinda: bitta mashq, ikkalasi birga ketadi.
    await open(tester, [_fork(), _fork(gameId: 'boshqa')]);
    expect(find.text('1/1'), findsOneWidget);
    expect(find.textContaining("2 ta o'yinda adashgansiz"), findsOneWidget);
    await tapText(tester, 'Bu mashq kerak emas');
    await tapText(tester, 'Olib tashlash');
    expect(find.text("Mashg'ulot tugadi"), findsOneWidget);
    expect(store.exercises, isEmpty);
    expect(store.exercisesOf('fork'), isEmpty);
    expect(store.exercisesOf('boshqa'), isEmpty);
    await store.restoreExercises();
    expect(store.exercises, hasLength(1));
  });

  testWidgets('piyoda farzinga aylanadi', (tester) async {
    await open(tester, [
      _exercise('7k/P7/8/8/8/8/8/4K3 w - - 0 40', 'e1e2', 'a7a8q h8h7'),
    ]);
    await move(tester, 'a7', 'a8');
    // Tanlash oynasida farzin birinchi, shu katakda turadi.
    await tapSquare(tester, 'a8');
    await tester.pumpAndSettle();
    expect(find.text('Barakalla, topdingiz!'), findsOneWidget);
  });
}
