import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/remote/remote_config.dart';
import 'package:patzer2gm/remote/server_api.dart';
import 'package:patzer2gm/screens/play_screen.dart';
import 'package:patzer2gm/strong_net.dart';
import 'package:patzer2gm/widgets/app_shell.dart';
import 'package:patzer2gm/widgets/update_notice.dart';

Map<String, Object?> _rule({
  bool enabled = true,
  int minBuild = 0,
  int percent = 100,
}) => {'enabled': enabled, 'min_build': minBuild, 'percent': percent};

Map<String, Object?> _config({
  Map<String, Object?> features = const {},
  int latest = 0,
  int minimum = 0,
}) => {
  'features': features,
  'release': {
    'latest': latest,
    'minimum': minimum,
    'url': 'https://dokon',
    'message': {'uz': 'Yangi darslar'},
  },
};

/// Javobi testda almashtiriladigan server. `null`: internet yo'q.
class _Server {
  String? body;
  final requests = <Uri>[];
  late final api = ServerApi(
    server: 'https://server',
    client: MockClient((request) async {
      requests.add(request.url);
      final body = this.body;
      if (body == null) throw http.ClientException("internet yo'q");
      return http.Response.bytes(utf8.encode(body), 200);
    }),
  );

  void answer(Object? json) => body = jsonEncode(json);
}

void main() {
  late _Server server;
  late MemoryStorage storage;

  setUp(() {
    server = _Server();
    storage = MemoryStorage();
  });

  RemoteConfig open({int build = 10}) =>
      RemoteConfig(storage, server.api, platform: 'android', build: build);

  test("server manzili berilmasa, hech narsa so'ralmaydi", () async {
    final config = RemoteConfig(
      storage,
      ServerApi(client: MockClient((_) => throw StateError("so'rov ketdi"))),
    );
    await config.load();
    await config.start();
    expect(Feature.values.every(config.isOn), isTrue);
    expect(config.update, isNull);
  });

  test("o'z platformasini so'raydi va aytilganini o'chiradi", () async {
    server.answer(
      _config(
        features: {'video': _rule(enabled: false), 'kelajakdagi': _rule()},
      ),
    );
    final config = open();
    await config.refresh();
    expect('${server.requests.single}', endsWith('/config?platform=android'));
    expect(config.isOn(Feature.video), isFalse);
    // Server bu haqda hech narsa demagan.
    expect(config.isOn(Feature.coach), isTrue);
  });

  test("eski yig'ishda o'chiq, tuzatilganidan boshlab yoqiq", () async {
    server.answer(_config(features: {'video': _rule(minBuild: 12)}));
    for (final (build, isOn) in [(11, false), (12, true), (0, true)]) {
      final config = open(build: build);
      await config.refresh();
      expect(config.isOn(Feature.video), isOn, reason: '$build');
    }
  });

  test('foiz: taxminan shuncha odamda va har safar bir xil', () async {
    server.answer(_config(features: {'video': _rule(percent: 30)}));
    var on = 0;
    for (var i = 0; i < 1000; i++) {
      storage = MemoryStorage();
      final config = open();
      await config.refresh();
      final isOn = config.isOn(Feature.video);
      if (isOn) on++;
      if (i < 50) {
        final again = open();
        await again.load();
        expect(again.isOn(Feature.video), isOn);
      }
    }
    expect(on, inInclusiveRange(230, 370));
  });

  test("internet yo'q yoki javob buzuq bo'lsa, oxirgisi qoladi", () async {
    server.answer(_config(features: {'video': _rule(enabled: false)}));
    await open().refresh();

    for (final broken in [
      null,
      'html xato sahifasi',
      '[]',
      '{"features": {"video": {"enabled": "ha"}}, "release": null}',
      '{"features": {}, "release": {"latest": "yangi"}}',
    ]) {
      server.body = broken;
      final config = open();
      await config.load();
      await config.refresh();
      expect(config.isOn(Feature.video), isFalse, reason: '$broken');
    }
  });

  test('buzilgan saqlangan nusxa ishga tushishga xalaqit bermaydi', () async {
    for (final text in ['{', '[]', '{"seed": "a"}', '{"seed": 1}']) {
      await storage.write('remote_config', text);
      final config = open();
      await config.load();
      expect(config.isOn(Feature.video), isTrue, reason: text);
    }
  });

  test("yangilash: taklif, majburiy va kerak emas", () async {
    server.answer(_config(latest: 12, minimum: 9));
    for (final (build, isRequired) in [
      (8, true),
      (9, false),
      (12, null),
      (0, null),
    ]) {
      final config = open(build: build);
      await config.refresh();
      expect(config.update?.isRequired, isRequired, reason: '$build');
    }
  });

  test(
    "Microsoft Store'dagi ilova saytdagi o'rnatuvchini taklif qilmaydi",
    () async {
      server.answer(
        _config(
          latest: 12,
          minimum: 9,
          features: {'video': _rule(enabled: false)},
        ),
      );
      final config = RemoteConfig(
        storage,
        server.api,
        platform: 'windows',
        build: 8,
        fromStore: true,
      );
      await config.refresh();
      expect(config.update, isNull);
      expect(config.isOn(Feature.video), isFalse);
    },
  );

  group('ekranda', () {
    late AppSettings settings;

    AppServices services(RemoteConfig config) => AppServices(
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
      settings: settings = AppSettings(MemoryStorage()),
      config: config,
    );

    testWidgets("o'yin bo'limi: ikkalasi ham o'chsa, sababi yoziladi", (
      tester,
    ) async {
      final config = open();
      final all = services(config);
      await tester.pumpWidget(
        AppShell(
          settings: settings,
          home: PlayScreen(services: all, recentGames: () => const []),
        ),
      );
      expect(find.text('Ustoz bilan o\'ynash'), findsWidgets);
      server.answer(_config(features: {'coach': _rule(enabled: false)}));
      await config.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Ustoz bilan o\'ynash'), findsNothing);
      expect(find.text("Do'st tanlash"), findsOneWidget);

      server.answer(
        _config(
          features: {
            'coach': _rule(enabled: false),
            'friends': _rule(enabled: false),
          },
        ),
      );
      await config.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Vaqtincha ishlamayapti'), findsOneWidget);
    });

    for (final size in const [
      Size(360, 640),
      Size(390, 844),
      Size(1280, 720),
    ]) {
      for (final theme in const [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('yangilash tasmasi va majburiy sahifa ($size, $theme)', (
          tester,
        ) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final opened = <Object?>[];
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/url_launcher'),
            (call) async {
              if (call.method == 'launch') {
                opened.add((call.arguments as Map<Object?, Object?>)['url']);
              }
              return true;
            },
          );
          final config = open();
          final all = services(config);
          settings.themeMode = theme;
          final field = TextEditingController();
          await tester.pumpWidget(
            AppShell(
              settings: settings,
              builder: (child) => UpdateGate(services: all, child: child),
              home: Scaffold(
                body: Column(
                  children: [
                    TextField(controller: field),
                    const Spacer(),
                    UpdateBanner(services: all),
                  ],
                ),
              ),
            ),
          );
          await tester.enterText(find.byType(TextField), 'ochiq ish');
          expect(find.text('Yangi versiya bor'), findsNothing);

          server.answer(_config(latest: 12));
          await config.refresh();
          await tester.pumpAndSettle();
          expect(find.text('Yangi darslar'), findsOneWidget);
          await tester.tap(find.text('Yangilash'));
          expect(opened, ['https://dokon']);
          await tester.tap(find.byIcon(Icons.close));
          await tester.pumpAndSettle();
          expect(find.text('Yangi versiya bor'), findsNothing);

          server.answer(_config(latest: 12, minimum: 11));
          await config.refresh();
          await tester.pumpAndSettle();
          expect(find.text('Yangilash kerak'), findsOneWidget);
          expect(find.byType(TextField), findsNothing);
          await tester.tap(find.text('Yangilash'));
          await tester.pumpAndSettle();
          expect(opened, hasLength(2));

          // Talab olib tashlansa, qolgan joyidan davom etadi.
          server.answer(_config());
          await config.refresh();
          await tester.pumpAndSettle();
          expect(find.text('ochiq ish'), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
