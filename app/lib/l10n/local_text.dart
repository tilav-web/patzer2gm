import 'language.dart';
import 'strings.dart';

/// Serverdan keladigan yozuv: ilovaning hamma tilida bor.
class LocalText {
  const LocalText(this._texts);

  LocalText.fromJson(Map<String, dynamic> json)
    : this({
        for (final language in AppLanguage.values)
          language: json[language.name] as String,
      });

  final Map<AppLanguage, String> _texts;

  String of(Strings strings) => _texts[strings.language]!;
}
