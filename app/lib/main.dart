import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'app_settings.dart';
import 'app_store.dart';
import 'device_status.dart';
import 'engine_factory.dart';
import 'l10n/language.dart';
import 'remote/remote_config.dart';
import 'remote/server_api.dart';
import 'screens/home_screen.dart';
import 'screens/main_screen.dart';
import 'screens/news_screen.dart';
import 'strong_net.dart';
import 'widgets/app_shell.dart';
import 'widgets/game_window.dart';
import 'widgets/update_notice.dart';

Future<void> main() async {
  enableGameWindows();
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await createStorage();
  final store = AppStore(storage);
  final settings = AppSettings(
    storage,
    deviceLanguage: AppLanguage.of(PlatformDispatcher.instance.locale),
  );
  final config = RemoteConfig(storage, ServerApi());
  await Future.wait([store.loadProfiles(), settings.load(), config.load()]);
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
    config: config,
  );
  await services.background.load();
  final navigator = GlobalKey<NavigatorState>();
  runApp(Patzer2GmApp(services: services, navigatorKey: navigator));
  unawaited(config.start());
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
        builder: (child) => UpdateGate(services: services, child: child),
        // Kirgan foydalanuvchi kirish sahifasini qayta ko'rmaydi.
        home: user == null
            ? HomeScreen(services: services)
            : MainScreen(services: services, user: user),
      ),
    );
  }
}
