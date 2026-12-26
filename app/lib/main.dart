import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import 'app_services.dart';
import 'app_store.dart';
import 'device_status.dart';
import 'engine_factory.dart';
import 'screens/games_screen.dart';
import 'screens/home_screen.dart';
import 'strong_net.dart';
import 'widgets/app_shell.dart';
import 'widgets/game_window.dart';

Future<void> main() async {
  enableGameWindows();
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore(await createStorage());
  await store.loadProfiles();
  runApp(
    Patzer2GmApp(
      services: AppServices(
        clients: [LichessClient(), ChessComClient()],
        engineFactory: createEngine,
        store: store,
        strongNet: await StrongNet.open(),
        readDevice: readDeviceStatus,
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
      store: services.store,
      child: AppShell(
        // Kirgan foydalanuvchi kirish sahifasini qayta ko'rmaydi.
        home: user == null
            ? HomeScreen(services: services)
            : GamesScreen(services: services, user: user),
      ),
    );
  }
}
