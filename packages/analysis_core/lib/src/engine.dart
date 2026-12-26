import 'package:dartchess/dartchess.dart' show Side;

import 'evaluation.dart';

/// Shaxmat dvijogi. Windows'da `stockfish.exe`, telefonda `multistockfish`
/// ustiga quriladi.
abstract interface class ChessEngine {
  /// [initialFen] dan [moves] (UCI) o'ynalgandan keyingi pozitsiyani hisoblaydi.
  ///
  /// Rokirovka "shoh ruxni oladi" ko'rinishida yoziladi (`e1h1`). [turn] shu
  /// pozitsiyada yuradigan tomon. Natija eng yaxshi variantdan boshlanadi.
  Future<List<EngineLine>> analyse({
    required String initialFen,
    required List<String> moves,
    required Side turn,
    required Duration moveTime,
    int multiPv = 2,
  });

  /// Ketayotgan [analyse] ni vaqtidan oldin tugatadi: u shu paytgacha topgan
  /// natijasini qaytaradi. Dvijok bo'sh bo'lsa hech narsa qilmaydi.
  void stop();

  Future<void> dispose();
}

class EngineLine {
  const EngineLine({
    required this.score,
    required this.depth,
    required this.pv,
  });

  /// Oqlar nuqtayi nazaridan.
  final Score score;
  final int depth;

  /// UCI yozuvidagi davomi, birinchisi tavsiya etilgan yurish.
  final List<String> pv;

  /// Yurish bahosi bundan uzoqroq variantga qaramaydi.
  static const _savedPlies = 10;

  Map<String, Object?> toJson() => {
    'cp': ?score.cp,
    'mate': ?score.mate,
    'depth': depth,
    'pv': pv.take(_savedPlies).join(' '),
  };

  /// Buzilgan yozuv uchun `null`.
  static EngineLine? tryParse(Object? json) {
    if (json case {'depth': final int depth, 'pv': final String pv}) {
      final score = switch (json) {
        {'cp': final int cp} => Score.cp(cp),
        {'mate': final int mate} when mate != 0 => Score.mate(mate),
        _ => null,
      };
      if (score == null) return null;
      return EngineLine(
        score: score,
        depth: depth,
        pv: pv.isEmpty ? const [] : pv.split(' '),
      );
    }
    return null;
  }
}

class EngineException implements Exception {
  const EngineException(this.message);

  final String message;

  @override
  String toString() => 'EngineException: $message';
}
