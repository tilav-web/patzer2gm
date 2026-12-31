# Patzer2GM

*Havaskordan grossmeystergacha.*

Tugagan Lichess va Chess.com o'yinlarini qurilmaning o'zida, Stockfish yordamida tahlil qiladigan ilova. Windows, Android va iOS.

| Papka | Vazifasi |
|---|---|
| `app/` | Flutter interfeysi |
| `packages/analysis_core/` | Lichess va Chess.com mijozlari, yurish bahosi, aniqlik foizi |
| `server/` | Rust server: qurilmalar tokeni, postlar, bildirishnomalar |
| `admin/` | Admin panel (React, Vite, shadcn) |
| `site/` | Foydalanuvchilar uchun sayt (oddiy HTML, yig'ish kerak emas) |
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

## Darslar

Yurishlari va uch tildagi matnlari `app/assets/content/lessons.json` da. Panelning "Darslar" bo'limida chop etilgan nashr shu faylning o'rniga o'tadi (`app/lib/remote/lesson_store.dart`), yuklanmasa yoki buzuq bo'lsa, oldingisi qoladi. Server bazasi birinchi ishga tushganda shu fayldan to'ladi, keyin fayl o'zgarsa, bazaga tegmaydi. Dars tuzilishi `server/src/lessons.rs`, `app/lib/lessons.dart` va `admin/src/lib/api.ts` da bir xil bo'lishi kerak.

Ekranlari `app/lib/openings/` va `app/lib/endgames/` ga tayanadi. Endshpil mashqida darsdagi yurish shart emas: Stockfish natija saqlanganini tekshiradi va raqib uchun yuradi.

## Boshqotirmalar

[Lichess ochiq bazasidan](https://database.lichess.org/#puzzles) (CC0) olingan. Darslardagidek: `app/assets/content/puzzles.json` ilovadagi zaxira va bazaning boshlang'ich ma'lumoti, panelda chop etilgan nashr uning o'rniga o'tadi (`app/lib/puzzles/`, `server/src/puzzles.rs`). Kun boshqotirmasini server o'zi tanlaydi yoki panelda belgilanadi, ilova ikki haftalik ro'yxatni oldindan oladi. Uni chop etish shart emas.

Yangilarini qo'shish: har mavzu va darajadan ko'pi bilan shuncha tanlanadi, borlari takrorlanmaydi. Keyin panelda chop etiladi.

```bash
zstd -dc lichess_db_puzzle.csv.zst | cargo run -- import-puzzles - 80
```

## Dvijok navbati

Telefonda bir vaqtda bitta Stockfish ishlaydi. Ekranlar uni `services.engines.open()` bilan oladi, bir nechta o'yin tahlili (`batch_analysis.dart`) esa fonda ishlaydi va ekran dvijok so'raganda to'xtab turadi.

## Yangiliklar va server

Foydalanuvchi ro'yxatdan o'tmaydi. Ilova ochilganda tizimdan token oladi va uni til bilan birga serverga yuboradi. Admin panelda post yozsa, server uni Android'ga Firebase, iPhone'ga APNs orqali yuboradi. Windows'da bunday xizmat yo'q, ilova ochiqligida har yarim soatda o'zi so'raydi.

```bash
cd server
cp .env.example .env
docker compose -f compose.dev.yml up -d   # PostgreSQL, Docker kerak
cargo run -- add-admin admin   # parol so'raydi
cargo run

cd admin && npm install && npm run dev   # http://localhost:5173

cd app && flutter run --dart-define=SERVER_URL=http://127.0.0.1:3000
```

Kodni o'qish tartibi: `main.rs` (manzillar), `config.rs`, `auth.rs`, `devices.rs`, `media.rs`, `posts.rs`, `push/`, `lessons.rs`, `puzzles.rs` va `releases.rs` (darslar, boshqotirmalar va nashrlar), `audit.rs` (jurnal). Panelda har bo'lim `admin/src/pages/` dagi alohida sahifa. `SERVER_URL` berilmasa, ilovada yangiliklar butunlay o'chiq. GitHub'da u va `FIREBASE_*` qiymatlari Settings → Variables'da turadi, serverda esa `docker compose -f server/compose.yml up -d --build` ishlatiladi (`.env` da `POSTGRES_PASSWORD` kerak).

Funksiyani masofadan o'chirish va "yangi versiya bor" xabari panelning "Ilova" bo'limida, ilovada `lib/remote/remote_config.dart`. Yangi funksiya `Feature` ga, serverda `features` jadvaliga (migratsiya) va panelda `lib/features.ts` ga qo'shiladi. Server javob bermasa, ilova oxirgi olgan sozlamasi bilan ishlaydi.

Serverga joylash, yangilash, zaxira nusxa va tiklash: `DEPLOY.md`.

## Sayt va Windows o'rnatuvchisi

Saytni ko'rish: `python -m http.server 8080 -d site`. O'zbekcha matnlar `index.html` da, ruscha va inglizchasi `texts.js` da. Yuklab olish havolalari `app.js` boshidagi `LINKS` da, bo'sh havola o'rnida "Tez orada" chiqadi. Boshqotirmalar `puzzles.js` da (Lichess ochiq bazasi, CC0), doska `puzzle.js` da, raqibning javobi `opponent.js` da, qoidalar `lib/chess.js` da (chess.js, BSD). Shaxmat donalari: Colin M.L. Burnett (cburnett).

O'rnatuvchi (`app/windows/installer/`) GitHub'da yig'iladi: Actions → Windows → Run workflow. Natija Releases'da qoralama bo'lib chiqadi.

Microsoft Store paketi (`.msix`) alohida yig'iladi: Actions → Microsoft Store → Run workflow. Natija shu yig'ishning Artifacts bo'limida, uni Partner Center'ga yuklash kerak. Paketni Microsoft'ning o'zi imzolaydi. `MS_IDENTITY_NAME`, `MS_PUBLISHER` va `MS_PUBLISHER_NAME` (Partner Center → Product identity) GitHub'da Settings → Variables'ga yoziladi, ularsiz faqat sinov paketi chiqadi.

## Testlar

```bash
cd server && cargo test   # compose.dev.yml dagi baza yoqilgan bo'lsin
cd packages/analysis_core && dart test
cd app && flutter test
```

iOS versiyasi Mac talab qiladi, shuning uchun u GitHub Actions'da yig'iladi. Hozircha o'chirilgan: `.github/workflows/ci.yml`.

## Litsenziya

Copyright (C) 2026 TILAV MCHJ. Ilova kodi [GPL-3.0](LICENSE) litsenziyasida: Stockfish, `multistockfish`, `dartchess` va `chessground` shuni talab qiladi. Shriftlar (Figtree, Onest) SIL Open Font License 1.1 da, boshqotirmalar CC0. `app/LICENSE` shu matnning nusxasi: Flutter uni ilovadagi "Litsenziyalar" sahifasiga qo'shadi.
