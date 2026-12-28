import '../app_store.dart';
import '../lessons.dart';
import 'content_store.dart';
import 'remote_config.dart';
import 'server_api.dart';

/// Debyut va endshpil darslari.
class LessonStore extends ContentStore<Lessons> {
  LessonStore(
    TextStorage storage,
    ServerApi api,
    RemoteConfig config, {
    Lessons lessons = const Lessons(),
  }) : super(storage, api, config, lessons);

  Lessons get lessons => content;

  @override
  String get name => 'lessons';

  @override
  Lessons parse(String text) => Lessons.parse(text);
}
