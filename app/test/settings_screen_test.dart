import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:patzer2gm/app_services.dart';
import 'package:patzer2gm/app_settings.dart';
import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/device_status.dart';
import 'package:patzer2gm/licenses.dart';
import 'package:patzer2gm/screens/settings_screen.dart';
import 'package:patzer2gm/strong_net.dart';
import 'package:patzer2gm/widgets/app_shell.dart';

Future<void> _openSettings(WidgetTester tester, {ThemeMode? theme}) async {
  final settings = AppSettings(MemoryStorage());
  if (theme != null) settings.themeMode = theme;
  await tester.pumpWidget(
    AppShell(
      settings: settings,
      home: SettingsScreen(
        services: AppServices(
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
          settings: settings,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const channel = MethodChannel('plugins.flutter.io/url_launcher');

  // Kichik telefon, oddiy telefon va kompyuter.
  for (final size in const [Size(360, 640), Size(390, 844), Size(1280, 720)]) {
    for (final theme in const [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('maxfiylik siyosati brauzerda ochiladi ($size, $theme)', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final opened = <Object?>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            if (call.method == 'launch') {
              opened.add((call.arguments as Map<Object?, Object?>)['url']);
            }
            return true;
          },
        );
        await _openSettings(tester, theme: theme);
        expect(find.textContaining('rasmiy aloqasi'), findsOneWidget);
        final row = find.text('Maxfiylik siyosati');
        await tester.ensureVisible(row);
        await tester.pumpAndSettle();
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(opened, ['https://patzer2gm.uz/privacy.html?lang=uz']);
        expect(find.byType(SnackBar), findsNothing);
      });
    }
  }

  for (final size in const [Size(360, 640), Size(390, 844), Size(1280, 720)]) {
    for (final theme in const [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('manba kodi va litsenziyalar ochiladi ($size, $theme)', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final opened = <Object?>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          (call) async {
            if (call.method == 'launch') {
              opened.add((call.arguments as Map<Object?, Object?>)['url']);
            }
            return true;
          },
        );
        await _openSettings(tester, theme: theme);
        for (final title in const ['Manba kodi', 'Litsenziyalar']) {
          final row = find.text(title);
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          await tester.tap(row);
          await tester.pumpAndSettle();
        }
        expect(opened, ['https://github.com/tilav-web/patzer2gm']);
        expect(find.byType(LicensePage), findsOneWidget);
        expect(find.textContaining('TILAV MCHJ'), findsWidgets);
      });
    }
  }

  testWidgets("shriftlar litsenziyasi ro'yxatda bor", (tester) async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    registerFontLicenses();
    final entries = await tester.runAsync(LicenseRegistry.licenses.toList);
    expect(entries!.expand((e) => e.packages), ['Figtree', 'Onest']);
    expect(
      entries.first.paragraphs.map((p) => p.text).join(),
      contains('SIL Open Font License'),
    );
  });

  testWidgets("havola ochilmasa, o'zi ko'rsatiladi", (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async => throw PlatformException(code: 'xato'),
    );
    await _openSettings(tester);
    final row = find.text('Maxfiylik siyosati');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.textContaining('privacy.html'), findsOneWidget);
  });
}
