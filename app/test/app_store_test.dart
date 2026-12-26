import 'dart:io';

import 'package:analysis_core/analysis_core.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("fayllar qayta o'qiladi, buzilgani e'tiborsiz qoladi", () async {
    final directory = await Directory.systemTemp.createTemp('patzer2gm');
    addTearDown(() => directory.delete(recursive: true));
    const side = SideSummary(accuracy: 71.5, counts: {MoveGlyph.brilliant: 1});
    const summary = GameSummary(white: side, black: side);

    final store = AppStore(FileStorage(directory));
    const user = LichessUser(id: 'tester', username: 'Tester', gameCount: 1);
    await store.loadProfiles();
    expect(store.user, isNull);
    await store.logIn(user);
    await Future.wait([
      for (var i = 0; i < 5; i++) store.saveAnalysis('a', {'n': i}, summary),
    ]);

    final reopened = AppStore(FileStorage(directory));
    await reopened.loadProfiles();
    expect(reopened.user!.username, 'Tester');
    expect(await reopened.analysis('a'), {'n': 4});
    await reopened.loadSummaries(['a', 'yoq']);
    expect(reopened.summary('a')!.white.count(MoveGlyph.brilliant), 1);
    expect(reopened.summary('a')!.white.accuracy, 71.5);
    expect(reopened.summary('yoq'), isNull);

    await File('${directory.path}/users/tester/analyses/a.json')
        .writeAsString('{"n":');
    expect(await reopened.analysis('a'), isNull);

    await reopened.logOut();
    expect(await Directory('${directory.path}/users/tester').exists(), isFalse);
  });

  test("bir profilli eski ma'lumot ko'chiriladi", () async {
    final storage = MemoryStorage();
    await storage.write('profile', '{"username":"Tester"}');
    await storage.write('analyses/a', '{"n":1}');
    final store = AppStore(storage);
    await store.loadProfiles();
    expect(store.user!.id, 'tester');
    expect(await store.analysis('a'), {'n': 1});
    expect(await storage.list('analyses'), isEmpty);
  });

  test("eski nomdagi papka yangi nomga ko'chadi", () async {
    final base = await Directory.systemTemp.createTemp('patzer2gm');
    addTearDown(() => base.delete(recursive: true));
    final old = File('${base.path}/Chess Tahlil/profiles.json');
    await old.create(recursive: true);

    final folder = await openDataFolder(base.path);
    expect(folder.path, endsWith('Patzer2GM'));
    expect(await File('${folder.path}/profiles.json').exists(), isTrue);
    expect(await old.parent.exists(), isFalse);
    expect((await openDataFolder(base.path)).path, folder.path);
  });
}
