import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/theme.dart';

void main() {
  test('eski fayldagi qiymatlar saqlanib qoladi', () async {
    final storage = MemoryStorage();
    await storage.write(
      'settings',
      '{"strongOfferDeclined":true,"kelajak":1,"board":"yoq"}',
    );
    final settings = AppSettings(storage);
    await settings.load();
    expect(settings.strongOfferDeclined, isTrue);
    expect(settings.board, BoardTheme.pine);

    settings.themeMode = ThemeMode.light;
    await pumpEventQueue();
    expect(jsonDecode((await storage.read('settings'))!), {
      'strongOfferDeclined': true,
      'kelajak': 1,
      'board': 'yoq',
      'theme': 'light',
    });
  });

  test('buzilgan fayl odatdagi sozlamalarni qoldiradi', () async {
    final storage = MemoryStorage();
    await storage.write('settings', '{"theme":');
    final settings = AppSettings(storage);
    await settings.load();
    expect(settings.themeMode, ThemeMode.system);
  });
}
