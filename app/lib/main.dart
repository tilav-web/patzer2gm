import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/strings.dart';

import 'app_services.dart';
import 'app_store.dart';
import 'device_status.dart';
import 'engine_factory.dart';
import 'screens/games_screen.dart';
import 'screens/home_screen.dart';
import 'strong_net.dart';
import 'theme.dart';

Future<void> main() async {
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
    return MaterialApp(
      title: 'Patzer2GM',
      builder: (_, child) =>
          StringsScope(strings: const Strings(), child: child!),
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      // Kirgan foydalanuvchi kirish sahifasini qayta ko'rmaydi.
      home: user == null
          ? HomeScreen(services: services)
          : GamesScreen(services: services, user: user),
    );
  }
}
