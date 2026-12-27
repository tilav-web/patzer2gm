import 'package:analysis_core/analysis_core.dart';

import 'app_settings.dart';
import 'app_store.dart';
import 'background_work.dart';
import 'device_status.dart';
import 'engine_factory.dart';
import 'engine_host.dart';
import 'friend_studies.dart';
import 'news.dart';
import 'strong_net.dart';

/// Ekranlar uchun umumiy xizmatlar.
class AppServices {
  AppServices({
    required List<SiteClient> clients,
    required EngineFactory engineFactory,
    required this.store,
    required this.strongNet,
    required this.readDevice,
    AppSettings? settings,
    News? news,
  }) : settings = settings ?? AppSettings(MemoryStorage()),
       _clients = {for (final client in clients) client.site: client},
       engines = EngineHost(engineFactory) {
    this.news = news ?? News(this.settings);
  }

  final Map<ChessSite, SiteClient> _clients;
  final EngineHost engines;
  final AppStore store;
  final AppSettings settings;
  final StrongNet strongNet;
  late final News news;
  final DeviceStatusReader readDevice;
  late final background = BackgroundWork(() => settings.language.strings);

  /// Ekran yopilsa ham davom etadi, shuning uchun hamma joyga bitta.
  late final friends = FriendStudies(
    store: store,
    engines: engines,
    clientOf: clientOf,
    readDevice: readDevice,
  );

  SiteClient clientOf(ChessSite site) => _clients[site]!;
}
