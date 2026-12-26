import 'package:flutter_test/flutter_test.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/widgets/window_placement.dart';

void main() {
  test('joy matn sifatida saqlanadi', () {
    const placement = WindowPlacement(-1900, 10, -700, 810, maximized: true);
    expect('${WindowPlacement.tryParse('$placement')}', '$placement');
    for (final broken in [null, '', '1,2,3', '5,5,5,5,0', 'a,b,c,d,e']) {
      expect(WindowPlacement.tryParse(broken), isNull, reason: broken);
    }
  });

  test("ikkinchi oyna surilib, ekranga sig'may qolsa burchakdan ochiladi", () {
    const area = WindowPlacement(0, 0, 1920, 1040);
    expect(
      '${const WindowPlacement(100, 100, 1300, 900).cascaded(32, area: area)}',
      '132,132,1332,932,0',
    );
    expect(
      '${const WindowPlacement(700, 220, 1900, 1020, maximized: true).cascaded(32, area: area)}',
      '0,0,1200,800,0',
    );
  });

  test("o'yin oynasi joyi qayta ochilganda ham bor", () async {
    final storage = MemoryStorage();
    AppSettings(storage).gameWindow = '1,2,300,400,0';
    await Future<void>.delayed(Duration.zero);
    final settings = AppSettings(storage);
    await settings.load();
    expect(settings.gameWindow, '1,2,300,400,0');
  });
}
