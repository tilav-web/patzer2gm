import 'dart:convert';
import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/l10n/language.dart';
import 'package:patzer2gm/news.dart';
import 'package:patzer2gm/remote/server_api.dart';
import 'package:patzer2gm/remote/telemetry.dart';
import 'package:patzer2gm/screens/main_screen.dart';
import 'package:patzer2gm/screens/news_screen.dart';
import 'package:patzer2gm/strong_net.dart';
import 'package:patzer2gm/widgets/app_shell.dart';

const _channel = MethodChannel('patzer2gm/news');

/// Serverdagi postlar va kelgan so'rovlar.
class _Server {
  final posts = <Map<String, Object?>>[];
  final devices = <Map<String, dynamic>>[];
  final languages = <String?>[];

  /// Statistika: voqea nomi va post raqami.
  final events = <String>[];
  bool isDown = false;

  late final client = MockClient((request) async {
    if (isDown) throw http.ClientException('internet yo\'q');
    if (request.url.path == '/api/devices') {
      devices.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response('', 204);
    }
    if (request.url.path == '/api/events') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      for (final event in body['events'] as List) {
        event as Map<String, dynamic>;
        events.add('${event['name']} ${event['detail']}');
      }
      return http.Response('', 204);
    }
    final query = request.url.queryParameters;
    languages.add(query['language']);
    final after = int.parse(query['after']!);
    return http.Response.bytes(
      utf8.encode(
        jsonEncode([
          for (final post in posts.reversed)
            if (post['id']! as int > after) post,
        ]),
      ),
      200,
    );
  });

  void add(String title) => posts.add({
    'id': posts.length + 1,
    'created_at': 1798000000,
    'title': title,
    'text': "$title haqida ko'proq",
    'image': null,
  });
}

void main() {
  late _Server server;
  late AppSettings settings;
  late Telemetry telemetry;
  late News news;
  final shown = <Object?>[];

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    server = _Server();
    settings = AppSettings(MemoryStorage());
    final api = ServerApi(server: 'https://server', client: server.client);
    telemetry = Telemetry(MemoryStorage(), api, settings);
    news = News(settings, api, telemetry);
    shown.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) async {
          if (call.method == 'show') {
            shown.add((call.arguments as Map<Object?, Object?>)['title']);
          }
          return null;
        });
  });

  test("server manzili berilmasa, hech narsa so'ralmaydi", () async {
    final off = News(settings, ServerApi(client: server.client), telemetry);
    await off.start(onOpen: () {});
    expect(off.isEnabled, isFalse);
    expect(server.devices, isEmpty);
    expect(server.languages, isEmpty);
  });

  test(
    "Windows: qurilma bir marta belgilanadi, til almashsa yangilanadi",
    () async {
      await news.start(onOpen: () {});
      addTearDown(news.dispose);
      settings.language = AppLanguage.ru;
      settings.themeMode = ThemeMode.dark;
      await pumpEventQueue();
      expect(server.devices.map((d) => d['language']), ['uz', 'ru']);
      expect(server.devices.map((d) => d['token']).toSet(), hasLength(1));
      expect(server.devices.first['platform'], 'windows');
    },
    skip: !Platform.isWindows,
  );

  test('faqat yangi post haqida va bir marta xabar beriladi', () async {
    server.add('Eski');
    await news.checkNew();
    expect(shown, isEmpty);
    server.add('Birinchi');
    server.add('Ikkinchi');
    await news.checkNew();
    await news.checkNew();
    expect(shown, ['Ikkinchi']);
  });

  test("o'rnatilganda post bo'lmasa, birinchisi ham xabar qilinadi", () async {
    await news.checkNew();
    server.add('Birinchi');
    await news.checkNew();
    expect(shown, ['Birinchi']);
  });

  test("internet bo'lmasa, keyin xabar beriladi", () async {
    await news.checkNew();
    server
      ..add('Birinchi')
      ..isDown = true;
    await news.checkNew();
    expect(shown, isEmpty);
    server.isDown = false;
    await news.checkNew();
    expect(shown, ['Birinchi']);
  });

  test("o'qilmaganlar sanaladi, sahifa ochilsa nolga tushadi", () async {
    server.add('Eski');
    await news.refreshUnread();
    expect(news.unread, 0);
    server
      ..add('Birinchi')
      ..add('Ikkinchi');
    await news.refreshUnread();
    expect(news.unread, 2);

    // Internet yo'q: son yo'qolib qolmaydi.
    server.isDown = true;
    await news.refreshUnread();
    expect(news.unread, 2);
    server.isDown = false;

    news.markRead(await news.load());
    expect(news.unread, 0);
    await news.refreshUnread();
    expect(news.unread, 0);
  });

  testWidgets("faqat ekranda turgan post ko'rilgan hisoblanadi", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(telemetry.dispose);
    await telemetry.choose(allowed: true);
    for (var i = 1; i <= 12; i++) {
      server.add('Post $i');
    }
    await tester.pumpWidget(
      AppShell(
        settings: settings,
        home: NewsScreen(news: news),
      ),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(server.events, contains('news_seen 12'));
    expect(server.events, isNot(contains('news_seen 1')));

    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(server.events, contains('news_seen 1'));
    // Oradan tez o'tib ketilgani sanalmaydi.
    expect(server.events, isNot(contains('news_seen 7')));
    expect(server.events.toSet(), hasLength(server.events.length));
  });

  testWidgets('bosilgan bildirishnoma sanaladi', (tester) async {
    addTearDown(telemetry.dispose);
    await telemetry.choose(allowed: true);
    var opened = 0;
    await news.start(onOpen: () => opened++);
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
          _channel.name,
          _channel.codec.encodeMethodCall(const MethodCall('open', '5')),
          null,
        );
    await tester.pump(const Duration(seconds: 11));
    news.dispose();
    expect(opened, 1);
    expect(server.events, contains('news_opened 5'));
  });

  for (final size in const [Size(360, 640), Size(390, 844), Size(1280, 720)]) {
    for (final theme in const [ThemeMode.light, ThemeMode.dark]) {
      testWidgets("sahifa: xato, bo'sh va postlar ($size, $theme)", (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        settings.themeMode = theme;
        server.isDown = true;
        await tester.pumpWidget(
          AppShell(
            settings: settings,
            home: NewsScreen(news: news),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Yangiliklar yuklanmadi'), findsOneWidget);

        server.isDown = false;
        await tester.tap(find.text('Qayta urinish'));
        await tester.pumpAndSettle();
        expect(find.text("Hali yangilik yo'q"), findsOneWidget);

        server
          ..add('Birinchi')
          ..add('Juda uzun sarlavha ' * 5);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          AppShell(
            settings: settings,
            home: NewsScreen(news: news),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Birinchi'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets("o'qilmaganlar soni ko'rinadi ($size, $theme)", (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        settings
          ..themeMode = theme
          ..newsRead = 0;
        server
          ..add('Birinchi')
          ..add('Ikkinchi')
          ..add('Uchinchi');
        await news.refreshUnread();
        final services = AppServices(
          clients: [
            LichessClient(
              httpClient: MockClient((_) async => http.Response('', 200)),
            ),
          ],
          engineFactory: ({netPath, gentle = false}) async => null,
          store: AppStore(MemoryStorage()),
          strongNet: StrongNet(
            directory: null,
            sources: const [],
            size: 1,
            sha256Hex: '',
          ),
          readDevice: () async => const DeviceStatus(),
          settings: settings,
          news: news,
        );
        await tester.pumpWidget(
          AppShell(
            settings: settings,
            home: MainScreen(
              services: services,
              user: const ChessProfile(
                site: ChessSite.lichess,
                username: 'Men',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final badge = find.widgetWithText(Badge, '3');
        expect(badge, findsWidgets);

        await tester.tap(find.text('Sozlamalar').last);
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Yangiliklar'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: find.byType(ListTile), matching: badge),
          findsOneWidget,
        );
        await tester.tap(find.text('Yangiliklar'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(badge, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
