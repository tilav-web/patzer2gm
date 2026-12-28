import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/l10n/strings.dart';
import 'package:patzer2gm/lessons.dart';
import 'package:patzer2gm/remote/lesson_store.dart';
import 'package:patzer2gm/remote/remote_config.dart';
import 'package:patzer2gm/remote/server_api.dart';

import 'bundled_lessons.dart';

/// Bitta nashrni beradigan server.
class _Server {
  bool online = true;
  String body = '';
  String? hash;
  int version = 2;
  int format = 1;
  final downloads = <String>[];
  late final api = ServerApi(
    server: 'https://server',
    client: MockClient((request) async {
      if (!online) throw http.ClientException("internet yo'q");
      if (request.url.path != '/api/config') {
        downloads.add(request.url.path);
        return http.Response.bytes(utf8.encode(body), 200);
      }
      return http.Response(
        jsonEncode({
          'features': <String, Object?>{},
          'content': {
            'lessons': {
              'version': version,
              'format': format,
              'sha256': hash ?? '${sha256.convert(utf8.encode(body))}',
            },
          },
        }),
        200,
      );
    }),
  );
}

String _edited(void Function(List<dynamic> lessons) edit) {
  final json = jsonDecode(bundledText) as Map<String, dynamic>;
  edit(json['lessons'] as List<dynamic>);
  return jsonEncode(json);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Server server;
  late MemoryStorage storage;

  setUp(() {
    server = _Server();
    storage = MemoryStorage();
  });

  /// Ilova ochilib, server javobini kutib olgan holat.
  Future<LessonStore> open() async {
    final config = RemoteConfig(
      MemoryStorage(),
      server.api,
      platform: 'android',
      build: 1,
    );
    final store = LessonStore(storage, server.api, config);
    addTearDown(config.dispose);
    addTearDown(store.dispose);
    await store.load();
    store.start();
    await config.start();
    await pumpEventQueue();
    return store;
  }

  String firstName(LessonStore store) =>
      store.lessons.openings.first.name.of(const Strings());

  final changed = _edited(
    (lessons) => (lessons.first as Map)['name']['uz'] = 'Yangi nom',
  );

  test('server jim: ilova ichidagi darslar', () async {
    server.online = false;
    final store = await open();
    expect(store.lessons.openings, hasLength(14));
    expect(store.lessons.endgames, hasLength(9));
    expect(store.lessons.rules, hasLength(6));
  });

  test("nashr ilovadagidek bo'lsa, yuklanmaydi", () async {
    server.body = bundledText;
    await open();
    expect(server.downloads, isEmpty);
  });

  test('yangi nashr yuklanadi va internetsiz ham qoladi', () async {
    server.body = changed;
    expect(firstName(await open()), 'Yangi nom');
    expect(server.downloads, ['/api/content/lessons/2']);
    server.online = false;
    expect(firstName(await open()), 'Yangi nom');
  });

  test("buzuq, chala yoki notanish nashr eskisini o'zgartirmaydi", () async {
    final cases = <void Function()>[
      () => server.body = '{"lessons": [',
      () => server.body = _edited(
        (lessons) => (lessons.first as Map)['moves'][0]['san'] = 'e5',
      ),
      () => server.body = _edited(
        (lessons) => ((lessons.first as Map)['why'] as Map).remove('ru'),
      ),
      () => server
        ..body = changed
        ..hash = 'boshqa',
      () => server
        ..body = changed
        ..format = 2,
    ];
    for (final (i, change) in cases.indexed) {
      server = _Server();
      change();
      final store = await open();
      expect(firstName(store), isNot('Yangi nom'), reason: '$i');
      expect(store.lessons.openings, hasLength(14), reason: '$i');
      expect(await storage.read('lessons'), isNull, reason: '$i');
    }
    expect(server.downloads, isEmpty, reason: 'notanish tuzilish yuklanmaydi');
  });

  test("saqlangan nusxa buzilsa, ilova ichidagisi ishlaydi", () async {
    server.online = false;
    await storage.write('lessons', '{');
    expect((await open()).lessons.openings, hasLength(14));
  });

  test("notanish turdagi dars o'tkazib yuboriladi", () {
    final lessons = Lessons.parse(
      _edited((lessons) => lessons.add({'id': 'x', 'kind': 'video'})),
    );
    expect(lessons.openings, hasLength(14));
  });
}
