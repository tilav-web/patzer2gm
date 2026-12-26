import 'dart:io';
import 'dart:typed_data';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/game_controller.dart';
import 'package:patzer2gm/screens/video_screen.dart';
import 'package:patzer2gm/strong_net.dart';
import 'package:patzer2gm/video/video_encoder.dart';

class _FakeEncoder implements VideoEncoder {
  final paths = <String>[];
  int frames = 0;
  int finishes = 0;
  int cancels = 0;
  bool broken = false;

  @override
  Future<void> start(
    String path, {
    required int width,
    required int height,
    required int fps,
    Uint8List? sound,
  }) async {
    paths.add(path);
    if (broken) throw Exception('buzuq');
  }

  @override
  Future<void> addFrame(Uint8List rgba, {int repeat = 1}) async => frames++;

  @override
  Future<void> finish() async => finishes++;

  @override
  Future<void> cancel() async => cancels++;
}

/// `f3 e5 g4 Qh4#`: 2-oq yurish qo'pol xato.
class _FakeEngine implements ChessEngine {
  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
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
  Future<void> dispose() async {}
}

final _game = ChessGame.fromJson(const {
  'id': 'game0001',
  'rated': true,
  'variant': 'standard',
  'speed': 'blitz',
  'status': 'mate',
  'createdAt': 1700000000000,
  'winner': 'black',
  'players': {
    'white': {
      'user': {'name': 'Raqib', 'id': 'raqib'},
      'rating': 1500,
    },
    'black': {
      'user': {'name': 'Tester', 'id': 'tester'},
      'rating': 1510,
    },
  },
  'moves': 'f3 e5 g4 Qh4#',
});

void main() {
  late _FakeEncoder encoder;

  Future<void> open(
    WidgetTester tester, {
    ChessEngine? engine,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    encoder = _FakeEncoder();
    final store = AppStore(MemoryStorage());
    await store.loadProfiles();
    await store.logIn(const ChessProfile(username: 'Tester'));
    final controller = GameController(
      game: _game,
      userSide: Side.black,
      services: AppServices(
        clients: const [],
        engineFactory: ({netPath}) async => engine,
        store: store,
        strongNet: StrongNet(
          directory: null,
          sources: const [],
          size: 1,
          sha256Hex: '',
        ),
        readDevice: () async => const DeviceStatus(),
      ),
    );
    addTearDown(controller.dispose);
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      MaterialApp(
        home: VideoScreen(
          controller: controller,
          orientation: Side.black,
          encoder: encoder,
          folder: () async => Directory('papka'),
        ),
      ),
    );
    // Logotip rasmi haqiqiy vaqtda o'qiladi.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Kadrlar haqiqiy vaqtda chiziladi, ekran esa soxta vaqtda.
  Future<void> work(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 1500 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 5));
    }
    expect(done(), isTrue);
    await tester.pump(const Duration(milliseconds: 100));
  }

  bool shows(String text) => find.textContaining(text).evaluate().isNotEmpty;

  testWidgets("video yaratiladi va sozlama o'zgarsa, qaytadan so'raladi", (
    tester,
  ) async {
    await open(tester);
    // Tahlilsiz o'yinda ajratib ko'rsatadigan yurish yo'q.
    expect(find.text('Bitta yurish'), findsNothing);
    await tester.tap(find.text('Kvadrat'));
    await tester.pump();
    await tester.tap(find.text('Videoni yaratish'));
    await tester.pump();
    expect(find.textContaining('Video tayyorlanmoqda'), findsOneWidget);
    await work(tester, () => !shows('Video tayyorlanmoqda'));
    expect(encoder.finishes, 1);
    expect(
      encoder.paths.single.replaceAll(r'\', '/'),
      'papka/Patzer2GM-game0001-1-4-square.mp4',
    );
    expect(find.text('Videoni yaratish'), findsNothing);

    await tester.tap(find.text('Tik'));
    await tester.pump();
    expect(find.text('Videoni yaratish'), findsOneWidget);
  });

  testWidgets("xatolik va bekor qilish", (tester) async {
    await open(tester);
    encoder.broken = true;
    await tester.tap(find.text('Videoni yaratish'));
    await work(tester, () => shows("Videoni yaratib bo'lmadi"));
    expect(encoder.finishes, 0);

    encoder.broken = false;
    await tester.tap(find.text('Videoni yaratish'));
    await work(tester, () => encoder.frames > 2);
    await tester.tap(find.text('Bekor qilish'));
    await work(tester, () => shows('Videoni yaratish'));
    expect(encoder.finishes, 0);
    expect(find.textContaining("Videoni yaratib bo'lmadi"), findsNothing);
  });

  testWidgets("yozilayotganda ekran yopilsa, to'xtaydi", (tester) async {
    await open(tester);
    await tester.tap(find.text('Videoni yaratish'));
    await work(tester, () => encoder.frames > 2);
    await tester.pumpWidget(const SizedBox());
    await work(tester, () => encoder.cancels > 0);
    expect(encoder.finishes, 0);
  });

  for (final size in const [Size(320, 568), Size(844, 390), Size(1280, 800)]) {
    testWidgets("tahlil qilingan o'yin ($size)", (tester) async {
      await open(tester, engine: _FakeEngine(), size: size);
      expect(find.text('Bitta yurish'), findsOneWidget);
      expect(find.textContaining('??'), findsOneWidget);
      await tester.ensureVisible(find.text('Bir qismi'));
      await tester.tap(find.text('Bir qismi'));
      await tester.pump();
      expect(find.byType(RangeSlider), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
