import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/l10n/language.dart';
import 'package:patzer2gm/news.dart';
import 'package:patzer2gm/remote/server_api.dart';
import 'package:patzer2gm/screens/news_screen.dart';
import 'package:patzer2gm/widgets/app_shell.dart';

const _channel = MethodChannel('patzer2gm/news');

/// Serverdagi postlar va kelgan so'rovlar.
class _Server {
  final posts = <Map<String, Object?>>[];
  final devices = <Map<String, dynamic>>[];
  final languages = <String?>[];
  bool isDown = false;

  late final client = MockClient((request) async {
    if (isDown) throw http.ClientException('internet yo\'q');
    if (request.url.path == '/api/devices') {
      devices.add(jsonDecode(request.body) as Map<String, dynamic>);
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
  late News news;
  final shown = <Object?>[];

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    server = _Server();
    settings = AppSettings(MemoryStorage());
    news = News(
      settings,
      ServerApi(server: 'https://server', client: server.client),
    );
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
    final off = News(settings, ServerApi(client: server.client));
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
    }
  }
}
