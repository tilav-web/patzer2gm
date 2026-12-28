import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'app_store.dart';
import 'endgames/endgame_lessons.dart';
import 'engine_factory.dart';
import 'game_analysis.dart';
import 'l10n/language.dart';
import 'openings/opening_lessons.dart';
import 'theme.dart';

/// Foydalanuvchi tanlovlari, barcha profillar uchun bitta.
class AppSettings extends ChangeNotifier {
  AppSettings(this._storage, {this.deviceLanguage = AppLanguage.uz});

  static const _name = 'settings';

  final TextStorage _storage;

  /// Til tanlanmaguncha shu ishlatiladi.
  final AppLanguage deviceLanguage;

  /// Notanish qiymatlar ham saqlanib qoladi: ularni boshqa versiya yozgan
  /// bo'lishi mumkin.
  Map<String, Object?> _values = {};

  Future<void> load() async {
    try {
      final text = await _storage.read(_name);
      if (text == null) return;
      if (jsonDecode(text) case final Map<String, dynamic> json) {
        _values = json;
        notifyListeners();
      }
    } on FileSystemException {
      // Odatdagi sozlamalar qoladi.
    } on FormatException {
      // Buzilgan fayl keyingi o'zgarishda qayta yoziladi.
    }
  }

  AppLanguage get language =>
      _choice('language', AppLanguage.values) ?? deviceLanguage;
  set language(AppLanguage value) => _set('language', value.name);

  ThemeMode get themeMode =>
      _choice('theme', ThemeMode.values) ?? ThemeMode.system;
  set themeMode(ThemeMode value) => _set('theme', value.name);

  BoardTheme get board =>
      _choice('board', BoardTheme.values) ?? BoardTheme.pine;
  set board(BoardTheme value) => _set('board', value.name);

  AnalysisLevel get analysisLevel =>
      _choice('analysisLevel', AnalysisLevel.values) ?? AnalysisLevel.normal;
  set analysisLevel(AnalysisLevel value) => _set('analysisLevel', value.name);

  /// O'yin ochilganda tahlil o'zi boshlanadi.
  bool get autoAnalyse => _values['autoAnalyse'] != false;
  set autoAnalyse(bool value) => _set('autoAnalyse', value);

  /// Ustoz bilan o'yinda doska kim nazorat qilishiga qarab bo'yaladi.
  bool get showTerritory => _values['showTerritory'] == true;
  set showTerritory(bool value) => _set('showTerritory', value);

  /// Faqat kompyuterda.
  EnginePower get enginePower =>
      _choice('enginePower', EnginePower.values) ?? EnginePower.normal;
  set enginePower(EnginePower value) => _set('enginePower', value.name);

  /// Kuchli dvijok taklifiga "kerak emas" deyilgan.
  bool get strongOfferDeclined => _values['strongOfferDeclined'] == true;
  void declineStrongOffer() => _set('strongOfferDeclined', true);

  /// "Yangi versiya bor" xabari yopilgan versiya.
  int? get updateDismissed => switch (_values['updateDismissed']) {
    final int value => value,
    _ => null,
  };
  set updateDismissed(int? value) => _set('updateDismissed', value);

  /// Mashqi oxirigacha bajarilgan debyutlar.
  Set<OpeningLesson> get learnedOpenings =>
      _learned('learnedOpenings', OpeningLesson.values);
  void addLearnedOpening(OpeningLesson lesson) =>
      _addLearned('learnedOpenings', lesson);

  /// Mashqida maqsadga erishilgan endshpillar.
  Set<EndgameLesson> get learnedEndgames =>
      _learned('learnedEndgames', EndgameLesson.values);
  void addLearnedEndgame(EndgameLesson lesson) =>
      _addLearned('learnedEndgames', lesson);

  Set<T> _learned<T extends Enum>(String key, List<T> values) {
    final names = _values[key];
    return {
      for (final lesson in values)
        if (names is List && names.contains(lesson.name)) lesson,
    };
  }

  void _addLearned(String key, Enum lesson) {
    final names = _values[key];
    if (names is List && names.contains(lesson.name)) return;
    _set(key, [if (names is List) ...names, lesson.name]);
  }

  /// Oxirgi o'yin oynasining joyi. Ko'rinishga ta'siri yo'q, shuning uchun
  /// hech kimga xabar berilmaydi.
  String? get gameWindow => switch (_values['gameWindow']) {
    final String value => value,
    _ => null,
  };
  set gameWindow(String? value) {
    if (gameWindow == value) return;
    _values['gameWindow'] = value;
    _save();
  }

  /// Faqat Windows'da: serverga beriladigan tasodifiy belgi.
  String? get newsDevice => switch (_values['newsDevice']) {
    final String value => value,
    _ => null,
  };
  set newsDevice(String? value) {
    _values['newsDevice'] = value;
    _save();
  }

  /// Faqat Windows'da: xabar berilgan oxirgi yangilik.
  int? get newsSeen => switch (_values['newsSeen']) {
    final int value => value,
    _ => null,
  };
  set newsSeen(int? value) {
    if (newsSeen == value) return;
    _values['newsSeen'] = value;
    _save();
  }

  T? _choice<T extends Enum>(String key, List<T> values) =>
      values.asNameMap()[_values[key]];

  void _set(String key, Object? value) {
    if (_values[key] == value) return;
    _values[key] = value;
    notifyListeners();
    _save();
  }

  /// Saqlab bo'lmasa, tanlov ilova yopilguncha amal qiladi.
  Future<void> _save() async {
    try {
      await _storage.write(_name, jsonEncode(_values));
    } on FileSystemException catch (e) {
      debugPrint("Sozlamani saqlab bo'lmadi: $e");
    }
  }
}
