import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'app_store.dart';
import 'theme.dart';

/// Foydalanuvchi tanlovlari, barcha profillar uchun bitta.
class AppSettings extends ChangeNotifier {
  AppSettings(this._storage);

  static const _name = 'settings';

  final TextStorage _storage;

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

  ThemeMode get themeMode =>
      _choice('theme', ThemeMode.values) ?? ThemeMode.system;
  set themeMode(ThemeMode value) => _set('theme', value.name);

  BoardTheme get board =>
      _choice('board', BoardTheme.values) ?? BoardTheme.pine;
  set board(BoardTheme value) => _set('board', value.name);

  /// Kuchli dvijok taklifiga "kerak emas" deyilgan.
  bool get strongOfferDeclined => _values['strongOfferDeclined'] == true;
  void declineStrongOffer() => _set('strongOfferDeclined', true);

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
