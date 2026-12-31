import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Ilovaning ochiq manba kodi. GPL-3.0 uni foydalanuvchiga berishni talab
/// qiladi.
final sourceCode = Uri.https('github.com', '/tilav-web/patzer2gm');

/// Shriftlar litsenziyasini "Litsenziyalar" sahifasiga qo'shadi. Paketlarniki
/// va ilovaning o'ziniki (`app/LICENSE`) u yerga Flutter yig'ishida tushadi.
void registerFontLicenses() => LicenseRegistry.addLicense(() async* {
  for (final (font, file) in const [
    ('Figtree', 'OFL.txt'),
    ('Onest', 'Onest-OFL.txt'),
  ]) {
    final text = await rootBundle.loadString('assets/fonts/$file');
    yield LicenseEntryWithLineBreaks([font], text);
  }
});
