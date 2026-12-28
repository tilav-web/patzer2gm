import 'dart:convert';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart';

import '../l10n/local_text.dart';

/// Nomlari Lichess'niki. Serverdagi jufti: server/src/puzzles.rs.
enum PuzzleTheme {
  mateIn1,
  mateIn2,
  mateIn3,
  backRankMate,
  hangingPiece,
  fork,
  pin,
  skewer,
  discoveredAttack,
  deflection,
  trappedPiece,
  promotion,
  sacrifice,
}

enum PuzzleLevel {
  easy,
  medium,
  hard;

  static PuzzleLevel of(int rating) => rating < 1100
      ? easy
      : rating < 1600
      ? medium
      : hard;
}

/// Lichess'ning ochiq bazasidagi boshqotirma.
class Puzzle {
  Puzzle.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      fen = json['fen'] as String,
      _uci = json['moves'] as String,
      rating = json['rating'] as int,
      themes = {
        // Yangi serverdagi notanish mavzu tashlab ketiladi.
        for (final name in json['themes'] as List<dynamic>)
          ?PuzzleTheme.values.asNameMap()[name],
      },
      hint = _text(json['hint']),
      why = _text(json['why']);

  static LocalText? _text(Object? json) =>
      json == null ? null : LocalText.fromJson(json as Map<String, dynamic>);

  /// [text]: `assets/content/puzzles.json` yoki serverdan kelgan nusxasi.
  /// Yurishlar bu yerda tekshirilmaydi, uni server chop etishdan oldin qiladi.
  static List<Puzzle> parseAll(String text) {
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      return [
        for (final item in json['puzzles'] as List<dynamic>)
          Puzzle.fromJson(item as Map<String, dynamic>),
      ];
    } on TypeError catch (e) {
      throw FormatException('Boshqotirmalar buzilgan: $e');
    }
  }

  final String id;

  /// Raqibning birinchi yurishidan oldingi holat.
  final String fen;
  final String _uci;
  final int rating;
  final Set<PuzzleTheme> themes;

  /// Admin yozgan matnlar. Bo'lmasa, ilova o'zi izohlaydi.
  final LocalText? hint;
  final LocalText? why;

  PuzzleLevel get level => PuzzleLevel.of(rating);

  /// Raqib, foydalanuvchi, raqib... Ochilgandagina hisoblanadi.
  late final List<Move> _moves = () {
    final moves = <Move>[];
    Position position = Chess.fromSetup(Setup.parseFen(fen));
    for (final uci in _uci.split(' ')) {
      final move = position.normalizeMove(Move.parse(uci)!);
      moves.add(move);
      position = position.playUnchecked(move);
    }
    return moves;
  }();

  late final List<Position> _positions = [Chess.fromSetup(Setup.parseFen(fen))];

  Position _after(int moves) {
    while (_positions.length <= moves) {
      _positions.add(
        _positions.last.playUnchecked(_moves[_positions.length - 1]),
      );
    }
    return _positions[moves];
  }

  /// Boshlang'ich holat, hali raqib yurmagan.
  Position get start => _after(0);

  /// Foydalanuvchi shu rangda.
  Side get side => start.turn.opposite;

  /// Foydalanuvchi nechta yurish topadi.
  int get steps => _moves.length ~/ 2;

  /// [step]-yurishi oldidagi holat, 0 dan boshlab.
  Position positionAt(int step) => _after(2 * step + 1);
  Move moveAt(int step) => _moves[2 * step + 1];

  /// Shu holatga olib kelgan raqib yurishi.
  Move previousAt(int step) => _moves[2 * step];

  /// Birinchi yurishning maqsadi.
  late final List<MoveIdea> ideas = findIdeas(positionAt(0), moveAt(0));
}
