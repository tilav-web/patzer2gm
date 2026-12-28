import 'package:dartchess/dartchess.dart';

import '../l10n/local_text.dart';
import '../openings/opening_lessons.dart';

/// Mashqda nimaga erishish kerak.
enum EndgameGoal {
  mate,

  /// Mat shart emas: farzin chiqarish yoki raqibni yolg'iz qoldirish yetarli.
  win,

  /// Kuchliroq raqibga yutqazmaslik.
  draw,
}

/// Ilova o'rgatadigan endshpil.
class EndgameLesson {
  EndgameLesson._(Map<String, dynamic> json, this.start)
    : id = json['id'] as String,
      goal = EndgameGoal.values.byName(json['goal'] as String),
      fen = json['fen'] as String,
      name = LocalText.fromJson(json['name'] as Map<String, dynamic>),
      why = LocalText.fromJson(json['why'] as Map<String, dynamic>),
      careful = LocalText.fromJson(json['careful'] as Map<String, dynamic>),
      steps = readSteps(start, json['moves'] as List<dynamic>);

  factory EndgameLesson.fromJson(Map<String, dynamic> json) {
    final start = Chess.fromSetup(Setup.parseFen(json['fen'] as String));
    final lesson = EndgameLesson._(json, start);
    final explained = lesson.steps.every(
      (step) => step.text != null || step.before.turn != lesson.side,
    );
    if (!explained) throw FormatException("Izohi yo'q: ${lesson.id}");
    return lesson;
  }

  /// "O'rganildi" belgisi shu nom bilan saqlanadi.
  final String id;
  final EndgameGoal goal;
  final String fen;
  final Position start;
  final LocalText name;

  /// Asosiy g'oya va u qachon kerak bo'lishi.
  final LocalText why;

  /// Shu endshpilda ko'p uchraydigan xato.
  final LocalText careful;

  /// Namuna yo'l.
  final List<LessonStep> steps;

  /// Foydalanuvchi shu rangda o'ynaydi va birinchi bo'lib yuradi.
  Side get side => start.turn;
}
