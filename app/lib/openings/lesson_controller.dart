import 'dart:async';

import 'package:dartchess/dartchess.dart';
import 'package:flutter/foundation.dart';

import 'opening_lessons.dart';

enum LessonPhase {
  /// Nega shunday boshlanadi.
  intro,

  /// Yurishlar bittalab ko'rsatiladi.
  study,

  /// Keyingi reja va ko'p uchraydigan xato.
  plan,

  /// Foydalanuvchi yurishlarni o'zi takrorlaydi.
  practice,
  finished,
}

/// Bitta debyut darsi.
class LessonController extends ChangeNotifier {
  LessonController(this.lesson) : steps = lesson.steps;

  final OpeningLesson lesson;
  final List<OpeningStep> steps;

  /// Raqib javobidan oldingi tanaffus.
  static const replyDelay = Duration(milliseconds: 600);

  var _phase = LessonPhase.intro;
  LessonPhase get phase => _phase;

  /// [LessonPhase.study] da ko'rsatilgan, [LessonPhase.practice] da qilinishi
  /// kerak bo'lgan yurish.
  int _index = 0;
  int get index => _index;
  OpeningStep get step => steps[_index];

  /// Mashqda oxirgi to'g'ri yurish.
  OpeningStep? get done => _index == 0 ? null : steps[_index - 1];

  /// Oxirgi urinish darsdagi yurish emas edi.
  bool _isWrong = false;
  bool get isWrong => _isWrong;

  bool _showsHint = false;
  bool get showsHint => _showsHint;

  Timer? _reply;

  bool get isMyTurn =>
      _phase == LessonPhase.practice && step.before.turn == lesson.side;

  /// Doskadagi holat va unga olib kelgan yurish.
  (Position, NormalMove?) get board => switch (_phase) {
    LessonPhase.intro => (Chess.initial, null),
    LessonPhase.study => (step.after, step.move),
    LessonPhase.practice => (step.before, done?.move),
    LessonPhase.plan ||
    LessonPhase.finished => (steps.last.after, steps.last.move),
  };

  void next() {
    switch (_phase) {
      case LessonPhase.intro:
        _phase = LessonPhase.study;
        _index = 0;
      case LessonPhase.study when _index + 1 < steps.length:
        _index++;
      case LessonPhase.study:
        _phase = LessonPhase.plan;
      case LessonPhase.plan || LessonPhase.finished:
        startPractice();
        return;
      case LessonPhase.practice:
        return;
    }
    notifyListeners();
  }

  void back() {
    switch (_phase) {
      case LessonPhase.study when _index > 0:
        _index--;
      case LessonPhase.study:
        _phase = LessonPhase.intro;
      case LessonPhase.plan || LessonPhase.practice || LessonPhase.finished:
        _reply?.cancel();
        _phase = LessonPhase.study;
        _index = steps.length - 1;
      case LessonPhase.intro:
        return;
    }
    notifyListeners();
  }

  void startPractice() {
    _reply?.cancel();
    _phase = LessonPhase.practice;
    _index = 0;
    _isWrong = false;
    _showsHint = false;
    notifyListeners();
    _replyIfNeeded();
  }

  void play(Move move) {
    if (!isMyTurn) return;
    if (step.before.normalizeMove(move) != step.move) {
      _isWrong = true;
      notifyListeners();
      return;
    }
    _advance();
  }

  void showHint() {
    _showsHint = true;
    _isWrong = false;
    notifyListeners();
  }

  void _advance() {
    _isWrong = false;
    _showsHint = false;
    if (_index + 1 == steps.length) {
      _phase = LessonPhase.finished;
      notifyListeners();
      return;
    }
    _index++;
    notifyListeners();
    _replyIfNeeded();
  }

  void _replyIfNeeded() {
    if (_phase != LessonPhase.practice || isMyTurn) return;
    _reply = Timer(replyDelay, _advance);
  }

  @override
  void dispose() {
    _reply?.cancel();
    super.dispose();
  }
}
