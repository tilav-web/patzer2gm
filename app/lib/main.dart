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
  runApp(
    Patzer2GmApp(
      services: AppServices(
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
      ),
    ),
  );
}

class Patzer2GmApp extends StatelessWidget {
  const Patzer2GmApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final user = services.store.user;
    return GameWindows(
      services: services,
      child: AppShell(
        settings: services.settings,
        // Kirgan foydalanuvchi kirish sahifasini qayta ko'rmaydi.
        home: user == null
            ? HomeScreen(services: services)
            : GamesScreen(services: services, user: user),
      ),
    );
  }
}
