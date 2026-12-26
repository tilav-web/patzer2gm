import 'dart:convert';
import 'dart:typed_data';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:file_selector/file_selector.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/screens/pgn_import_screen.dart';

const _user = ChessProfile(username: 'Ali');

const _games = '''
[White "ali"]
[Black "Vali"]
[Result "1-0"]

1. e4 e5 2. Nf3 1-0

[White "Soli"]
[Black "Ali"]
[Result "0-1"]

1. d4 d5 2. c4 0-1

[White "Soli"]
[Black "Vali"]
[Result "1/2-1/2"]

1. c4 c5 1/2-1/2
''';

Future<AppStore> _open(WidgetTester tester, PgnFilePicker pickFile) async {
  final store = AppStore(MemoryStorage());
  await store.logIn(_user);
  await tester.pumpWidget(
    MaterialApp(
      home: PgnImportScreen(store: store, user: _user, pickFile: pickFile),
    ),
  );
  return store;
}

Future<void> _choose(WidgetTester tester) => tester
    .runAsync(() async {
      await tester.tap(find.text('Fayl tanlash'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    })
    .then((_) => tester.pumpAndSettle());

void main() {
  testWidgets("fayldan faqat o'z o'yinlari qo'shiladi", (tester) async {
    final store = await _open(
      tester,
      () async => XFile.fromData(utf8.encode(_games), path: 'oyinlar.pgn'),
    );
    await _choose(tester);
    expect(find.text("3 ta o'yin topildi."), findsOneWidget);
    // Ism profil nomiga mos, lekin harf kattaligi har xil yozilgan.
    await tester.ensureVisible(find.text("2 ta o'yinni qo'shish"));
    await tester.tap(find.text("2 ta o'yinni qo'shish"));
    await tester.pumpAndSettle();
    expect(store.imported, hasLength(2));
    expect(
      {for (final g in store.imported) g.ownSide},
      {Side.white, Side.black},
    );
  });

  testWidgets("katta va o'qilmagan fayl", (tester) async {
    XFile? file = XFile.fromData(Uint8List(PgnImportScreen.maxBytes + 1));
    await _open(tester, () async => file ?? (throw Exception()));
    await _choose(tester);
    expect(find.textContaining('Juda katta'), findsOneWidget);
    file = null;
    await _choose(tester);
    expect(find.text("Faylni o'qib bo'lmadi."), findsOneWidget);
  });

  test("takror qo'shilmaydi, o'chirilgani butunlay yo'qoladi", () async {
    final storage = MemoryStorage();
    final store = AppStore(storage);
    await store.logIn(_user);
    final import = parsePgnGames(_games, now: DateTime(2026));
    final games = import.gamesOf(import.players.first);
    expect(await store.addImported(games), games.length);
    expect(await store.addImported(games), 0);
    await store.toggleFavorite(games.first);

    final reopened = AppStore(storage);
    await reopened.loadProfiles();
    expect(reopened.imported.length, games.length);
    expect(reopened.imported.first.ownSide, isNotNull);

    await reopened.removeImported({for (final g in games) g.id});
    expect(reopened.imported, isEmpty);
    expect(reopened.favorites, isEmpty);
    final last = AppStore(storage);
    await last.loadProfiles();
    expect(last.imported, isEmpty);
    expect(last.favorites, isEmpty);
  });
}
