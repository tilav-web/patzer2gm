# Lichess ochiq API: dasturchi uchun qo'llanma

> **Manba:** rasmiy OpenAPI spetsifikatsiyasi v2.0.190 ([lichess-org/api](https://github.com/lichess-org/api), 2026-12-22) va Lichess manba kodi.
> **Tekshirilgan sana:** 2026-12-26. "Jonli tekshirilgan" deb belgilangan joylar haqiqiy so'rov bilan sinalgan, qolganlari spetsifikatsiyaga asoslangan.
> **Maqsad:** tugagan o'yinlarni qurilmaning o'zida chuqur tahlil qiladigan mobil va Windows ilovasi.

## Mundarija

1. [Qisqa xulosa](#1-qisqa-xulosa)
2. [Umumiy qoidalar](#2-umumiy-qoidalar)
3. [Autentifikatsiya](#3-autentifikatsiya)
4. [Ilova uchun asosiy API'lar](#4-ilova-uchun-asosiy-apilar)
5. [Tahlil formulalari](#5-tahlil-formulalari)
6. [Ilova arxitekturasi](#6-ilova-arxitekturasi)
7. [Barcha endpointlar](#7-barcha-endpointlar)
8. [Ochiq ma'lumotlar bazasi](#8-ochiq-malumotlar-bazasi)
9. [Litsenziya va halol o'yin](#9-litsenziya-va-halol-oyin)
10. [Manbalar](#10-manbalar)

## 1. Qisqa xulosa

API bepul va ochiq: 179 ta manzilda 192 ta amal bor. Tahlil ilovasiga ulardan oz qismi kerak:

| Vazifa | API | Token |
|---|---|---|
| O'yinlar ro'yxatini olish | `GET /api/games/user/{username}` | Shart emas (token bilan tezroq) |
| Bitta o'yinni olish | `GET /game/export/{gameId}` | Shart emas |
| Tayyor bahoni olish | `GET /api/cloud-eval` | Shart emas |
| Ustalar debyut bazasi | `GET explorer.lichess.org/masters` | Spetsifikatsiyada kerak, amalda token'siz ham ishladi |
| Lichess debyut statistikasi | `GET explorer.lichess.org/lichess` | **Kerak** (token'siz `401`) |
| Endshpil jadvali | `GET tablebase.lichess.org/standard` | Shart emas |
| Natijani Lichess'ga saqlash | `POST /api/study/{studyId}/import-pgn` | `study:write` |

**Asosiy cheklov:** API'da "shu o'yinni serverda tahlil qil" degan amal yo'q. `evals=true` faqat o'yin Lichess'da avval tahlil qilingan bo'lsa baho qaytaradi. Shuning uchun asosiy tahlilni ilovaning o'zi, Stockfish yordamida bajaradi.

## 2. Umumiy qoidalar

### Manzillar

| Xizmat | Manzil |
|---|---|
| Asosiy API | `https://lichess.org` |
| Debyutlar (Opening Explorer) | `https://explorer.lichess.org` |
| Endshpil jadvali (Tablebase) | `https://tablebase.lichess.org` |
| Tashqi dvijok (alfa bosqichida) | `https://engine.lichess.ovh` |

### User-Agent majburiy

Har bir so'rovda ilova nomi, sayti yoki aloqa manzili bo'lsin. Bo'lmasa, so'rov rad etilishi yoki cheklanishi mumkin.

```http
User-Agent: MyChessAnalyzer/1.0
```

### So'rovlar cheklovi

- Bir vaqtda **faqat bitta** so'rov yuboring (ilovada navbat tashkil qiling).
- `429` kelsa, kamida 1 daqiqa kuting. Ba'zi cheklovlar uzoqroq davom etadi. Qayta urinishdan oldin so'rovlarni siyraklashtiring.
- O'yinlarni yuklash tezligi: token'siz 25 o'yin/s, token bilan 30 o'yin/s, o'z o'yinlaringiz 60 o'yin/s.
- PGN import: token bilan soatiga 200 ta, token'siz 100 ta.

### Javob formatlari

Formatni `Accept` sarlavhasi belgilaydi:

| `Accept` | Natija |
|---|---|
| `application/x-chess-pgn` | PGN (o'yin eksportida standart qiymat) |
| `application/json` | JSON (bitta o'yin) |
| `application/x-ndjson` | Har qatorda bitta JSON (ko'p o'yin yoki oqim) |

NDJSON'ni to'liq kutib o'tirmasdan, qatorma-qator o'qing. Oqimlarda bo'sh qatorlar kelishi mumkin, ularni tashlab keting.

### Xato kodlari

| Kod | Ma'nosi | Ilova nima qiladi |
|---|---|---|
| `400` | Parametr noto'g'ri | So'rovni tuzatadi |
| `401` | Token yo'q yoki yaroqsiz | Qayta kirishni so'raydi |
| `404` | Topilmadi. `cloud-eval`da bu **oddiy holat**: tayyor baho yo'q | Lokal Stockfish'ga o'tadi |
| `429` | Cheklovdan oshildi | Kutadi, keyin qayta urinadi |

## 3. Autentifikatsiya

Ilovaning birinchi versiyasiga token kerak emas, username kifoya.

### Shaxsiy token (faqat o'zingiz sinash uchun)

[lichess.org/account/oauth/token](https://lichess.org/account/oauth/token) sahifasida yaratiladi:

```bash
curl https://lichess.org/api/account \
  -H "Authorization: Bearer $LICHESS_TOKEN" \
  -H "User-Agent: MyChessAnalyzer/1.0"
```

Tokenni kodga yozmang va ilova ichida tarqatmang.

### "Lichess orqali kirish": OAuth2 + PKCE

Ilovani oldindan ro'yxatdan o'tkazish shart emas, `client_id` ixtiyoriy noyob nom bo'ladi. `client_secret` yo'q.

1. Tasodifiy `code_verifier` va `state` yarating.
2. `code_challenge = BASE64URL(SHA256(code_verifier))` ni hisoblang.
3. Brauzerda oching:

   ```text
   https://lichess.org/oauth?response_type=code&client_id=my-chess-analyzer
     &redirect_uri=...&code_challenge_method=S256&code_challenge=...&state=...&scope=study:write
   ```

4. Qaytgan `state` o'zingiz yuborganingizga tengligini tekshiring.
5. `POST /api/token` ga forma ko'rinishida yuboring: `grant_type=authorization_code`, `code`, `code_verifier`, `redirect_uri`, `client_id`.
6. `access_token`ni himoyalangan xotirada saqlang (Android Keystore, iOS Keychain, Windows Credential Manager).

Token taxminan bir yil amal qiladi, refresh token yo'q. Uzunligi 512 belgigacha bo'lishi mumkin deb hisoblang. Chiqishda `DELETE /api/token` bilan bekor qiling.

### Ruxsatlar (scope)

| Scope | Nimaga |
|---|---|
| *(bo'sh)* | Profil, o'yinlarni tezroq yuklash, Explorer |
| `study:read`, `study:write` | Study'larni o'qish / yozish |
| `puzzle:read`, `puzzle:write` | Masalalar tarixi / yechim yuborish |
| `preference:read`, `preference:write` | Sozlamalar |
| `email:read` | Email manzil |
| `challenge:read`, `challenge:write`, `challenge:bulk` | Chaqiruvlar, ommaviy juftliklar |
| `board:play` | Oddiy akkaunt bilan o'ynash |
| `bot:play` | BOT akkaunt bilan o'ynash |
| `tournament:write` | Turnir yaratish va boshqarish |
| `team:read`, `team:write`, `team:lead` | Jamoalar |
| `follow:read`, `follow:write` | Kuzatish, bloklash |
| `msg:write`, `note:write` | Xabar, eslatma |
| `racer:write` | Puzzle Racer |
| `engine:read`, `engine:write` | Tashqi dvijoklar |
| `web:mod` | Moderatorlar uchun |

Faqat kerakli scope'ni so'rang. Tahlil ilovasiga bo'sh scope, Study'ga saqlash qo'shilsa `study:write` yetadi.

## 4. Ilova uchun asosiy API'lar

### 4.1. Foydalanuvchi o'yinlari (jonli tekshirilgan)

```bash
curl "https://lichess.org/api/games/user/USERNAME?max=20&opening=true&clocks=true&evals=true&accuracy=true&division=true&lastFen=true" \
  -H "Accept: application/x-ndjson" \
  -H "User-Agent: MyChessAnalyzer/1.0"
```

| Parametr | Standart | Vazifasi |
|---|---|---|
| `max` | hammasi | Nechta o'yin. **Doim ko'rsating** |
| `since`, `until` | - | Vaqt oralig'i, Unix **millisekund** |
| `sort` | `dateDesc` | `dateAsc` yoki `dateDesc` |
| `perfType` | - | `blitz,rapid,classical` kabi filtr |
| `rated`, `color`, `vs` | - | Reytingli, rang, raqib bo'yicha filtr |
| `analysed` | - | Serverda tahlil qilingan yoki qilinmaganlari |
| `ongoing`, `finished` | `false`, `true` | Davom etayotgan / tugagan o'yinlar |
| `clocks` | `false` | Har yurishdan keyin qolgan vaqt |
| `evals` | `false` | Mavjud server bahosi |
| `accuracy` | `false` | Mavjud aniqlik foizi (faqat JSON) |
| `opening` | `false` | Debyut nomi va ECO kodi |
| `division` | `false` | Mittelshpil va endshpil boshlangan yarim yurish (faqat JSON) |
| `pgnInJson` | `false` | JSON ichida `pgn` maydoni |
| `lastFen` | `false` | Oxirgi pozitsiya (ro'yxatdagi kichik doska uchun qulay) |
| `literate` | `false` | PGN ichida matnli izohlar |

**Sahifalash:** oxirgi olingan o'yinning `createdAt` qiymatidan 1 ayirib, keyingi so'rovga `until` qilib bering. **Yangilash:** `since` ga eng so'nggi saqlangan o'yin vaqtini bering. Takrorlarni `id` bo'yicha tashlang.

### 4.2. Bitta o'yin (jonli tekshirilgan)

`GET /game/export/{gameId}`: ID aniq 8 belgi. O'yin havolasida 12 belgi bo'lsa, birinchi 8 tasini oling. Bu yerda `clocks`, `evals`, `opening` va `division` standart holatda yoqilgan.

Qisqartirilgan haqiqiy javob:

```json
{
  "id": "q7ZvsdUF",
  "rated": true,
  "variant": "standard",
  "speed": "blitz",
  "status": "draw",
  "players": {
    "white": {
      "user": { "name": "Lance5500", "title": "LM", "id": "lance5500" },
      "rating": 2389,
      "ratingDiff": 4,
      "analysis": { "inaccuracy": 5, "mistake": 2, "blunder": 1, "acpl": 26, "accuracy": 90 }
    }
  },
  "opening": { "eco": "D31", "name": "Semi-Slav Defense: Marshall Gambit", "ply": 7 },
  "moves": "d4 d5 c4 c6 Nc3 e6 e4 Nd7",
  "clocks": [15003, 30003, 14947, 30299],
  "analysis": [
    { "eval": 5 },
    {
      "eval": 85,
      "best": "d5e4",
      "variation": "dxe4 Nxe4 Bb4+ Nc3 c5",
      "judgment": { "name": "Inaccuracy", "comment": "Inaccuracy. dxe4 was best." }
    }
  ]
}
```

E'tibor bering:

- `moves` SAN yozuvida, probel bilan ajratilgan. Stockfish'ga UCI yoki FEN kerak, shuning uchun aylantirish lozim.
- `clocks` **santisekundda** (15003 = 150,03 s), `createdAt` millisekundda, `clock.initial` soniyada.
- `eval` santipiyonda, **oqlar nuqtayi nazaridan**. Matda `eval` o'rniga `mate` keladi.
- `analysis[i]` `i`-yurishdan **keyingi** pozitsiya bahosi. `best` esa o'sha yurish o'rniga eng yaxshisi.
- `analysis`, `winner`, `opening`, `clocks` bo'lmasligi mumkin. AI raqibda `user` maydoni yo'q.
- `initialFen` bo'lsa, o'yin standart pozitsiyadan boshlanmagan.
- Davom etayotgan o'yin 3 yurish kechikib keladi.

**Status:** `created`, `started`, `aborted`, `mate`, `resign`, `stalemate`, `timeout`, `draw`, `outoftime`, `cheat`, `noStart`, `unknownFinish`, `insufficientMaterialClaim`, `variantEnd`. `created` va `started` bo'lsa, tahlilni boshlamang.

**Variantlar:** `standard`, `chess960`, `crazyhouse`, `antichess`, `atomic`, `horde`, `kingOfTheHill`, `racingKings`, `threeCheck`, `fromPosition`. Oddiy Stockfish `standard`, `fromPosition` va `chess960` uchun yaraydi, qolganlariga Fairy-Stockfish kerak.

### 4.3. Bulutdagi tayyor baho (jonli tekshirilgan)

```bash
curl -G "https://lichess.org/api/cloud-eval" \
  --data-urlencode "fen=rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1" \
  -d multiPv=2 -H "User-Agent: MyChessAnalyzer/1.0"
```

```json
{
  "fen": "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1",
  "knodes": 695524,
  "depth": 75,
  "pvs": [
    { "moves": "e2e4 e7e5 g1f3 b8c6 f1c4 g8f6 d2d3 f8c5 e1h1 d7d6", "cp": 19 },
    { "moves": "d2d4 g8f6 g1f3 e7e6 c2c4 d7d5 b1c3 f8b4 d1a4 b8c6", "cp": 15 }
  ]
}
```

- Bazada taxminan 320 million pozitsiya bor, asosan debyutlar. 5 tagacha variant olish mumkin.
- `cp` va `mate` oqlar nuqtayi nazaridan.
- Rokirovka "shoh ruxni oladi" ko'rinishida: `e1g1` emas, `e1h1`. Stockfish'nikidan farq qiladi, solishtirishdan oldin bir xil ko'rinishga keltiring.
- Bu API onda-sonda so'rash uchun. **Butun o'yinni yurishma-yurish so'ramang**: faqat dastlabki yurishlarda ishlating va birinchi `404`dan keyin lokal dvijokka o'ting.

### 4.4. Debyutlar (Opening Explorer)

| Manzil | Nima beradi | Token'siz sinov |
|---|---|---|
| `/masters` | Ustalar o'yinlari statistikasi | `200` |
| `/lichess` | Lichess reytingli o'yinlari, `speeds` va `ratings` filtri bilan | `401` |
| `/player` | Bitta o'yinchining debyutlari (`player` va `color` majburiy, NDJSON oqimi) | sinalmagan |

Spetsifikatsiya hammasiga token talab qiladi. `/masters` hozir token'siz ishlasa ham, bunga tayanmang.

```bash
curl "https://explorer.lichess.org/masters?play=e2e4,c7c5&moves=5&topGames=0" \
  -H "Authorization: Bearer $LICHESS_TOKEN" -H "User-Agent: MyChessAnalyzer/1.0"
```

Javobda umumiy `white`, `draws`, `black` soni va har bir `moves[]` uchun `uci`, `san`, `averageRating` hamda natijalar keladi. `ratings` guruhlari: `0, 1000, 1200, 1400, 1600, 1800, 2000, 2200, 2500`.

Ilovada: o'yin nazariyadan qaysi yurishda chiqqanini va shu reytingdagi o'yinchilar odatda nima yurishini ko'rsatish.

### 4.5. Endshpil jadvali (jonli tekshirilgan)

```bash
curl "https://tablebase.lichess.org/standard?fen=4k3/6KP/8/8/8/8/7p/8_w_-_-_0_1" \
  -H "User-Agent: MyChessAnalyzer/1.0"
```

Doskada 7 yoki kamroq dona qolganda mutlaq aniq natija beradi: `category` (`win`, `loss`, `draw` va oraliq holatlar), `dtz`, `dtm` va barcha yurishlar. FEN'da probel o'rniga `_` ishlatsa bo'ladi. `moves[].category` yurishdan **keyingi** tomon, ya'ni raqib uchun: `loss` siz uchun yutuq.

### 4.6. Profil va statistika

- `GET /api/user/{username}`: profil, reytinglar, o'yinlar soni
- `GET /api/user/{username}/rating-history`: reyting grafigi
- `GET /api/user/{username}/perf/{perf}`: bitta tur bo'yicha batafsil statistika
- `GET /api/player/autocomplete`: username kiritishda takliflar

### 4.7. Natijani Lichess'ga chiqarish

- `POST /api/study/{studyId}/import-pgn` (`study:write`): izohli PGN'ni Study'ga saqlash
- `POST /api/import`: PGN'ni o'yin sifatida import qilish
- Oddiy havola: `https://lichess.org/{gameId}#{ply}` o'yinni kerakli yurishda ochadi

### 4.8. Tashqi dvijok (alfa)

External Engine API o'z kompyuteringizdagi dvijokni Lichess'ning tahlil sahifasiga ulaydi. Hujjatda "alfa, o'zgarishi mumkin" deyilgan. Bizning ilova dvijokni o'zi boshqargani uchun birinchi versiyada kerak emas.

## 5. Tahlil formulalari

Bu bo'limdagi formulalar Lichess manba kodidan olingan. Ular haqiqiy o'yinda (`q7ZvsdUF`, 125 yarim yurish) sinaldi: 125 ta yurish bahosining hammasi mos keldi, aniqlik foizi ham ikkala tomonda yaxlitlanganda Lichess'niki bilan bir xil (90 va 90). Boshlang'ich pozitsiya bahosi 15 cp deb olindi. Bu o'yinda mat baholari yo'q edi, shuning uchun mat qoidalari faqat koddan olingan.

### 5.1. Yutish ehtimoli

`cp` oqlar nuqtayi nazaridagi santipiyon:

```text
chance(cp) = 2 / (1 + exp(-0.00368208 * cp)) - 1      // -1 .. +1
winPercent(cp) = 50 + 50 * chance(cp)                 // 0 .. 100, cp avval ±1000 bilan cheklanadi
```

Mat `±1000` santipiyon deb olinadi. Qora uchun: `100 - winPercent`.

### 5.2. Yurish bahosi

`delta` yurgan tomon yo'qotgan `chance` miqdori (−1..+1 shkalada):

| `delta` | Yutish ehtimolidagi yo'qotish | Baho |
|---|---|---|
| ≥ 0,3 | ≥ 15 foiz punkti | Blunder (qo'pol xato) |
| ≥ 0,2 | ≥ 10 foiz punkti | Mistake (xato) |
| ≥ 0,1 | ≥ 5 foiz punkti | Inaccuracy (noaniqlik) |

Mat holatlari alohida:

- Majburiy mat **berib qo'yildi**: Blunder. Avval ham yutqazayotgan bo'lsa yumshoqroq: baho −700 dan past bo'lsa Mistake, −999 dan past bo'lsa Inaccuracy.
- Majburiy mat **qo'ldan chiqdi**: Blunder. Baho hali ham +700 dan yuqori bo'lsa Mistake, +999 dan yuqori bo'lsa Inaccuracy.
- Mat faqat cho'zildi: jazolanmaydi.

`!!`, `!`, `!?` belgilarini Lichess avtomatik bermaydi. Ilovadagi o'z qoidalarimiz (`move_review.dart`):

- `!!`: eng yaxshi yurish, dona qurbon qilinadi (kamida 2 birlik), pozitsiya yomonlashmaydi va busiz ham yutuq emas edi.
- `!`: eng yaxshi yurish, ikkinchi variant yutish ehtimolini kamida 15 foiz punktiga kamaytirardi.
- `!?`: eng yaxshisi emas, lekin xato ham emas, va dona qurbon qilinadi.
- Eng yaxshi: dvijokning birinchi tanlovi.
- A'lo / yaxshi: yutish ehtimoli 2 foiz punktidan kam / 2-5 foiz punktiga tushgan.
- Kitobiy: o'yin boshidan uzluksiz [chess-openings](https://github.com/lichess-org/chess-openings) to'plamida bor yurish (CC0). `?` va `??` darajasidagi xato kitobda bo'lsa ham xato deb ko'rsatiladi.
- Boy berilgan imkoniyat: `?` yoki `??` darajasidagi xato, lekin undan oldin raqib xato qilgan (yoki majburiy mat bor edi) va yurgandan keyin ham ahvol yomon emas (kamida 45%). Shuning uchun `?` va `??` soni Lichess'nikidan kamroq chiqishi mumkin.

### 5.3. Bitta yurish aniqligi

`before` va `after` yurgan tomonning yutish foizi:

```text
after >= before bo'lsa: 100
aks holda: 103.1668100711649 * exp(-0.04354415386753951 * (before - after)) - 3.166924740191411 + 1
natija 0..100 oralig'ida cheklanadi
```

### 5.4. O'yin aniqligi

Oddiy o'rtacha emas:

1. Boshlang'ich pozitsiya va har yurishdan keyingi yutish foizlari ro'yxatini tuzing (`n` ta yurishda `n + 1` ta qiymat).
2. Oyna o'lchami: `n / 10` ning butun qismi, 2..8 oralig'ida.
3. Har bir yurish vazni shu oynadagi yutish foizlarining standart og'ishi, 0,5..12 oralig'ida. Boshidagi yurishlar uchun birinchi oyna `oyna - 2` marta takrorlanadi.
4. Har bir tomon uchun **vaznli o'rtacha** va **garmonik o'rtacha** hisoblanadi.
5. Natija shu ikkisining o'rtachasi.

Lokal dvijok bahosi chuqurlikka bog'liq, shuning uchun foiz Lichess'nikidan biroz farq qilishi tabiiy.

## 6. Ilova arxitekturasi

### Tanlangan texnologiyalar

Interfeys va mantiq Dart/Flutter'da, dvijok sifatida tayyor Stockfish (C++), baza SQLite. Backend yo'q: ilova Lichess API'ga to'g'ridan-to'g'ri ulanadi.

```text
lichess/
├─ packages/analysis_core/  → Dart: Lichess API, yurish bahosi, aniqlik foizi
└─ app/                     → Flutter: Windows, Android, iOS
```

| Paket | Versiya | Vazifa | Platforma |
|---|---|---|---|
| [`dartchess`](https://pub.dev/packages/dartchess) | 0.15.1 | Qoidalar, SAN/UCI/FEN/PGN | Hammasi |
| [`chessground`](https://pub.dev/packages/chessground) | 11.1.2 | Doska UI | Hammasi |
| [`multistockfish`](https://pub.dev/packages/multistockfish) | 0.7.1 | Stockfish 19 va Fairy-Stockfish | **Faqat Android va iOS** |

Windows'da `multistockfish` ishlamaydi. U yerda rasmiy [Stockfish](https://github.com/official-stockfish/Stockfish/releases) `.exe` fayli alohida jarayon sifatida ishga tushiriladi va stdin/stdout orqali UCI protokolida boshqariladi. Shu sababli ikkalasini bitta interfeys ortiga yashiring:

```text
ChessEngine (interfeys)
 ├─ MobileEngine   → multistockfish (Android, iOS)
 └─ DesktopEngine  → stockfish.exe  (Windows, Process)
```

### Ma'lumotlar oqimi

```text
username → Lichess API → lokal baza (SQLite) → o'yin tanlanadi
        → SAN yurishlar → pozitsiyalar (FEN/UCI)
        → keshda bormi? → cloud-eval (faqat debyut) → lokal Stockfish
        → yutish foizi → yurish bahosi → grafik, izoh, aniqlik
```

### Stockfish bilan muloqot

```text
uci
setoption name Threads value 4
setoption name Hash value 256
setoption name MultiPV value 2
isready
ucinewgame
position startpos moves e2e4 c7c5
go movetime 1000
```

- `bestmove` kelguncha `info ... score cp|mate ... pv ...` qatorlarini o'qing.
- **Eng ko'p uchraydigan xato:** UCI bahosi **yuradigan tomon** nuqtayi nazaridan, Lichess'niki esa oqlar nuqtayi nazaridan. Qora yuradigan pozitsiyada ishorani almashtiring.
- `lowerbound` va `upperbound` bilan kelgan baholarni yakuniy deb olmang.
- `n` ta yurish uchun `n + 1` ta pozitsiya baholanadi: har bir natija bir yurishning "keyin"i va navbatdagisining "oldin"i bo'ladi.
- Mat yoki pat bilan tugagan oxirgi pozitsiyani dvijokka bermasdan, qoidalar kutubxonasi bilan aniqlang.

### Qurilmaga moslash (boshlang'ich taklif)

Bu qiymatlar taxminiy, haqiqiy qurilmalarda o'lchab sozlanadi.

| Rejim | Telefon | PC |
|---|---|---|
| Tez | 1-2 oqim, 32 MB, 0,2 s/yurish | 2-4 oqim, 128 MB, 0,2 s/yurish |
| Oddiy | 2 oqim, 64 MB, 0,7 s/yurish | yadrolarning yarmi, 256 MB, 1 s/yurish |
| Chuqur | yadrolarning yarmi, 128 MB, 2 s/yurish | yadrolar − 1, 1024 MB, 5 s/yurish |

Avval butun o'yinni tez rejimda o'tib, keyin faqat xato yurishlarni chuqur tahlil qilish vaqtni tejaydi. Telefonda qizish va batareya past bo'lganda oqimlarni kamaytiring.

### Bosqichlar

1. **Windows MVP:** username, o'yinlar ro'yxati, doska, Stockfish tahlili, baho grafigi
2. **Android:** `multistockfish`, qurilmaga moslash
3. **Chuqurlashtirish:** debyut bazasi, endshpil jadvali, vaqt sarfi tahlili, xatolardan masala yasash
4. **Akkaunt:** OAuth, Study'ga saqlash
5. **iOS:** GitHub Actions'ning macOS serverida yig'iladi, sinash uchun iPhone kerak

## 7. Barcha endpointlar

Token ustunida: `-` token shart emas; `token` istalgan token (scope'siz), lekin ommaviy ma'lumotlarda u ko'pincha ixtiyoriy; aks holda kerakli scope yozilgan. Vergul bilan ajratilgan scope'lar spetsifikatsiyada shunday berilgan; aniq talabni [rasmiy hujjatdan](https://lichess.org/api) tekshiring. Host ko'rsatilmagan bo'lsa, `https://lichess.org`.

### Games (14)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/game/export/{gameId}` | **Bitta o'yinni yuklash** | - |
| GET | `/api/game/{gameId}/chat` | Tomoshabinlar chati | - |
| GET | `/api/user/{username}/current-game` | Joriy (yoki oxirgi) o'yin | - |
| GET | `/api/games/user/{username}` | **Foydalanuvchi o'yinlarini yuklash** | token |
| POST | `/api/games/export/_ids` | **ID bo'yicha o'yinlar (300 tagacha)** | - |
| POST | `/api/stream/games-by-users` | Foydalanuvchilar o'yinlari oqimi | - |
| POST | `/api/stream/games/{streamId}` | ID bo'yicha o'yinlar oqimi | - |
| POST | `/api/stream/games/{streamId}/add` | Oqimga yangi ID qo'shish | - |
| GET | `/api/account/playing` | Davom etayotgan o'yinlarim | token |
| GET | `/api/stream/game/{id}` | O'yin yurishlari oqimi | - |
| POST | `/api/import` | PGN'dan o'yin import qilish | token |
| GET | `/api/games/export/imports` | Import qilgan o'yinlarim | token |
| GET | `/api/games/export/bookmarks` | Belgilab qo'ygan o'yinlarim | token |
| POST | `/bookmark/{gameId}` | O'yinni belgilab qo'yish | `preference:write` |

### Analysis (1)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/cloud-eval` | **Pozitsiyaning tayyor bahosi** | - |

### Opening Explorer (5)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `explorer.lichess.org/lichess` | **Lichess o'yinlari statistikasi** | token |
| GET | `explorer.lichess.org/masters` | **Ustalar bazasi** | token |
| GET | `explorer.lichess.org/masters/pgn/{gameId}` | Ustalar o'yini (PGN) | token |
| GET | `explorer.lichess.org/player` | **Bitta o'yinchining debyutlari** | token |
| GET | `explorer.lichess.org/broadcasts` | Translyatsiya o'yinlari (tajriba) | token |

### Tablebase (3)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `tablebase.lichess.org/standard` | **Endshpil jadvali (standart)** | - |
| GET | `tablebase.lichess.org/atomic` | Atomic uchun | - |
| GET | `tablebase.lichess.org/antichess` | Antichess uchun | - |

### Users (14)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/users/status` | Foydalanuvchilar holati (onlayn, o'ynayapti) | - |
| GET | `/api/player` | Barcha turlar bo'yicha top 10 | - |
| GET | `/api/player/top/{nb}/{perfType}` | Bitta tur bo'yicha reyting jadvali | - |
| GET | `/api/user/{username}` | Foydalanuvchining ommaviy profili | token |
| GET | `/api/user/{username}/rating-history` | Reyting tarixi (grafik uchun) | - |
| GET | `/api/user/{username}/perf/{perf}` | Bitta tur bo'yicha batafsil statistika | - |
| GET | `/api/user/{username}/activity` | So'nggi faollik | - |
| POST | `/api/users` | Bir nechta foydalanuvchini ID bo'yicha olish | token |
| GET | `/api/streamer/live` | Jonli efirdagi strimerlar | - |
| GET | `/api/streamer/channels` | Tasdiqlangan strimer kanallari | token |
| GET | `/api/crosstable/{user1}/{user2}` | Ikki o'yinchining o'zaro hisobi | - |
| GET | `/api/player/autocomplete` | Username avtoto'ldirish | - yoki token |
| POST | `/api/user/{username}/note` | Foydalanuvchiga eslatma yozish | token |
| GET | `/api/user/{username}/note` | Eslatmalarni o'qish | token |

### Account (4)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/account` | O'z profilim | token |
| GET | `/api/account/email` | O'z email manzilim | `email:read` |
| GET | `/api/account/preferences` | O'z sozlamalarim | `preference:read` |
| GET | `/api/account/kid` | Bolalar rejimi holati | `preference:read` |

### Studies (11)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/study/{studyId}/{chapterId}.pgn` | Bitta bobni PGN qilib olish | `study:read` |
| GET | `/api/study/{studyId}.pgn` | Barcha boblarni PGN qilib olish | `study:read` |
| HEAD | `/api/study/{studyId}.pgn` | Study metama'lumoti | - |
| POST | `/api/study` | Yangi Study yaratish | `study:write` |
| POST | `/api/study/{studyId}/import-pgn` | **Study'ga PGN import qilish** | `study:write` |
| POST | `/api/study/{studyId}/{chapterId}/tags` | Bob teglarini yangilash | `study:write` |
| POST | `/api/study/{studyId}/{chapterId}/moves` | Bob yurishlarini yangilash | `study:write` |
| GET | `/api/study/by/{username}/export.pgn` | Foydalanuvchining barcha Study'lari (PGN) | `study:read` |
| GET | `/api/study/by/{username}` | Foydalanuvchi Study'lari ro'yxati | `study:read` |
| GET | `/api/study/member` | Men qatnashadigan Study'lar | `study:read` |
| DELETE | `/api/study/{studyId}/{chapterId}` | Bobni o'chirish | `study:write` |

### Puzzles (11)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/puzzle/daily` | Kun masalasi | - |
| GET | `/api/puzzle/{id}` | ID bo'yicha masala | - |
| GET | `/api/puzzle/next` | Yangi masala | `puzzle:read` |
| GET | `/api/puzzle/batch/{angle}` | Bir nechta masalani birdan olish | `puzzle:read` |
| POST | `/api/puzzle/batch/{angle}` | Bir nechta masala yechimini yuborish | `puzzle:write` |
| GET | `/api/puzzle/activity` | Masala yechish tarixi | `puzzle:read` |
| GET | `/api/puzzle/replay/{days}/{theme}` | Qayta yechish uchun masalalar | `puzzle:read` |
| GET | `/api/puzzle/dashboard/{days}` | Masalalar statistikasi (mavzular kesimida) | `puzzle:read` |
| GET | `/api/storm/dashboard/{username}` | Puzzle Storm natijalari | - |
| POST | `/api/racer` | Puzzle Racer poygasini ochish | `racer:write` |
| GET | `/api/racer/{id}` | Poyga natijalari | token |

### OAuth (4)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/oauth` | Avtorizatsiya sahifasi | - |
| POST | `/api/token` | Token olish | - |
| DELETE | `/api/token` | Tokenni bekor qilish | token |
| POST | `/api/token/test` | Tokenlarni tekshirish | - |

### External engine (8)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/external-engine` | Tashqi dvijoklar ro'yxati | `engine:read` |
| POST | `/api/external-engine` | Dvijok qo'shish | `engine:write` |
| GET | `/api/external-engine/{id}` | Dvijok ma'lumoti | `engine:read` |
| PUT | `/api/external-engine/{id}` | Dvijokni yangilash | `engine:write` |
| DELETE | `/api/external-engine/{id}` | Dvijokni o'chirish | `engine:write` |
| POST | `engine.lichess.ovh/api/external-engine/{id}/analyse` | Tashqi dvijokda tahlil so'rash | - |
| POST | `engine.lichess.ovh/api/external-engine/work` | Provayder: tahlil topshirig'ini olish | - |
| POST | `engine.lichess.ovh/api/external-engine/work/{id}` | Provayder: natijani yuborish | - |

### Server (1)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/version` | Server versiyasi | - |

### TV (4)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/tv/channels` | TV kanallaridagi joriy o'yinlar | - |
| GET | `/api/tv/feed` | Asosiy TV o'yini oqimi | - |
| GET | `/api/tv/{channel}/feed` | Kanal o'yini oqimi | - |
| GET | `/api/tv/{channel}` | Kanaldagi eng yaxshi o'yinlar | - |

### Tournaments (Arena) (13)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/tournament` | Joriy turnirlar | - |
| POST | `/api/tournament` | Arena yaratish | `tournament:write` |
| GET | `/api/tournament/{id}` | Arena ma'lumoti | - |
| POST | `/api/tournament/{id}` | Arenani tahrirlash | `tournament:write` |
| POST | `/api/tournament/{id}/join` | Arenaga qo'shilish | `tournament:write` |
| POST | `/api/tournament/{id}/withdraw` | Pauza yoki chiqish | `tournament:write` |
| POST | `/api/tournament/{id}/terminate` | Arenani to'xtatish | `tournament:write` |
| POST | `/api/tournament/team-battle/{id}` | Jamoaviy jangni tahrirlash | `tournament:write` |
| GET | `/api/tournament/{id}/games` | Arena o'yinlarini yuklash | - |
| GET | `/api/tournament/{id}/results` | Arena natijalari | - |
| GET | `/api/tournament/{id}/teams` | Jamoalar o'rni | - |
| GET | `/api/user/{username}/tournament/created` | Foydalanuvchi yaratgan turnirlar | token |
| GET | `/api/user/{username}/tournament/played` | Foydalanuvchi o'ynagan turnirlar | token |

### Tournaments (Swiss) (10)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| POST | `/api/swiss/new/{teamId}` | Swiss yaratish | `tournament:write` |
| GET | `/api/swiss/{id}` | Swiss ma'lumoti | - |
| POST | `/api/swiss/{id}/edit` | Swiss'ni tahrirlash | `tournament:write` |
| POST | `/api/swiss/{id}/schedule-next-round` | Keyingi turni qo'lda belgilash | `tournament:write` |
| POST | `/api/swiss/{id}/join` | Swiss'ga qo'shilish | `tournament:write` |
| POST | `/api/swiss/{id}/withdraw` | Pauza yoki chiqish | `tournament:write` |
| POST | `/api/swiss/{id}/terminate` | Swiss'ni to'xtatish | `tournament:write` |
| GET | `/swiss/{id}.trf` | TRF formatida eksport | - |
| GET | `/api/swiss/{id}/games` | Swiss o'yinlarini yuklash | - |
| GET | `/api/swiss/{id}/results` | Swiss natijalari | - |

### Teams (16)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/team/{teamId}/swiss` | Jamoaning Swiss turnirlari | - |
| GET | `/api/team/{teamId}` | Jamoa ma'lumoti | - |
| GET | `/api/team/all` | Ommabop jamoalar | - |
| GET | `/api/team/of/{username}` | O'yinchi jamoalari | token |
| GET | `/api/team/search` | Jamoa qidirish | - |
| GET | `/api/team/{teamId}/users` | Jamoa a'zolari | `team:read` |
| GET | `/api/team/{teamId}/arena` | Jamoaning Arena turnirlari | - |
| POST | `/team/{teamId}/join` | Jamoaga qo'shilish | `team:write` |
| POST | `/team/{teamId}/quit` | Jamoadan chiqish | `team:write` |
| GET | `/api/team/{teamId}/requests` | Qo'shilish so'rovlari | `team:read` |
| POST | `/api/team/{teamId}/request/{userId}/accept` | So'rovni qabul qilish | `team:lead` |
| POST | `/api/team/{teamId}/request/{userId}/decline` | So'rovni rad etish | `team:lead` |
| POST | `/api/team/{teamId}/kick/{userId}` | A'zoni chiqarish | `team:lead` |
| GET | `/team/updates` | Jamoalarim yangiliklari | `team:read` |
| GET | `/team/updates/{teamId}` | Bitta jamoa yangiliklari | `team:read` |
| POST | `/team/{teamId}/pm-all` | Jamoaga xabar yuborish | `team:lead` |

### Broadcasts (21)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/broadcast` | Rasmiy translyatsiyalar | - |
| GET | `/api/broadcast/top` | Top translyatsiyalar (sahifalab) | - |
| GET | `/api/broadcast/by/{username}` | Foydalanuvchi yaratgan translyatsiyalar | `study:read` |
| GET | `/api/broadcast/search` | Translyatsiya qidirish | `study:read` |
| POST | `/broadcast/new` | Translyatsiya turnirini yaratish | `study:write` |
| GET | `/api/broadcast/{broadcastTournamentId}` | Translyatsiya turniri ma'lumoti | `study:read` |
| GET | `/broadcast/{broadcastTournamentId}/players` | Ishtirokchilar | - |
| GET | `/broadcast/{broadcastTournamentId}/players/{playerId}` | Bitta ishtirokchi | - |
| GET | `/broadcast/{broadcastTournamentId}/teams/standings` | Jamoalar jadvali | - |
| POST | `/broadcast/{broadcastTournamentId}/edit` | Turnirni tahrirlash | `study:write` |
| POST | `/broadcast/{broadcastTournamentId}/new` | Tur yaratish | `study:write` |
| GET | `/api/broadcast/{broadcastTournamentSlug}/{broadcastRoundSlug}/{broadcastRoundId}` | Tur ma'lumoti | `study:read` |
| POST | `/broadcast/round/{broadcastRoundId}/edit` | Turni tahrirlash | `study:write` |
| POST | `/api/broadcast/round/{broadcastRoundId}/reset` | Turni tozalash | `study:write` |
| POST | `/api/broadcast/round/{broadcastRoundId}/push` | Turga PGN yuborish | `study:write` |
| GET | `/api/stream/broadcast/round/{broadcastRoundId}.pgn` | Tur oqimi (PGN) | `study:read` |
| GET | `/api/stream/broadcast/tour/{broadcastTourId}.pgn` | Turnir turlari oqimi (PGN) | `study:read` |
| GET | `/api/stream/broadcast/group/{broadcastGroupId}.pgn` | Guruh turlari oqimi (PGN) | `study:read` |
| GET | `/api/broadcast/round/{broadcastRoundId}.pgn` | Bitta tur PGN'i | `study:read` |
| GET | `/api/broadcast/{broadcastTournamentId}.pgn` | Barcha turlar PGN'i | `study:read` |
| GET | `/api/broadcast/my-rounds` | O'z turlarim | `study:read` |

### FIDE (3)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/fide/player/{playerId}` | FIDE o'yinchisi | - |
| GET | `/api/fide/player/{playerId}/ratings` | FIDE reyting tarixi | - |
| GET | `/api/fide/player` | FIDE o'yinchisini qidirish | - |

### Simuls (1)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/simul` | Joriy simullar | - |

### Relations (5)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/rel/following` | Men kuzatadiganlar | `follow:read` |
| POST | `/api/rel/follow/{username}` | Kuzatish | `follow:write` |
| POST | `/api/rel/unfollow/{username}` | Kuzatishni bekor qilish | `follow:write` |
| POST | `/api/rel/block/{username}` | Bloklash | `follow:write` |
| POST | `/api/rel/unblock/{username}` | Blokdan chiqarish | `follow:write` |

### Board (13)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/stream/event` | Kiruvchi hodisalar oqimi (o'yin, chaqiruv) | `challenge:read`, `bot:play`, `board:play` |
| POST | `/api/board/seek` | Raqib qidirish | `board:play` |
| GET | `/api/board/game/stream/{gameId}` | O'yin holati oqimi | `board:play` |
| POST | `/api/board/game/{gameId}/move/{move}` | Yurish qilish | `board:play` |
| POST | `/api/board/game/{gameId}/chat` | Chatga yozish | `board:play` |
| GET | `/api/board/game/{gameId}/chat` | O'yinchilar chati | `board:play` |
| POST | `/api/board/game/{gameId}/abort` | O'yinni bekor qilish | `board:play` |
| POST | `/api/board/game/{gameId}/resign` | Taslim bo'lish | `board:play` |
| POST | `/api/board/game/{gameId}/draw/{accept}` | Durang taklifi | `board:play` |
| POST | `/api/board/game/{gameId}/takeback/{accept}` | Yurishni qaytarish taklifi | `board:play` |
| POST | `/api/board/game/{gameId}/claim-victory` | G'alabani talab qilish | `board:play` |
| POST | `/api/board/game/{gameId}/claim-draw` | Durangni talab qilish | `board:play` |
| POST | `/api/board/game/{gameId}/berserk` | Berserk qilish | `board:play` |

### Bot (12)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/bot/online` | Onlayn botlar | - |
| POST | `/api/bot/account/upgrade` | Akkauntni BOT'ga aylantirish (ortga qaytmaydi) | `bot:play` |
| GET | `/api/bot/game/stream/{gameId}` | O'yin holati oqimi | `bot:play` |
| POST | `/api/bot/game/{gameId}/move/{move}` | Yurish qilish | `bot:play` |
| POST | `/api/bot/game/{gameId}/chat` | Chatga yozish | `bot:play` |
| GET | `/api/bot/game/{gameId}/chat` | O'yin chati | `bot:play` |
| POST | `/api/bot/game/{gameId}/abort` | O'yinni bekor qilish | `bot:play` |
| POST | `/api/bot/game/{gameId}/resign` | Taslim bo'lish | `bot:play` |
| POST | `/api/bot/game/{gameId}/draw/{accept}` | Durang taklifi | `bot:play` |
| POST | `/api/bot/game/{gameId}/takeback/{accept}` | Yurishni qaytarish taklifi | `bot:play` |
| POST | `/api/bot/game/{gameId}/claim-victory` | G'alabani talab qilish | `bot:play` |
| POST | `/api/bot/game/{gameId}/claim-draw` | Durangni talab qilish | `bot:play` |

### Challenges (11)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/challenge` | Chaqiruvlarim | `challenge:read` |
| POST | `/api/challenge/{username}` | Chaqiruv yuborish | `challenge:write`, `bot:play`, `board:play` |
| GET | `/api/challenge/{challengeId}/show` | Bitta chaqiruv | `challenge:read` |
| POST | `/api/challenge/{challengeId}/accept` | Qabul qilish | `challenge:write`, `bot:play`, `board:play` |
| POST | `/api/challenge/{challengeId}/decline` | Rad etish | `challenge:write`, `bot:play`, `board:play` |
| POST | `/api/challenge/{challengeId}/cancel` | Bekor qilish | `challenge:write`, `bot:play`, `board:play` |
| POST | `/api/challenge/ai` | Kompyuterga qarshi o'yin | `challenge:write`, `bot:play`, `board:play` |
| POST | `/api/challenge/open` | Ochiq chaqiruv (havola orqali) | - |
| POST | `/api/challenge/{gameId}/start-clocks` | Soatni ishga tushirish | `challenge:write` |
| POST | `/api/round/{gameId}/add-time/{seconds}` | Raqibga vaqt qo'shish | `challenge:write` |
| POST | `/api/token/admin-challenge` | Admin chaqiruv tokenlari (moderatorlar) | `web:mod` |

### Bulk pairings (6)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| GET | `/api/bulk-pairing` | Ommaviy juftliklar ro'yxati | `challenge:bulk` |
| POST | `/api/bulk-pairing` | Ommaviy juftlik yaratish | `challenge:bulk` |
| POST | `/api/bulk-pairing/{id}/start-clocks` | Soatlarni qo'lda ishga tushirish | `challenge:bulk` |
| GET | `/api/bulk-pairing/{id}` | Bitta ommaviy juftlik | `challenge:bulk` |
| DELETE | `/api/bulk-pairing/{id}` | Bekor qilish | `challenge:bulk` |
| GET | `/api/bulk-pairing/{id}/games` | O'yinlarini yuklash | `challenge:bulk` |

### Messaging (1)

| Metod | Manzil | Vazifasi | Token |
|---|---|---|---|
| POST | `/inbox/{username}` | Shaxsiy xabar yuborish | `msg:write` |

## 8. Ochiq ma'lumotlar bazasi

[database.lichess.org](https://database.lichess.org) dan ommaviy yuklab olinadi:

- barcha reytingli o'yinlar
- masalalar: mavzusi, reytingi va ovozlari bilan
- baholangan pozitsiyalar

Ko'p ma'lumot kerak bo'lsa, API'ga minglab so'rov yubormasdan shundan foydalaning. Masalalar bazasi offlayn mashq bo'limi uchun qulay.

## 9. Litsenziya va halol o'yin

- `dartchess`, `chessground`, `multistockfish` va Stockfish GPL-3.0 litsenziyasida. Ilovani boshqalarga tarqatsangiz, uning manba kodini ham GPL-3.0 shartlarida ochishingiz kerak. Faqat o'zingiz ishlatsangiz, bunday majburiyat yo'q.
- App Store'da GPL dasturlarini tarqatish shartlari alohida masala, iOS bosqichidan oldin o'rganib chiqing.
- O'yin **davomida** dvijokdan foydalanish [taqiqlangan](https://lichess.org/page/fair-play), jumladan Board API orqali ham. Ilova faqat tugagan o'yinlarni tahlil qilsin. Dvijok faqat BOT akkauntga ruxsat etilgan.
- Ilovani Lichess'ning rasmiy mahsuloti deb ko'rsatmang.

## 10. Manbalar

- [API hujjati](https://lichess.org/api) va [OpenAPI manbasi](https://github.com/lichess-org/api)
- [OAuth namunalari](https://github.com/lichess-org/api-demo/blob/master/example/README.md)
- [Aniqlik foizi haqida](https://lichess.org/page/accuracy)
- Formulalar: [eval.scala](https://github.com/lichess-org/scalachess/blob/master/core/src/main/scala/eval.scala), [Advice.scala](https://github.com/lichess-org/lila/blob/master/modules/tree/src/main/Advice.scala), [AccuracyPercent.scala](https://github.com/lichess-org/lila/blob/master/modules/analyse/src/main/AccuracyPercent.scala)
- [Lichess mobil ilovasi](https://github.com/lichess-org/mobile) (Flutter, namuna sifatida foydali)
