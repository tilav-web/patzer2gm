import 'package:analysis_core/analysis_core.dart';

import 'app_settings.dart';
import 'app_store.dart';
import 'background_work.dart';
import 'device_status.dart';
import 'engine_factory.dart';
import 'engine_host.dart';
import 'friend_studies.dart';
import 'news.dart';
import 'puzzles/puzzle_store.dart';
import 'remote/lesson_store.dart';
import 'remote/remote_config.dart';
import 'remote/server_api.dart';
import 'remote/telemetry.dart';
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
    RemoteConfig? config,
    Telemetry? telemetry,
    LessonStore? lessons,
    PuzzleStore? puzzles,
    News? news,
  }) : settings = settings ??= AppSettings(MemoryStorage()),
       _clients = {for (final client in clients) client.site: client},
       config = config ??= RemoteConfig(MemoryStorage(), ServerApi()),
       lessonStore =
           lessons ?? LessonStore(MemoryStorage(), ServerApi(), config),
       puzzles = puzzles ?? PuzzleStore(MemoryStorage(), ServerApi(), config),
       telemetry = telemetry ??= Telemetry(
         MemoryStorage(),
         ServerApi(),
         settings,
       ),
       news = news ?? News(settings, ServerApi(), telemetry),
       engines = EngineHost(engineFactory);

  final Map<ChessSite, SiteClient> _clients;
  final EngineHost engines;
  final AppStore store;
  final AppSettings settings;
  final StrongNet strongNet;
  final RemoteConfig config;
  final Telemetry telemetry;
  final LessonStore lessonStore;
  final PuzzleStore puzzles;
  final News news;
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
