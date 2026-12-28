import 'dart:async';

import 'package:dartchess/dartchess.dart';
import 'package:flutter/foundation.dart';

import '../remote/telemetry.dart';
import 'puzzle.dart';
import 'puzzle_store.dart';

enum PuzzlePhase {
  /// Raqib yuryapti: boshqotirma shundan boshlanadi.
  opponent,
  solving,
  wrong,

  /// Javob doskada o'ynab ko'rsatilyapti.
  showing,
  solved,
}

/// Boshqotirmalarni ketma-ket yechish.
class PuzzleController extends ChangeNotifier {
  PuzzleController(
    this.puzzles, {
    required this.store,
    required this.telemetry,
    this.day,
  }) {
    _open();
  }

  static const moveDelay = Duration(milliseconds: 800);

  final List<Puzzle> puzzles;
  final PuzzleStore store;
  final Telemetry telemetry;

  /// Kun boshqotirmasi bo'lsa, qaysi kunniki.
  final DateTime? day;

  int _index = 0;
  int _step = 0;
  PuzzlePhase _phase = PuzzlePhase.opponent;

  /// Oxirgi to'g'ri yoki xato yurish. Raqib javob bergach `null`.
  Move? _guess;
  bool _hint = false;
  bool _helped = false;
  bool _revealed = false;
  Timer? _timer;

  Puzzle get puzzle => puzzles[_index];
  bool get isLast => _index + 1 == puzzles.length;
  PuzzlePhase get phase => _phase;

  /// Yechimning nechanchi yurishi topilyapti, 0 dan boshlab.
  int get step => _step;
  bool get showsHint => _hint && _phase == PuzzlePhase.solving;

  /// Javobni foydalanuvchi topmadi, unga ko'rsatildi.
  bool get isRevealed => _revealed;
  Move? get guess => _guess;
  Position get position => puzzle.positionAt(_step);

  /// Doskadagi holat va unga olib kelgan yurish.
  (Position, Move?) get board {
    if (_guess case final guess?) return (position.playUnchecked(guess), guess);
    if (_step > 0 || _phase != PuzzlePhase.opponent) {
      return (position, puzzle.previousAt(_step));
    }
    return (puzzle.start, null);
  }

  void _open() {
    _step = 0;
    _guess = null;
    _hint = _helped = _revealed = false;
    _phase = PuzzlePhase.opponent;
    _timer?.cancel();
    _timer = Timer(moveDelay, () {
      _phase = PuzzlePhase.solving;
      notifyListeners();
    });
  }

  void play(Move move) {
    if (_phase != PuzzlePhase.solving) return;
    final guess = _guess = position.normalizeMove(move);
    // Mat qo'yadigan boshqa yurish ham to'g'ri.
    if (guess == puzzle.moveAt(_step) ||
        position.playUnchecked(guess).isCheckmate) {
      _advance();
    } else {
      _helped = true;
      _phase = PuzzlePhase.wrong;
    }
    notifyListeners();
  }

  /// To'g'ri yurish doskada turibdi: raqib javob beradi yoki hammasi topildi.
  void _advance() {
    if (_step + 1 == puzzle.steps || board.$1.isGameOver) {
      _finish();
      return;
    }
    if (!_revealed) _phase = PuzzlePhase.opponent;
    _timer = Timer(moveDelay, () {
      _step++;
      _guess = null;
      _hint = false;
      if (_revealed) {
        _timer = Timer(moveDelay, _showMove);
      } else {
        _phase = PuzzlePhase.solving;
      }
      notifyListeners();
    });
  }

  void _showMove() {
    _guess = puzzle.moveAt(_step);
    _advance();
    notifyListeners();
  }

  void _finish() {
    _phase = PuzzlePhase.solved;
    if (day case final day?) store.markDailySolved(day);
    // Javobi ko'rsatilgani keyingi safar yana chiqadi.
    if (_revealed) return;
    store.markSolved(puzzle);
    telemetry.add(
      TelemetryEvent.exerciseSolved,
      detail:
          '${day == null ? 'puzzle' : 'daily'}${_helped ? 'Helped' : 'Clean'}',
    );
  }

  void retry() {
    if (_phase != PuzzlePhase.wrong) return;
    _guess = null;
    _phase = PuzzlePhase.solving;
    notifyListeners();
  }

  void showHint() {
    if (_phase != PuzzlePhase.solving) return;
    _hint = _helped = true;
    notifyListeners();
  }

  void reveal() {
    if (_phase != PuzzlePhase.solving && _phase != PuzzlePhase.wrong) return;
    _revealed = true;
    _phase = PuzzlePhase.showing;
    _showMove();
  }

  void next() {
    if (_phase != PuzzlePhase.solved || isLast) return;
    _index++;
    _open();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
