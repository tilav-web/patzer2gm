import 'dart:ui' show PlatformDispatcher;

import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'app_settings.dart';
import 'app_store.dart';
import 'device_status.dart';
import 'engine_factory.dart';
import 'l10n/language.dart';
import 'screens/games_screen.dart';
import 'screens/home_screen.dart';
import 'screens/news_screen.dart';
import 'strong_net.dart';
import 'widgets/app_shell.dart';
import 'widgets/game_window.dart';

Future<void> main() async {
  enableGameWindows();
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await createStorage();
  final store = AppStore(storage);
  final settings = AppSettings(
    storage,
    deviceLanguage: AppLanguage.of(PlatformDispatcher.instance.locale),
  );
  await Future.wait([store.loadProfiles(), settings.load()]);
  final services = AppServices(
    clients: [LichessClient(), ChessComClient()],
    engineFactory: ({netPath, gentle = false}) => createEngine(
      netPath: netPath,
      gentle: gentle,
      power: settings.enginePower,
    ),
    store: store,
    strongNet: await StrongNet.open(),
    readDevice: readDeviceStatus,
    settings: settings,
  );
  await services.background.load();
  final navigator = GlobalKey<NavigatorState>();
  runApp(Patzer2GmApp(services: services, navigatorKey: navigator));
  await services.news.start(
    onOpen: () => navigator.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => NewsScreen(news: services.news)),
    ),
  );
}

class Patzer2GmApp extends StatelessWidget {
  const Patzer2GmApp({super.key, required this.services, this.navigatorKey});

  final AppServices services;
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  Widget build(BuildContext context) {
    final user = services.store.user;
    return GameWindows(
      services: services,
      child: AppShell(
        settings: services.settings,
        navigatorKey: navigatorKey,
        // Kirgan foydalanuvchi kirish sahifasini qayta ko'rmaydi.
        home: user == null
            ? HomeScreen(services: services)
            : GamesScreen(services: services, user: user),
      ),
    );
  }
}
