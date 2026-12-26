import 'package:analysis_core/analysis_core.dart';

import 'app_store.dart';
import 'device_status.dart';
import 'engine_factory.dart';
import 'strong_net.dart';

/// Ekranlar uchun umumiy xizmatlar.
class AppServices {
  const AppServices({
    required this.client,
    required this.engineFactory,
    required this.store,
    required this.strongNet,
    required this.readDevice,
  });

  final LichessClient client;
  final EngineFactory engineFactory;
  final AppStore store;
  final StrongNet strongNet;
  final DeviceStatusReader readDevice;
}
