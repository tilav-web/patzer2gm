# Patzer2GM

*Havaskordan grossmeystergacha.*

Tugagan Lichess va Chess.com o'yinlarini qurilmaning o'zida, Stockfish yordamida tahlil qiladigan ilova. Windows, Android va iOS.

| Papka | Vazifasi |
|---|---|
| `app/` | Flutter interfeysi |
| `packages/analysis_core/` | Lichess va Chess.com mijozlari, yurish bahosi, aniqlik foizi |
| `LICHESS_API.md` | Lichess API qo'llanmasi va arxitektura |

## Ishga tushirish

Flutter 3.50.4 kerak.

```powershell
.\tool\fetch_stockfish.ps1   # bir marta: Stockfish'ni yuklaydi
cd app
flutter run -d windows
```

## Saqlangan ma'lumot

Windows'da `%LOCALAPPDATA%\Patzer2GM`, telefonda ilovaning ichki papkasida:

- `profiles.json`: qo'shilgan profillar va ochiq profil
- `settings.json`: sozlamalar va o'yin oynasining joyi. Asosiy oyna joyi reestrda: `HKCU\Software\Patzer2GM`
- `users/<id>/`: shu profilning tahlillari (`analyses/`), ro'yxat uchun xulosalari (`summaries/`), mashqlari va statistikasi (`training/`), sevimlilari, PGN'dan qo'shilgan o'yinlari (`imported.json`), ustoz bilan tugamagan o'yini (`coach.json`) va oxirgi 30 ta tugagani (`coach_games.json`) va tugamagan tahlil navbati (`batch.json`). Profildan chiqilganda o'chadi.
- `engine/`: telefondagi kuchli dvijok tarmog'i (94 MB, foydalanuvchi so'rasa yuklanadi)

## Matnlar va tillar

Ilova uch tilda: o'zbek, rus va ingliz (`language.dart`). Barcha matnlar `app/lib/l10n/` da: ekranlarniki `strings.dart` (o'zbekcha), `strings_ru.dart`, `strings_en.dart`, yurishlar haqidagi gaplar `coach_strings_*.dart`. Yangi matn birdan uchala tilda yoziladi. Figtree'da kirill harflari yo'q, ular Onest shriftida chiqadi. `analysis_core` matn qaytarmaydi, faqat faktlarni beradi. Yangi til `implements Strings` va `extends CoachStrings` sinflari bilan qo'shiladi, yetishmagan matn kompilyatsiya xatosi bo'ladi.

## Shaxmat saytlari

Har sayt `SiteClient` dan meros oladi va o'yinni bitta `ChessGame` ko'rinishiga keltiradi, qolgan kod saytni bilmaydi. Chess.com profili `users/chess.com@<username>/` papkasida, Lichess'niki `users/<username>/` da.

## Dvijok navbati

Telefonda bir vaqtda bitta Stockfish ishlaydi. Ekranlar uni `services.engines.open()` bilan oladi, bir nechta o'yin tahlili (`batch_analysis.dart`) esa fonda ishlaydi va ekran dvijok so'raganda to'xtab turadi.

## Testlar

```bash
cd packages/analysis_core && dart test
cd app && flutter test
```

iOS versiyasi Mac talab qiladi, shuning uchun u GitHub Actions'da yig'iladi. Hozircha o'chirilgan: `.github/workflows/ci.yml`.
