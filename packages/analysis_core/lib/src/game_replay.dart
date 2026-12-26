import 'package:dartchess/dartchess.dart';

import 'lichess_game.dart';

/// O'yindagi bitta pozitsiya va unga olib kelgan yurish.
class GameStep {
  const GameStep({
    required this.position,
    this.move,
    this.san,
    this.mover,
    this.clock,
  });

  final Position position;

  /// Boshlang'ich pozitsiyada quyidagilar `null`.
  final Move? move;
  final String? san;
  final Side? mover;

  /// Yurgan tomonda qolgan vaqt.
  final Duration? clock;

  /// Shu yurishda [previous] pozitsiyadagi raqib donasi olinganmi.
  bool isCaptureAfter(GameStep previous) =>
      previous.position.board.sideAt(move!.to) == mover!.opposite;
}

/// O'yinning barcha pozitsiyalari: boshlang'ich va har bir yurishdan keyingi.
///
/// O'qib bo'lmaydigan yurish uchrasa, [FormatException] tashlaydi.
List<GameStep> replayGame(LichessGame game) {
  final rule = Rule.values.firstWhere(
    (r) => r.name.toLowerCase() == game.variant.toLowerCase(),
    orElse: () => Rule.chess,
  );
  final fen = game.initialFen;
  var position = fen == null
      ? Position.initialPosition(rule)
      : Position.setupPosition(rule, Setup.parseFen(fen));

  final steps = [GameStep(position: position)];
  for (final (i, san) in game.moves.indexed) {
    final move = position.parseSan(san);
    if (move == null) {
      throw FormatException("Yurishni o'qib bo'lmadi", san, i);
    }
    final mover = position.turn;
    position = position.playUnchecked(move);
    steps.add(
      GameStep(
        position: position,
        move: move,
        san: san,
        mover: mover,
        clock: i < game.clocks.length ? game.clocks[i] : null,
      ),
    );
  }
  return steps;
}
