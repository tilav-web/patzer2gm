import 'dart:convert';

import 'endgames/endgame_lessons.dart';
import 'openings/opening_lessons.dart';

/// Hamma darslar, ro'yxatda ko'rinadigan tartibda.
class Lessons {
  const Lessons({
    this.openings = const [],
    this.endgames = const [],
    this.rules = const [],
  });

  /// [text]: `assets/content/lessons.json` yoki serverdan kelgan nusxasi.
  /// Bitta dars buzuq bo'lsa ham [FormatException] beradi.
  factory Lessons.parse(String text) {
    final openings = <OpeningLesson>[];
    final endgames = <EndgameLesson>[];
    final rules = <OpeningRule>[];
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      for (final item in json['lessons'] as List<dynamic>) {
        final lesson = item as Map<String, dynamic>;
        switch (lesson['kind']) {
          case 'opening':
            openings.add(OpeningLesson.fromJson(lesson));
          case 'endgame':
            endgames.add(EndgameLesson.fromJson(lesson));
          case 'rule':
            rules.add(OpeningRule.fromJson(lesson));
        }
      }
    } catch (e) {
      // Turi har xil: maydon yo'q, katak nomi noto'g'ri, holat qoidasiz.
      throw FormatException('Darslar buzilgan: $e');
    }
    return Lessons(openings: openings, endgames: endgames, rules: rules);
  }

  final List<OpeningLesson> openings;
  final List<EndgameLesson> endgames;
  final List<OpeningRule> rules;
}
