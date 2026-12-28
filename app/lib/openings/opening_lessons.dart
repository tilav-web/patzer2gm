import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import '../l10n/local_text.dart';

/// Ilova o'rgatadigan debyut.
class OpeningLesson {
  OpeningLesson.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      side = Side.values.byName(json['side'] as String),
      name = LocalText.fromJson(json['name'] as Map<String, dynamic>),
      why = LocalText.fromJson(json['why'] as Map<String, dynamic>),
      plan = LocalText.fromJson(json['plan'] as Map<String, dynamic>),
      careful = LocalText.fromJson(json['careful'] as Map<String, dynamic>),
      steps = readSteps(Chess.initial, json['moves'] as List<dynamic>) {
    if (steps.any((step) => step.text == null)) {
      throw FormatException("Izohi yo'q: $id");
    }
  }

  /// "O'rganildi" belgisi shu nom bilan saqlanadi.
  final String id;

  /// Foydalanuvchi shu rangda o'ynaydi.
  final Side side;
  final LocalText name;

  /// Nega aynan shunday boshlash kerak va kimga mos.
  final LocalText why;

  /// Darsdan keyin nima qilish kerak.
  final LocalText plan;

  /// Shu debyutda ko'p uchraydigan xato.
  final LocalText careful;

  /// Asosiy yo'l.
  final List<LessonStep> steps;

  /// Ro'yxatdagi kichik doska: debyut tanib olinadigan joy.
  Position get face => steps[math.min(5, steps.length) - 1].after;
}

/// Darsdagi bitta yurish.
class LessonStep {
  const LessonStep({
    required this.before,
    required this.move,
    required this.san,
    required this.after,
    required this.arrows,
    required this.text,
  });

  final Position before;
  final NormalMove move;
  final String san;
  final Position after;

  /// Yurishdan keyin ko'rsatiladigan chiziqlar.
  final List<(Square, Square)> arrows;

  /// Yurishning sababi. Endshpilda raqib yurishi izohlanmaydi.
  final LocalText? text;

  /// `3. Bc4` yoki `3... Bc5`.
  String get title =>
      '${before.fullmoves}${before.turn == Side.white ? '.' : '...'} $san';
}

/// [start] dan boshlangan yurishlar. Qoidasiz yurish bo'lsa, xato beradi.
List<LessonStep> readSteps(Position start, List<dynamic> json) {
  if (json.isEmpty) throw const FormatException("Yurishlar yo'q");
  final steps = <LessonStep>[];
  var position = start;
  for (final item in json.cast<Map<String, dynamic>>()) {
    final san = item['san'] as String;
    final move = position.parseSan(san);
    if (move is! NormalMove) throw FormatException('Yurish: $san');
    final next = position.playUnchecked(move);
    steps.add(
      LessonStep(
        before: position,
        move: move,
        san: san,
        after: next,
        arrows: _readArrows(item['arrows'] as List<dynamic>),
        text: switch (item['text']) {
          final Map<String, dynamic> text => LocalText.fromJson(text),
          _ => null,
        },
      ),
    );
    position = next;
  }
  return steps;
}

/// Har qanday debyutga tegishli qoida, bitta holatda.
class OpeningRule {
  OpeningRule.fromJson(Map<String, dynamic> json)
    : fen = json['fen'] as String,
      arrows = _readArrows(json['arrows'] as List<dynamic>),
      name = LocalText.fromJson(json['name'] as Map<String, dynamic>),
      text = LocalText.fromJson(json['text'] as Map<String, dynamic>) {
    Chess.fromSetup(Setup.parseFen(fen));
  }

  final String fen;
  final List<(Square, Square)> arrows;
  final LocalText name;
  final LocalText text;
}

List<(Square, Square)> _readArrows(List<dynamic> arrows) => [
  for (final arrow in arrows.cast<String>())
    (
      Square.fromName(arrow.substring(0, 2)),
      Square.fromName(arrow.substring(2)),
    ),
];
