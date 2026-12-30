# Patzer2GM: Claude uchun ko'rsatma

Loyiha tuzilishi, ishga tushirish va ma'lumotlar joyi `README.md` da. Bu yerda faqat kelishuvlar va koddan ko'rinmaydigan narsalar.

## Muloqot
- Foydalanuvchiga o'zbekcha (lotin) va sodda tilda javob ber.
- Koddagi izohlar va commit xabarlari ham o'zbekcha.

## Maqsad
Foydalanuvchi Lichess yoki Chess.com profilini username orqali ulaydi, barcha o'yinlarini ko'radi, qurilmaning o'zida bepul Stockfish tahlilini oladi va o'z xatolaridan o'rganadi. Ilova yangi boshlovchilarga ham tushunarli bo'lishi kerak. Kelajakda o'rgatuvchi vositaga aylanishi mumkin.

## Kelishilgan qarorlar
- Windows, Android va iOS. Mac yo'q, oddiy CI'da iOS yig'ish o'chirilgan. iPhone versiyasi faqat qo'lda ishga tushadigan `testflight.yml` da yig'iladi.
- Lichess OAuth hozircha yo'q, faqat ochiq API.
- Backend bor: `server/` (Rust, PostgreSQL) va `admin/` (React). U yangiliklar, bildirishnoma, masofaviy sozlamalar, darslar, statistika, xatoliklar va fikrlar uchun. Tahlil qurilmaning o'zida qoladi.
- Foydalanuvchi ro'yxatdan o'tmaydi. Ilova serversiz ham ishlashi kerak.
- Statistika va xatoliklar faqat foydalanuvchi rozi bo'lsa yuboriladi. Username, o'yinlar va fayl manzillari hech qachon yuborilmaydi.
- Rust kodi sodda va o'qishga qulay bo'lsin: foydalanuvchi uni o'qib o'rganadi.
- Izohlar qoidalar asosida yasaladi. AI keyinroq, faqat ixtiyoriy qo'shimcha bo'lishi mumkin.
- Ilova uch tilda: o'zbek, rus, ingliz. Yangi matnlar birdan uchala tilda va faqat `app/lib/l10n/` da yoziladi, dars matnlari esa `app/assets/content/lessons.json` da. Birinchi ochilishda qurilma tili olinadi, u boshqa til bo'lsa o'zbekcha.
- Hozircha faqat kod va funksiyalar. Litsenziya, maxfiylik siyosati va do'kon ishlarini foydalanuvchi o'zi ochmaguncha yoki ilovani tarqatishga yaqinlashmaguncha taklif qilma.
- Natijalar tarixi (progress history) kerak emas deb qaror qilingan.
- Chess.com API'si tijoriy ilovaga ham ruxsat beradi (support.chess.com, 9650547-maqola; 2026-12-30 da qidiruv orqali tekshirilgan). Shartlari: faqat ochiq API, "aloqasi yo'q" yozuvi (sozlamalar oxirida), brendi va dizaynini ko'chirmaslik (baho nishonlari ham). Foydalanuvchi shartnomasi raqobatchi mahsulotni taqiqlaydi, qaysi hujjat ustunligi noaniq. Chess.com'ga xat yozilmaydi deb qaror qilingan.

## Ish tartibi
- Tayyor funksiya: testlar, `flutter analyze`, commit, push, keyin GitHub Actions natijasini tekshirish. Push qilishga ruxsat berilgan.
- Repo ochiq. Commit'da GitHub'ning noreply emaili ishlatilsin, shaxsiy ma'lumot va kalitlar kiritilmasin.
- Interfeys o'zgarsa, kichik telefon, oddiy telefon va kompyuter o'lchamida, yorug' va qorong'i mavzuda tekshir.
- Sinov uchun ochiq profillar: Lichess'da `thibault`, Chess.com'da `erik` va `Hikaru`.

Tekshiruv:
```bash
cd packages/analysis_core && dart test
cd app && flutter test && flutter analyze . ../packages/analysis_core
cd server && docker compose -f compose.dev.yml up -d   # testlarga baza kerak
cd server && cargo fmt --check && cargo clippy --all-targets --locked -- -D warnings && cargo test --locked
cd admin && npm run lint && npm run build
```

## Bilib qo'yish kerak
- `dartchess` paketidagi `File` nomi `dart:io` dagi `File` bilan to'qnashadi: `hide File` ishlat.
- Rokirovka "shoh ruxni oladi" deb yoziladi (e1h1). Ekranda ko'rsatish uchun `game_board.dart` dagi `shownTarget()` ni ishlat.
- Windows va Android ketma-ket yoki birga yig'ilganda Windows "Cannot open source file ... cpp_client_wrapper" xatosini berishi mumkin. Bu kod xatosi emas: `app/.dart_tool/flutter_build` va `app/windows/flutter/ephemeral` papkalarini o'chirib, qayta yig'.
- Release yig'ish kalit berilmasa debug kaliti bilan imzolanadi. Google Play uchun imzolangan `.aab` `play.yml` da yig'iladi.
- Dars tuzilishi uch joyda bir xil bo'lishi kerak: `server/src/lessons.rs`, `app/lib/lessons.dart`, `admin/src/lib/api.ts`. `lessons.json` o'zgarsa, to'ldirilgan server bazasi o'zgarmaydi.
- Yangi masofaviy funksiya uch joyga qo'shiladi: ilovada `Feature`, serverda `features` jadvali (migratsiya), panelda `admin/src/lib/features.ts`.
- Ilova yuboradigan ma'lumot o'zgarsa, `PRIVACY.md` va `site/privacy.html` ham yangilansin.

## Video yasash
- Kod `app/lib/video/` da: vaqtlar `video_script.dart`, chizish `video_painter.dart`, tovush `video_sound.dart`, faylga yozish `video_export.dart`.
- Tovushlar kodda sintez qilinadi, tashqi audio fayl yo'q.
- Kodlash: Android'da MediaCodec (`VideoEncoder.kt`, `SoundTrack.kt`), Windows'da Media Foundation (`video_channel.cpp`), iPhone'da `VideoEncoder.swift` va `VideoChannel.swift`.
- Haqiqiy telefonda hali sinalmagan, faqat emulyatorda. Jonli ko'rinish ovozsiz.

## Taklif qilingan, hali tasdiqlanmagan g'oyalar
Ulashiladigan rasm, "shaxmat portreti", do'stga boshqotirma yuborish, do'st bilan solishtirish, kunlik eslatma, ikki profilning umumiy statistikasi, video oxirida yuklab olish havolasi yoki QR kod.