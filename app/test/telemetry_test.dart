import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/remote/server_api.dart';
import 'package:patzer2gm/remote/telemetry.dart';
import 'package:patzer2gm/screens/feedback_screen.dart';
import 'package:patzer2gm/widgets/app_shell.dart';
import 'package:patzer2gm/widgets/telemetry_consent.dart';

class _Server {
  /// `null`: internet yo'q.
  int? status = 204;
  final requests = <(String, Map<String, dynamic>)>[];
  late final api = ServerApi(
    server: 'https://server',
    client: MockClient((request) async {
      final status = this.status;
      if (status == null) throw http.ClientException("internet yo'q");
      requests.add((
        '${request.method} ${request.url.path}',
        request.body.isEmpty
            ? const {}
            : jsonDecode(request.body) as Map<String, dynamic>,
      ));
      return http.Response('', status);
    }),
  );

  List<String> get paths => [for (final (path, _) in requests) path];

  /// Hamma yuborilgan voqealar nomi.
  List<Object?> get events => [
    for (final (path, body) in requests)
      if (path == 'POST /api/events')
        for (final event in body['events'] as List)
          (event as Map<String, dynamic>)['name'],
  ];
}

void main() {
  late _Server server;
  late MemoryStorage storage;

  setUp(() {
    server = _Server();
    storage = MemoryStorage();
  });

  Future<Telemetry> open(WidgetTester tester, {ServerApi? api}) async {
    final telemetry = Telemetry(
      storage,
      api ?? server.api,
      AppSettings(MemoryStorage()),
      usernames: () => ['Magnus'],
      build: 7,
      platform: 'android',
    );
    addTearDown(telemetry.dispose);
    await telemetry.load();
    await telemetry.start();
    return telemetry;
  }

  Future<void> wait(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 11));

  void hide(WidgetTester tester) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  void show(WidgetTester tester) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  testWidgets('rozilik bo\'lmasa hech narsa yuborilmaydi', (tester) async {
    final telemetry = await open(tester);
    expect(telemetry.shouldAsk, isTrue);
    for (final allowed in [null, false]) {
      if (allowed != null) await telemetry.choose(allowed: allowed);
      telemetry.add(TelemetryEvent.section, detail: 'play');
      await telemetry.addCrash(StateError('xato'), StackTrace.current);
      await wait(tester);
    }
    hide(tester);
    show(tester);
    await wait(tester);
    expect(server.requests, isEmpty);
    expect(telemetry.shouldAsk, isFalse);
    // Rad etilgani eslab qolinadi.
    expect((await open(tester)).shouldAsk, isFalse);
  });

  testWidgets("eski rozilik yangi statistikani qamramaydi", (tester) async {
    final id = 'a' * 32;
    await storage.write('telemetry', '{"allowed":true,"install":"$id"}');
    final telemetry = await open(tester);
    expect(telemetry.shouldAsk, isTrue);
    expect(telemetry.isAllowed, isFalse);
    await wait(tester);
    expect(server.requests, isEmpty);
    await telemetry.choose(allowed: true);
    expect((await open(tester)).isAllowed, isTrue);

    // Endi rad etsa, eskidan yuborilgani ham o'chadi.
    await storage.write('telemetry', '{"allowed":true,"install":"$id"}');
    server.requests.clear();
    await (await open(tester)).choose(allowed: false);
    expect(server.paths, ['DELETE /api/installs/$id']);
    await storage.write('telemetry', '{"allowed":false,"install":null}');
    expect((await open(tester)).shouldAsk, isFalse);
  });

  testWidgets('server berilmagan yig\'ishda hammasi o\'chiq', (tester) async {
    final telemetry = await open(tester, api: ServerApi());
    expect(telemetry.isEnabled, isFalse);
    expect(telemetry.shouldAsk, isFalse);
  });

  testWidgets('voqealar yig\'ilib yuboriladi, internet yo\'qolsa kutadi', (
    tester,
  ) async {
    final telemetry = await open(tester);
    await telemetry.choose(allowed: true);
    final visit = LessonVisit(telemetry, 'italian');
    visit.leave(step: 3);
    server.status = null;
    await wait(tester);
    expect(server.requests, isEmpty);

    server.status = 204;
    telemetry.add(TelemetryEvent.section, detail: 'play');
    await wait(tester);
    expect(server.events, ['open', 'lesson_started', 'lesson_left', 'section']);
    final (_, body) = server.requests.single;
    final install = body['install'] as Map<String, dynamic>;
    expect(install['id'], matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(install, containsPair('build', 7));
    expect(install, containsPair('language', 'uz'));
    final left = (body['events'] as List)[2] as Map<String, dynamic>;
    expect(left, containsPair('detail', 'italian'));
    expect(left, containsPair('value', 3));

    // Rad etilgan voqealar qayta-qayta yuborilmaydi.
    server.status = 400;
    telemetry.add(TelemetryEvent.section, detail: 'stats');
    await wait(tester);
    server.status = 204;
    server.requests.clear();
    telemetry.add(TelemetryEvent.section, detail: 'home');
    await wait(tester);
    expect(server.events, ['section']);
  });

  testWidgets('rozilik qaytarib olinsa serverdagisi ham o\'chadi', (
    tester,
  ) async {
    final telemetry = await open(tester);
    await telemetry.choose(allowed: true);
    await wait(tester);
    final (_, body) = server.requests.single;
    final id = (body['install'] as Map<String, dynamic>)['id'];

    // Internet yo'q: ilova keyingi ochilganda o'chiradi.
    server.status = null;
    await telemetry.choose(allowed: false);
    server.status = 204;
    server.requests.clear();
    await open(tester);
    expect(server.paths, ['DELETE /api/installs/$id']);
    server.requests.clear();
    final again = await open(tester);
    expect(server.requests, isEmpty);

    // Keyin yana rozi bo'lsa, belgi yangi.
    await again.choose(allowed: true);
    await wait(tester);
    final (_, next) = server.requests.single;
    expect((next['install'] as Map<String, dynamic>)['id'], isNot(id));
  });

  testWidgets('ochiq turib o\'chib qolgani keyingi safar bilinadi', (
    tester,
  ) async {
    await (await open(tester)).choose(allowed: true);
    // Fonga o'tib yopildi: bu odatdagi hol.
    hide(tester);
    await tester.pump();
    server.requests.clear();
    show(tester);
    hide(tester);
    await tester.pump();
    await open(tester);
    await wait(tester);
    expect(server.events, ['open']);

    // Endi ochiq turganida yo'qoldi.
    server.requests.clear();
    show(tester);
    await tester.pump();
    await open(tester);
    await wait(tester);
    expect(server.events, ['open', 'unexpected_exit']);
  });

  testWidgets('xatolikda username, havola va papka nomi ketmaydi', (
    tester,
  ) async {
    final telemetry = await open(tester);
    await telemetry.choose(allowed: true);
    final stack = StackTrace.fromString(
      '#0 A.b (package:patzer2gm/a.dart:1:2)\n'
      r'#1 c (C:\Users\Alisher\x.dart:3:4)',
    );
    Future<Map<String, dynamic>> send(Object error, [StackTrace? s]) async {
      server.requests.clear();
      await telemetry.addCrash(error, s ?? stack);
      return server.requests.single.$2;
    }

    final error = StateError(
      'magnus: https://lichess.org/api/user/dosti /home/ali/f',
    );
    final crash = await send(error);
    expect(crash['message'], 'Bad state: …: https://lichess.org/… /home/…/f');
    expect(crash['kind'], 'StateError');
    expect(crash['stack'], isNot(contains('Alisher')));
    expect(crash['stack'], contains('package:patzer2gm/a.dart:1:2'));

    final pgn = await send(const FormatException('Xato PGN', '[White "Ali"]'));
    expect(pgn['message'], 'Xato PGN');
    final file = await send(const FileSystemException('Yozilmadi', '/x/dosti'));
    expect(file['message'], isNot(contains('dosti')));

    // Takrori yuborilmaydi.
    server.requests.clear();
    await telemetry.addCrash(error, stack);
    expect(server.requests, isEmpty);
  });

  // Eng kichik telefon va kompyuter.
  for (final size in const [Size(320, 568), Size(1280, 720)]) {
    testWidgets('rozilik oynasi ($size)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final telemetry = await open(tester);
      await tester.pumpWidget(
        AppShell(
          settings: AppSettings(MemoryStorage()),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => askTelemetryConsent(context, telemetry),
              child: const Text('ochish'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ochish'));
      await tester.pumpAndSettle();
      // Oyna chetini bosish javob emas.
      await tester.tapAt(const Offset(2, 2));
      await tester.pumpAndSettle();
      final yes = find.widgetWithText(FilledButton, 'Roziman');
      final no = find.widgetWithText(FilledButton, "Yo'q");
      expect(tester.getSize(yes), tester.getSize(no));
      await tester.tap(no);
      await tester.pumpAndSettle();
      expect(telemetry.shouldAsk, isFalse);
      expect(telemetry.isAllowed, isFalse);
    });

    testWidgets('fikr yuboriladi ($size)', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final telemetry = await open(tester);
      await tester.pumpWidget(
        AppShell(
          settings: AppSettings(MemoryStorage()),
          home: FeedbackScreen(telemetry: telemetry),
        ),
      );
      final button = find.widgetWithText(FilledButton, 'Yuborish');
      expect(tester.widget<FilledButton>(button).enabled, isFalse);
      await tester.tap(find.text('Taklif'));
      await tester.enterText(find.byType(TextField).first, " Zo'r ");
      await tester.pumpAndSettle();
      await tester.ensureVisible(button);

      // Yuborilmasa, yozgani joyida qoladi.
      server.status = null;
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(find.textContaining('Yuborilmadi'), findsOneWidget);
      expect(find.text(" Zo'r "), findsOneWidget);

      // Xabar tugmani berkitib turmasin.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      server.status = 204;
      await tester.tap(button);
      await tester.pump();
      final (path, body) = server.requests.single;
      expect(path, 'POST /api/feedback');
      expect(body, containsPair('kind', 'idea'));
      expect(body, containsPair('text', "Zo'r"));
      expect(body, isNot(contains('install')));
      await tester.pumpAndSettle();
    });
  }
}
