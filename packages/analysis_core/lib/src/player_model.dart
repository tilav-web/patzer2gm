import 'dart:math' as math;

import 'package:dartchess/dartchess.dart';

import 'chess_game.dart';
import 'engine.dart';
import 'evaluation.dart';
import 'game_analyzer.dart';
import 'game_replay.dart';
import 'material.dart';
import 'mistake_stats.dart';
import 'move_appeal.dart';
import 'move_review.dart';

/// Bir o'yinchining o'yinlaridan olingan uslubi: debyutlari va kuchi.
///
/// Debyutda aynan o'zi o'ynagan yurishlar takrorlanadi. Undan keyin o'sha
/// kuchdagi odamga o'xshab o'ynaydi: o'yin o'rtasidagi shaxsiy didni
/// ochiq o'yinlardan ishonchli ajratib bo'lmadi.
class PlayerModel {
  PlayerModel({
    required this.username,
    required Iterable<ChessGame> games,
    this.skill = PlayerSkill.typical,
    String? rival,
  }) {
    for (final game in games) {
      if (!accepts(game)) continue;
      final List<GameStep> steps;
      try {
        steps = replayGame(game);
      } on FormatException {
        continue;
      }
      final side = game.sideOf(username);
      final weight = rival != null && isBetween(game, username, rival)
          ? _rivalWeight
          : 1;
      for (var i = 1; i < steps.length && i <= _treePlies; i++) {
        if (steps[i].mover != side) continue;
        final before = steps[i - 1].position;
        final moves = _tree[bookKey(before)] ??= {};
        final move = before.normalizeMove(steps[i].move!);
        moves[move] = (moves[move] ?? 0) + weight;
      }
    }
  }

  /// O'zaro o'yinda o'ynagani foydalanuvchiga qarshi yana o'ynashi ehtimoli
  /// ko'proq.
  static const _rivalWeight = 3;
  static const _treePlies = 40;

  final String username;
  final PlayerSkill skill;
  final _tree = <String, Map<Move, int>>{};

  /// Faqat oddiy shaxmat, oxirigacha o'ynalgani.
  static bool accepts(ChessGame game) =>
      game.variant == 'standard' &&
      game.initialFen == null &&
      game.isFinished &&
      game.wasPlayed &&
      game.moves.isNotEmpty;

  static bool isBetween(ChessGame game, String one, String other) {
    final names = {
      game.white.name?.toLowerCase(),
      game.black.name?.toLowerCase(),
    };
    return names.containsAll([one.toLowerCase(), other.toLowerCase()]);
  }

  /// Shu pozitsiyada o'zi qilgan yurishlar va necha marta qilgani.
  Map<Move, int> knownMoves(Position position) =>
      _tree[bookKey(position)] ?? const {};

  /// O'zi shu yerda qilgan yurishlardan bittasi, tez-tez qilgani ko'proq
  /// chiqadi. Bu pozitsiya o'yinlarida uchramagan bo'lsa `null`.
  Move? recall(Position position, math.Random random) {
    final moves = knownMoves(position);
    if (moves.isEmpty) return null;
    return _pick(moves.keys.toList(), [
      for (final count in moves.values) count.toDouble(),
    ], random);
  }

  /// Notanish pozitsiyada shu kuchdagi odam yuradigan yurish. [lines] imkon
  /// qadar hamma yurishning bahosi.
  Move? improvise(
    List<GameStep> steps,
    List<EngineLine> lines,
    math.Random random,
  ) {
    final options = MoveOptions.of(steps, lines);
    if (options.moves.isEmpty) return null;
    final position = steps.last.position;
    if (_isTechnical(position, lines.first) &&
        random.nextDouble() < _technique) {
      return options.moves.first;
    }
    final chances = skill.probabilities(options);
    for (final (i, move) in options.moves.indexed) {
      // Farzin o'rniga rux yoki ot: faqat eng yaxshi yurish bo'lsa.
      if (i > 0 &&
          move is NormalMove &&
          move.promotion != null &&
          move.promotion != Role.queen) {
        chances[i] = 0;
      }
    }
    return _pick(options.moves, chances, random);
  }

  /// Raqibda deyarli dona qolmagan, yutilgan o'yin: matgacha olib borish
  /// kerak. Bu yerda hamma yurish deyarli bir xil "yutuq" ko'rinadi, faqat
  /// yo'qotilgan foizga qarab yurilsa, o'yin hech qachon tugamaydi.
  static bool _isTechnical(Position position, EngineLine best) {
    final them = position.turn.opposite;
    final left = position.board
        .bySide(them)
        .squares
        .map((s) => position.board.roleAt(s)!)
        .where((role) => role != Role.pawn)
        .fold(0, (sum, role) => sum + pieceValue(role));
    return left <= 5 && winPercent(best.score, position.turn) >= 90;
  }

  /// Qolgan safar uslubdagidek yuriladi.
  static const _technique = 0.8;

  static Move _pick(List<Move> moves, List<double> weights, math.Random r) {
    var left = r.nextDouble() * weights.fold(0.0, (a, b) => a + b);
    for (final (i, weight) in weights.indexed) {
      left -= weight;
      if (left < 0) return moves[i];
    }
    return moves.last;
  }
}

/// Pozitsiyadagi yurishlar: ko'zga qanchalik tashlanadi va nechta foiz punkti
/// yo'qotadi.
class MoveOptions {
  const MoveOptions._(this.moves, this.appeal, this.lost);

  /// [steps] ning oxirgi pozitsiyasidagi yurishlar.
  factory MoveOptions.of(List<GameStep> steps, List<EngineLine> lines) {
    final GameStep(:position, move: opponentMove) = steps.last;
    final previous = steps.length > 1 ? steps[steps.length - 2] : null;
    final recaptures = previous != null && steps.last.isCaptureAfter(previous);
    final moves = <Move>[], appeal = <double>[], chances = <double>[];
    for (final line in lines) {
      final parsed = line.pv.isEmpty ? null : Move.parse(line.pv.first);
      if (parsed == null || !position.isLegal(parsed)) continue;
      final move = position.normalizeMove(parsed);
      moves.add(move);
      appeal.add(
        moveAppeal(
          position,
          move,
          opponentMove: opponentMove,
          recaptures: recaptures,
          ownMove: previous?.move,
        ),
      );
      chances.add(winPercent(line.score, position.turn));
    }
    final best = chances.fold(0.0, math.max);
    return MoveOptions._(moves, appeal, [for (final c in chances) best - c]);
  }

  final List<Move> moves;
  final List<double> appeal;
  final List<double> lost;
}

/// O'yinchining o'z o'yinidagi bitta tanlovi.
class StudiedMove {
  const StudiedMove({
    required this.options,
    required this.played,
    required this.phase,
    this.mistake,
  });

  /// Shuncha foiz punkti yo'qotilsa, jiddiy xato.
  static const mistakeLoss = 10.0;

  final MoveOptions options;

  /// [MoveOptions.moves] dagi o'rni.
  final int played;
  final GamePhase phase;

  /// Jiddiy xato bo'lsa, turi.
  final ReasonKind? mistake;

  double get lost => options.lost[played];

  /// O'rganishga yurishlarning o'zi kerak emas, faqat sonlari yoziladi.
  Map<String, Object?> toJson() => {
    'appeal': [for (final a in options.appeal) (a * 1000).round()],
    'lost': [for (final l in options.lost) (l * 100).round()],
    'played': played,
    'phase': phase.name,
    'mistake': ?mistake?.name,
  };

  /// [MoveOptions.moves] bo'sh qoladi. Buzilgan yozuv uchun `null`.
  static StudiedMove? tryParse(Object? json) {
    if (json case {
      'appeal': final List<dynamic> appeal,
      'lost': final List<dynamic> lost,
      'played': final int played,
      'phase': final String phase,
    }) {
      final found = GamePhase.values.asNameMap()[phase];
      if (found == null ||
          appeal.length != lost.length ||
          played < 0 ||
          played >= lost.length ||
          !appeal.every((a) => a is int) ||
          !lost.every((l) => l is int)) {
        return null;
      }
      return StudiedMove(
        options: MoveOptions._(
          const [],
          [for (final a in appeal) (a as int) / 1000],
          [for (final l in lost) (l as int) / 100],
        ),
        played: played,
        phase: found,
        mistake: ReasonKind.values.asNameMap()[json['mistake']],
      );
    }
    return null;
  }
}

/// Yarmida qolgan [SkillStudy]: keyingi safar shu joyidan davom etadi.
class SavedStudy {
  const SavedStudy({
    required this.studyId,
    required this.next,
    required this.moves,
  });

  /// [SkillStudy.id]. Mos kelmasa, bu boshqa yurishlar haqida.
  final String studyId;

  /// Navbatdagi yurish.
  final int next;
  final List<StudiedMove> moves;

  Map<String, Object?> toJson() => {
    'study': studyId,
    'next': next,
    'moves': [for (final move in moves) move.toJson()],
  };

  /// Buzilgan yozuv uchun `null`.
  static SavedStudy? tryParse(Object? json) {
    if (json case {
      'study': final String studyId,
      'next': final int next,
      'moves': final List<dynamic> list,
    }) {
      final moves = [for (final move in list) ?StudiedMove.tryParse(move)];
      if (moves.length != list.length || moves.length > next) return null;
      return SavedStudy(studyId: studyId, next: next, moves: moves);
    }
    return null;
  }
}

/// O'yinchi qanchalik kuchli va qayerda adashadi.
class PlayerSkill {
  const PlayerSkill._(
    this._strength, {
    this.samples = 0,
    this.phases = const {},
    this.kinds = const {},
  });

  /// [moves] dan o'rganadi: qancha yo'qotadigan yurishni qanchalik tez-tez
  /// tanlagan.
  factory PlayerSkill.learn(List<StudiedMove> moves) {
    final phases = <GamePhase, ({int moves, int mistakes})>{};
    final kinds = <ReasonKind, int>{};
    for (final move in moves) {
      final old = phases[move.phase] ?? (moves: 0, mistakes: 0);
      final isMistake = move.lost >= StudiedMove.mistakeLoss;
      phases[move.phase] = (
        moves: old.moves + 1,
        mistakes: old.mistakes + (isMistake ? 1 : 0),
      );
      if (move.mistake case final kind?) kinds[kind] = (kinds[kind] ?? 0) + 1;
    }
    return PlayerSkill._(
      moves.isEmpty ? typical._strength : _fit(moves),
      samples: moves.length,
      phases: phases,
      kinds: kinds,
    );
  }

  /// Hali o'rganilmagan o'yinchi uchun: havaskor klub darajasi.
  static const typical = PlayerSkill._([-0.05, -2.0, 0.2]);

  /// Yo'qotilgan foizning [_lossTraits] uchun vaznlar.
  final List<double> _strength;

  /// Nechta yurishdan o'rganilgan.
  final int samples;
  final Map<GamePhase, ({int moves, int mistakes})> phases;
  final Map<ReasonKind, int> kinds;

  static List<double> _lossTraits(double lost) => [
    lost / 10,
    math.sqrt(lost) / 3,
    lost < 1 ? 1 : 0,
  ];

  /// Har yurishni tanlash ehtimoli.
  List<double> probabilities(MoveOptions options) => _softmax(options.appeal, [
    for (final lost in options.lost) _lossTraits(lost),
  ], _strength);

  static List<double> _softmax(
    List<double> appeal,
    List<List<double>> traits,
    List<double> strength,
  ) {
    final scores = [
      for (final (i, t) in traits.indexed)
        appeal[i] +
            t[0] * strength[0] +
            t[1] * strength[1] +
            t[2] * strength[2],
    ];
    final top = scores.fold(double.negativeInfinity, math.max);
    final weights = [for (final score in scores) math.exp(score - top)];
    final sum = weights.fold(0.0, (a, b) => a + b);
    return [for (final weight in weights) weight / sum];
  }

  /// Haqiqiy tanlovlarga eng mos [_strength]: Adam usuli.
  static List<double> _fit(List<StudiedMove> moves) {
    const rounds = 400, rate = 0.03, pull = 0.002;
    final traits = [
      for (final move in moves)
        [for (final lost in move.options.lost) _lossTraits(lost)],
    ];
    final start = typical._strength;
    final strength = [...start];
    final mean = [0.0, 0.0, 0.0], square = [0.0, 0.0, 0.0];
    for (var round = 1; round <= rounds; round++) {
      final slope = [0.0, 0.0, 0.0];
      for (final (i, move) in moves.indexed) {
        final chances = _softmax(move.options.appeal, traits[i], strength);
        for (final (j, chance) in chances.indexed) {
          final miss = (j == move.played ? 1 : 0) - chance;
          for (var k = 0; k < 3; k++) {
            slope[k] += miss * traits[i][j][k];
          }
        }
      }
      for (var k = 0; k < 3; k++) {
        final g = slope[k] / moves.length - pull * (strength[k] - start[k]);
        mean[k] = 0.9 * mean[k] + 0.1 * g;
        square[k] = 0.99 * square[k] + 0.01 * g * g;
        strength[k] +=
            rate *
            (mean[k] / (1 - math.pow(0.9, round))) /
            (math.sqrt(square[k] / (1 - math.pow(0.99, round))) + 1e-8);
      }
    }
    return strength;
  }

  Map<String, Object?> toJson() => {
    'strength': _strength,
    'samples': samples,
    'phases': {
      for (final MapEntry(:key, :value) in phases.entries)
        key.name: [value.moves, value.mistakes],
    },
    'kinds': {
      for (final MapEntry(:key, :value) in kinds.entries) key.name: value,
    },
  };

  /// Buzilgan yozuv uchun `null`.
  static PlayerSkill? tryParse(Object? json) {
    if (json case {
      'strength': [final num a, final num b, final num c],
      'samples': final int samples,
      'phases': final Map<String, dynamic> phases,
      'kinds': final Map<String, dynamic> kinds,
    }) {
      return PlayerSkill._(
        [a.toDouble(), b.toDouble(), c.toDouble()],
        samples: samples,
        phases: {
          for (final phase in GamePhase.values)
            if (phases[phase.name] case [final int moves, final int mistakes])
              phase: (moves: moves, mistakes: mistakes),
        },
        kinds: {
          for (final kind in ReasonKind.values)
            if (kinds[kind.name] case final int count) kind: count,
        },
      );
    }
    return null;
  }
}

/// O'yinlaridan kuchini o'rganish uchun olinadigan yurishlar.
class SkillStudy {
  SkillStudy({
    required String username,
    required Iterable<ChessGame> games,
    int size = targetMoves,
    int seed = 1,
  }) {
    for (final game in games) {
      if (!PlayerModel.accepts(game)) continue;
      final List<GameStep> steps;
      try {
        steps = replayGame(game);
      } on FormatException {
        continue;
      }
      final side = game.sideOf(username);
      for (var i = _firstPly; i < steps.length; i++) {
        if (steps[i].mover == side && _hasChoice(steps[i - 1].position)) {
          _samples.add((game: game.id, steps: steps, ply: i));
        }
      }
    }
    _samples.shuffle(math.Random(seed));
    if (_samples.length > size) _samples.length = size;
  }

  /// 1000 tasi ham natijani deyarli o'zgartirmaydi.
  static const targetMoves = 600;

  /// Bundan kamidan xulosa chiqarish erta.
  static const reliableMoves = 200;

  /// Birinchi yurishlar yoddan qilinadi, kuchni bildirmaydi.
  static const _firstPly = 13;

  /// Hamma yurishni so'rash uchun: qonuniy yurish odatda bundan kam.
  static const allMoves = 80;

  final _samples = <({String game, List<GameStep> steps, int ply})>[];

  int get length => _samples.length;

  /// Tanlangan yurishlar belgisi: o'yinlari o'zgarsa, bu ham o'zgaradi.
  /// `hashCode` ilova qayta ochilganda boshqa bo'lishi mumkin.
  late final String id = () {
    var hash = 0;
    for (final (:game, steps: _, :ply) in _samples) {
      for (final unit in '$game/$ply;'.codeUnits) {
        hash = (hash * 31 + unit) & 0xffffffff;
      }
    }
    return '$length-$hash';
  }();

  static bool _hasChoice(Position position) =>
      position.legalMoves.values.fold(0, (sum, s) => sum + s.size) >= 4;

  /// [index] dagi yurishni dvijok bilan ko'radi. Baholab bo'lmasa `null`.
  Future<StudiedMove?> examine(
    int index,
    ChessEngine engine,
    Duration moveTime,
  ) async {
    final (game: _, :steps, :ply) = _samples[index];
    final before = steps[ply - 1].position;
    final lines = await engine.analyse(
      initialFen: before.fen,
      moves: const [],
      turn: before.turn,
      moveTime: moveTime,
      multiPv: allMoves,
    );
    final options = MoveOptions.of(steps.sublist(0, ply), lines);
    final played = options.moves.indexOf(
      before.normalizeMove(steps[ply].move!),
    );
    if (played < 0) return null;
    ReasonKind? kind;
    if (options.lost[played] >= StudiedMove.mistakeLoss) {
      final now = steps[ply].position;
      final after =
          finalLines(now) ??
          await engine.analyse(
            initialFen: now.fen,
            moves: const [],
            turn: now.turn,
            moveTime: moveTime,
          );
      kind = reviewMove(
        previous: steps[ply - 1],
        current: steps[ply],
        before: lines,
        after: after,
      ).reason?.kind;
    }
    return StudiedMove(
      options: options,
      played: played,
      phase: GamePhase.of(before),
      mistake: kind,
    );
  }
}
