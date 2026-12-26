import 'dart:ui' show Locale;

import 'strings.dart';
import 'strings_en.dart';
import 'strings_ru.dart';

/// Ilova tillari. Nomi har doim o'z tilida yoziladi: adashib boshqa tilni
/// tanlagan odam ham o'zinikini topa oladi.
enum AppLanguage {
  uz("O'zbekcha", Strings()),
  ru('Русский', RuStrings()),
  en('English', EnStrings());

  const AppLanguage(this.title, this.strings);

  /// Qurilma tili bu yerda bo'lmasa, o'zbekcha.
  factory AppLanguage.of(Locale device) =>
      values.asNameMap()[device.languageCode] ?? uz;

  final String title;
  final Strings strings;
}
