import 'dart:convert';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/services.dart';

import 'app_store.dart';

/// Oddiy tahlil: avval butun o'yin tez ko'riladi, keyin baholar
/// aniqlashtiriladi.
enum AnalysisLevel {
  fast(Duration(milliseconds: 200)),
  normal(Duration(milliseconds: 500)),
  thorough(Duration(seconds: 1));

  const AnalysisLevel(this._second);

  static const _first = Duration(milliseconds: 100);

  final Duration _second;

  /// Har bosqichda bitta pozitsiyaga ketadigan vaqt.
  List<Duration> get stages => [_first, _second];

  Duration timeOf(int positions) => (_first + _second) * positions;

  /// Tahlilga qolgan vaqt. Boshqa darajada tugagan tahlil ham tayyor: daraja
  /// almashsa, eski o'yinlar qaytadan hisoblanmaydi.
  Duration remaining(GameAnalyzer analyzer) =>
      analyzer.remaining(fast._second) == 0
      ? Duration.zero
      : stages.fold(
          Duration.zero,
          (sum, stage) => sum + stage * analyzer.remaining(stage),
        );
}

/// Uzoq tahlil paytida ilova yopilsa, ko'pi bilan shuncha ish yo'qoladi.
const analysisSaveInterval = Duration(seconds: 10);

/// Zaryad shundan kam bo'lsa, tahlil o'zi boshlanmaydi va davom etmaydi.
const criticalBattery = 5;

/// Bir necha daqiqalik tahlil uchun, shuning uchun ertaroq.
const lowBattery = 15;

/// Nazariyadagi pozitsiyalar kaliti.
Future<Set<String>> loadOpeningBook() async => {
  for (final line in await _bookLines()) line.split('\t').first,
};

/// Nomli pozitsiyalar: kaliti va debyut nomi.
Future<Map<String, String>> loadOpeningNames() async => {
  for (final line in await _bookLines())
    if (line.split('\t') case [final key, final name]) key: name,
};

Future<List<String>> _bookLines() async {
  final data = await rootBundle.load('assets/opening_book.txt');
  final text = utf8.decode(Uint8List.sublistView(data));
  return const LineSplitter().convert(text);
}

/// Tahlilni, to'liq bo'lsa mashqlari va statistikasi bilan birga saqlaydi.
Future<void> saveGame(
  AppStore store, {
  required ChessGame game,
  required Side side,
  required GameAnalyzer analyzer,
}) async {
  // Saqlash paytida tahlil davom etishi mumkin: holat hozir olinadi.
  final json = analyzer.toJson();
  final analysis = analyzer.current;
  final user = store.user;
  await saveMistakes(
    store,
    game: game,
    side: side,
    steps: analyzer.steps,
    analysis: analysis,
  );
  // Shu orada boshqa profil ochilgan bo'lishi mumkin.
  if (store.user != user) return;
  await store.saveAnalysis(game.id, json, analysis.summary);
}

/// Foydalanuvchi xatolari: mashq va statistika uchun.
Future<void> saveMistakes(
  AppStore store, {
  required ChessGame game,
  required Side side,
  required List<GameStep> steps,
  required GameAnalysis analysis,
}) async {
  // Ustoz bilan o'yinda mashqlar tanbehlardan yasalgan, qaytarilgan
  // yurishlarniki ham bor. Statistikaga esa u kirmaydi.
  if (ChessGame.isCoachId(game.id)) return;
  final summary = analysis.summary;
  if (summary == null) return;
  await store.saveExercises(
    game.id,
    findExercises(game: game, side: side, steps: steps, analysis: analysis),
    played: PlayedGame.of(
      game: game,
      side: side,
      steps: steps,
      summary: summary,
    ),
  );
}
