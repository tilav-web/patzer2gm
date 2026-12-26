import 'package:dartchess/dartchess.dart' show Side;

import 'move_review.dart';

/// Bir tomonning o'yindagi natijasi.
class SideSummary {
  const SideSummary({required this.accuracy, required this.counts});

  factory SideSummary.fromJson(Map<String, dynamic> json) => SideSummary(
    accuracy: (json['accuracy'] as num?)?.toDouble(),
    counts: {
      for (final MapEntry(:key, :value)
          in (json['counts'] as Map<String, dynamic>).entries)
        ?MoveGlyph.values.asNameMap()[key]: value as int,
    },
  );

  /// Tomon birorta ham yurmagan bo'lsa `null`.
  final double? accuracy;

  /// Uchramagan belgilar yozilmaydi.
  final Map<MoveGlyph, int> counts;

  int count(MoveGlyph glyph) => counts[glyph] ?? 0;

  Map<String, Object?> toJson() => {
    'accuracy': accuracy,
    'counts': {for (final e in counts.entries) e.key.name: e.value},
  };
}

/// To'liq ko'rilgan o'yin xulosasi, o'yinlar ro'yxati uchun.
class GameSummary {
  const GameSummary({required this.white, required this.black});

  factory GameSummary.fromJson(Map<String, dynamic> json) => GameSummary(
    white: SideSummary.fromJson(json['white'] as Map<String, dynamic>),
    black: SideSummary.fromJson(json['black'] as Map<String, dynamic>),
  );

  final SideSummary white;
  final SideSummary black;

  SideSummary of(Side side) => side == Side.white ? white : black;

  Map<String, Object?> toJson() => {
    'white': white.toJson(),
    'black': black.toJson(),
  };
}
