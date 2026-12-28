import 'dart:io';

import 'package:patzer2gm/app_store.dart';
import 'package:patzer2gm/endgames/endgame_lessons.dart';
import 'package:patzer2gm/lessons.dart';
import 'package:patzer2gm/openings/opening_lessons.dart';
import 'package:patzer2gm/remote/lesson_store.dart';
import 'package:patzer2gm/remote/remote_config.dart';
import 'package:patzer2gm/remote/server_api.dart';

/// Ilova ichidagi darslar.
final bundledText = File('assets/content/lessons.json').readAsStringSync();
final bundled = Lessons.parse(bundledText);

OpeningLesson opening(String id) =>
    bundled.openings.singleWhere((lesson) => lesson.id == id);

EndgameLesson endgame(String id) =>
    bundled.endgames.singleWhere((lesson) => lesson.id == id);

LessonStore bundledStore() => LessonStore(
  MemoryStorage(),
  ServerApi(),
  RemoteConfig(MemoryStorage(), ServerApi()),
  lessons: bundled,
);
