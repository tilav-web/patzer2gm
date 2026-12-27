import 'dart:async';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/batch_analysis.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/strong_net.dart';

ChessGame _game(int i, {String status = 'mate'}) => ChessGame(
  id: 'g$i',
  variant: 'standard',
  speed: 'blitz',
  rated: true,
  status: status,
  createdAt: DateTime.utc(2026, 1, 1 + i),
  white: const ChessPlayer(name: 'Men'),
  black: const ChessPlayer(name: 'Raqib'),
  moves: const ['f3', 'e5', 'g4', 'Qh4#'],
  winner: 'black',
);

class _Engine implements ChessEngine {
  _Engine(this.log);

  final _Log log;

  @override
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  }) async {
    log.calls++;
    await log.onCall?.call(log.calls);
    await Future<void>.delayed(Duration.zero);
    return [
      moves.length < 3
          ? EngineLine(
              score: const Score.cp(0),
              depth: 10,
              pv: [
                ['e2e4', 'e7e5', 'e2e4'][moves.length],
              ],
            )
          : const EngineLine(score: Score.mate(-1), depth: 10, pv: ['d8h4']),
    ];
  }

  @override
  void stop() {}

  @override
  Future<void> dispose() async => log.open--;
}

class _Log {
  int calls = 0;
  int open = 0;
  int maxOpen = 0;
  Future<void> Function(int call)? onCall;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const user = ChessProfile(username: 'Men', gameCount: 5);

  Future<(BatchAnalysis, _Log)> create({
    DeviceStatus Function()? device,
    bool hasEngine = true,
  }) async {
    final log = _Log();
    final store = AppStore(MemoryStorage());
    await store.loadProfiles();
    await store.logIn(user);
    final batch = BatchAnalysis(
      user: user,
      services: AppServices(
        clients: [
          LichessClient(
            httpClient: MockClient((_) async => http.Response('', 404)),
          ),
        ],
        engineFactory: ({netPath, gentle = false}) async {
          if (!hasEngine) return null;
          log.open++;
          if (log.open > log.maxOpen) log.maxOpen = log.open;
          return _Engine(log);
        },
        store: store,
        strongNet: StrongNet(
          directory: null,
          sources: const [],
          size: 1,
          sha256Hex: '',
        ),
        readDevice: () async => device?.call() ?? const DeviceStatus(),
      ),
    );
    return (batch, log);
  }

  test("o'yinlar tahlil qilinadi, mashq va statistika saqlanadi", () async {
    final (batch, log) = await create();
    final store = batch.services.store;
    await batch.start([
      _game(1),
      _game(2),
      _game(3, status: 'aborted'),
      _game(4, status: 'started'),
    ]);
    expect(batch.state, BatchState.finished);
    expect((batch.done, batch.total), (2, 2));
    expect(batch.progress, 1);
    expect(log.calls, 16);
    expect(log.open, 0);
    expect(store.summary('g1'), isNotNull);
    expect(store.stats.games.map((g) => g.id), ['g1', 'g2']);
    expect(store.stats.losses, 2);
    expect(store.stats.mainWeakness, ReasonKind.mateAllowed);
    expect(store.exercisesOfKind(ReasonKind.mateAllowed), hasLength(1));

    // Qayta hisoblanmaydi, qayta ochilganda statistika joyida.
    await batch.start([_game(1)]);
    expect(log.calls, 16);
    batch.close();
    expect(batch.state, BatchState.idle);
  });

  test("bildirishnomadan to'xtatilsa, qolgani saqlanadi", () async {
    const channel = MethodChannel('patzer2gm/background');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'load' ? true : null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final (batch, log) = await create();
    await batch.services.background.load();
    log.onCall = (call) async {
      if (call != 3) return;
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(const MethodCall('stop')),
        (_) {},
      );
    };
    await batch.start([_game(1), _game(2)]);
    expect(batch.state, BatchState.paused);
    expect(calls.last.method, 'end');
    expect((calls.last.arguments as Map)['title'], isNull);

    log.onCall = null;
    await batch.resume();
    expect(batch.state, BatchState.finished);
    expect(calls.last.method, 'end');
    expect((calls.last.arguments as Map)['done'], isTrue);
  });

  test('ekran dvijok ochsa, bo\'shatadi va keyin davom etadi', () async {
    final (batch, log) = await create();
    final engines = batch.services.engines;
    Future<ChessEngine?>? screen;
    log.onCall = (call) async {
      if (call == 3) screen = engines.open();
    };
    final run = batch.start([_game(1), _game(2)]);
    while (screen == null) {
      await Future<void>.delayed(Duration.zero);
    }
    final engine = await screen!;
    await Future<void>.delayed(Duration.zero);
    expect(batch.isWaiting, isTrue);
    expect(log.calls, 3);
    // Qisman hisoblangani saqlangan.
    expect(await batch.services.store.analysis('g1'), isNotNull);
    await engine!.dispose();
    await run;
    expect(batch.state, BatchState.finished);
    expect(log.calls, 16);
    expect(log.maxOpen, 1);
    expect(log.open, 0);
  });

  test("to'xtatiladi", () async {
    final (batch, log) = await create();
    log.onCall = (call) async {
      if (call == 10) unawaited(batch.stop());
    };
    await batch.start([_game(1), _game(2)]);
    expect(batch.state, BatchState.paused);
    expect(log.calls, 10);
    expect(log.open, 0);
    expect(batch.services.store.summary('g1'), isNotNull);
    expect(await batch.services.store.analysis('g2'), isNotNull);

    // Qaytib kelinganda qolgani davom etadi.
    final reopened = BatchAnalysis(services: batch.services, user: user);
    await reopened.restore();
    expect(reopened.state, BatchState.paused);
    expect((reopened.done, reopened.total), (1, 2));
    await reopened.resume();
    expect(reopened.state, BatchState.finished);
    expect(log.calls, 16);
    final next = BatchAnalysis(services: batch.services, user: user);
    await next.restore();
    expect(next.state, BatchState.idle);
  });

  test('dvijok uzilsa, qolgani davom ettiriladi', () async {
    final (batch, log) = await create();
    log.onCall = (call) async {
      if (call == 10) throw const EngineException('uzildi');
    };
    await batch.start([_game(1), _game(2)]);
    expect(batch.state, BatchState.engineFailed);
    expect((batch.done, batch.total), (1, 2));
    expect(log.open, 0);
    await batch.resume();
    expect(batch.state, BatchState.finished);
    expect(log.calls, 17);

    final (missing, _) = await create(hasEngine: false);
    await missing.start([_game(1)]);
    expect(missing.state, BatchState.engineMissing);
  });

  test("zaryad kam bo'lsa so'raydi", () async {
    final (batch, log) = await create(
      device: () => const DeviceStatus(battery: 12),
    );
    await batch.start([_game(1)]);
    expect(batch.state, BatchState.lowBattery);
    expect(log.calls, 0);
    await batch.resume();
    expect(batch.state, BatchState.finished);
  });

  test("profil o'zgarsa, boshqasiga yozilmaydi", () async {
    final (batch, log) = await create();
    final store = batch.services.store;
    log.onCall = (call) async {
      if (call == 6) {
        await store.logIn(const ChessProfile(username: 'Boshqa', gameCount: 1));
      }
    };
    await batch.start([_game(1)]);
    expect(log.open, 0);
    expect(await store.analyses(), isEmpty);
    expect(store.stats.games, isEmpty);
  });
}
