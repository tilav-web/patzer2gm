import '../openings/opening_lessons.dart';
import '../openings/opening_text.dart';

const openingRulesUz = <OpeningRule, RuleText>{
  OpeningRule.centre: (
    title: 'Markazni egallang',
    text:
        "O'yinni e4 yoki d4 bilan boshlang. Markazdagi piyodalar raqib "
        "donalariga joy bermaydi, sizning fil va farziningizga esa yo'l "
        'ochadi.',
  ),
  OpeningRule.develop: (
    title: 'Ot va fillarni chiqaring',
    text:
        "Boshlang'ich joyida turgan dona jangda qatnashmaydi. Avval ot va "
        "fillarni markazga qaratib chiqaring, har yurishda yangi dona.",
  ),
  OpeningRule.castle: (
    title: 'Erta rokirovka qiling',
    text:
        "Rokirovka shohni xavfsiz burchakka o'tkazadi va ruxni jangga "
        'qo\'shadi. Odatda buni birinchi 10 yurish ichida qilish kerak.',
  ),
  OpeningRule.queenLater: (
    title: 'Farzinni erta chiqarmang',
    text:
        'Bu yerda oq farzin h5 ga, keyin f3 ga yurdi. Qora esa uni quvib '
        "ot va piyodasini foydali joyga qo'ydi. Farzin qimmat, uni har "
        'qanday dona quvadi.',
  ),
  OpeningRule.oneMove: (
    title: 'Bir donani qayta-qayta yurmang',
    text:
        "Qora ot ikki marta yurib, d4 da almashildi. Natijada qoraning "
        "birorta ham donasi chiqmagan, oqning esa fili chiqqan va shohi "
        'rokirovka qilib bo\'lgan.',
  ),
  OpeningRule.safety: (
    title: 'Har yurishdan oldin tekshiring',
    text:
        "Raqib nimaga hujum qilyapti? Bu yerda oq farzin va fil f7 ga "
        "qaragan: qora e'tibor bermasa, keyingi yurishda Qxf7 mat bo'ladi.",
  ),
};

const openingTextsUz = <OpeningLesson, OpeningText>{
  OpeningLesson.italian: OpeningText(
    name: "Italyancha o'yin",
    why:
        "Boshlovchiga eng mos debyut: har yurish asosiy qoidalarga mos. "
        "Donalar tez chiqadi, shoh erta yashirinadi, fil esa raqibning eng "
        'zaif joyi f7 ga qaraydi.',
    moves: [
      "Markazni egallaydi, farzin va f1 dagi filga yo'l ochadi.",
      "Raqib ham markazdan o'z ulushini oladi.",
      'Ot chiqadi va darhol e5 dagi piyodaga hujum qiladi.',
      'Raqib piyodasini ot bilan himoya qiladi, yana bir donasi chiqdi.',
      "Fil f7 ga qaraydi. U yerni faqat shoh qo'riqlaydi, shuning uchun u "
          'raqibning eng zaif joyi.',
      'Raqib ham xuddi shunday qiladi: uning fili sizning f2 ga qaraydi.',
      "Kelajakda d4 yurib, markazda kuchli piyodalar qo'yishga tayyorlaydi.",
      'Raqib ot chiqarib, e4 dagi piyodaga hujum qiladi.',
      "e4 ni himoya qiladi va c1 dagi filga yo'l ochadi. Shoshilinch emas, "
          'lekin mustahkam yurish.',
      'Raqib ham markazini mustahkamlaydi.',
      "Shoh xavfsiz joyga o'tdi, rux esa jangga qo'shildi.",
      "Raqib ham shohini yashirdi. Endi asosiy o'yin boshlanadi.",
    ],
    plan:
        "Re1 va Nbd2 bilan qolgan donalarni chiqaring. Tayyor bo'lgach, d4 "
        'yurib markazni oching.',
    careful:
        "f3 dagi ot shohingizni himoya qiladi, uni o'ylamay ketkazmang. Donalaringiz chiqmasdan "
        'turib f7 ga hujum qilmang.',
  ),
  OpeningLesson.spanish: OpeningText(
    name: 'Ispancha partiya',
    why:
        "Eng mashhur debyutlardan biri, jahon chempionlari ham o'ynaydi. Oq "
        "darhol zarba bermaydi: e5 ni himoya qilayotgan otga bosim o'tkazib, "
        'asta-sekin ustunlik yig\'adi.',
    moves: [
      "Markazni egallaydi, farzin va filga yo'l ochadi.",
      'Raqib ham markazga piyoda chiqaradi.',
      'Ot chiqadi va e5 ga hujum qiladi.',
      'Raqib e5 ni oti bilan himoya qiladi.',
      "Fil e5 ni qo'riqlayotgan otga bosim o'tkazadi. Himoyachi yo'qolsa, "
          "piyoda ham zaif bo'ladi.",
      "Raqib fildan so'raydi: olasanmi yoki ketasanmi?",
      "Fil chekinadi, lekin otga bosimni saqlab qoladi.",
      'Raqib ot chiqarib, e4 ga hujum qiladi.',
      "Avval shoh xavfsizligi. e4 ni raqib olsa ham, uni keyin rux yordamida "
          "qaytarib olish mumkin.",
      "Raqib filini chiqarib, rokirovkaga tayyorlanadi.",
      "Rux e4 ni himoya qiladi. Endi raqib uni ololmaydi.",
      'Raqib piyoda bilan filni quvadi.',
      'Fil yaxshi joyga chekindi: endi u f7 ga qaraydi.',
      "Raqib e5 ni mustahkamlaydi va filiga yo'l ochadi.",
      "Ikki foyda: d4 yurishni tayyorlaydi va filga c2 da joy ochadi.",
    ],
    plan:
        "h3 yurib, raqib filini g4 ga qo'ymang. Keyin d4 bilan markazni "
        'egallang.',
    careful:
        "Bxc6 dan keyin e5 ni olishga shoshilmang: 4.Bxc6 dxc6 5.Nxe5 bo'lsa, "
        "raqib Qd4 bilan ot va e4 ga birdan hujum qilib, piyodasini "
        'qaytaradi.',
  ),
  OpeningLesson.scotch: OpeningText(
    name: 'Shotlandcha partiya',
    why:
        "Markaz uchinchi yurishdayoq ochiladi. Donalarga yo'l ko'p, reja sodda "
        "va yodlash kam: faol o'ynashni yoqtirganlarga mos.",
    moves: [
      "Markazni egallaydi, farzin va filga yo'l ochadi.",
      'Raqib ham markazga piyoda chiqaradi.',
      'Ot chiqadi va e5 ga hujum qiladi.',
      'Raqib e5 ni oti bilan himoya qiladi.',
      "Darhol markazga zarba: yo'llar ochiladi, donalar tezroq o'yinga "
          'kiradi.',
      'Raqib piyodani oladi, aks holda e5 ni yo\'qotishi mumkin.',
      "Piyodani qaytarib oladi. Ot markazda juda kuchli turibdi.",
      'Raqib ot chiqarib, e4 ga hujum qiladi.',
      'e4 ni himoya qiladi va yana bir dona chiqaradi.',
      "Raqib otni bog'laydi: u ketsa, shoh ochilib qoladi. Endi e4 yana "
          'xavf ostida.',
      "Otlarni almashib, d3 ga fil qo'yish uchun vaqt yutadi.",
      'Raqib piyoda bilan qaytarib oladi va markazini kuchaytiradi.',
      "Fil e4 ni himoya qiladi va shoh qanotiga qaraydi. Endi rokirovka "
          'qilsa bo\'ladi.',
    ],
    plan:
        'Rokirovka qiling, Bg5 yoki Bf4 bilan oxirgi filni chiqaring va '
        'markazda exd5 almashuviga tayyor turing.',
    careful:
        "To'rtinchi yurishdan keyin d4 dagi ot himoyasiz qolishi mumkin: har yurishdan oldin unga qaysi "
        'dona qaraganini tekshiring.',
  ),
  OpeningLesson.queensGambit: OpeningText(
    name: 'Farzin gambiti',
    why:
        "Oq chetdagi piyodani taklif qiladi, evaziga markazni egallaydi. "
        "Nomi gambit bo'lsa ham, piyoda deyarli har doim qaytadi. "
        "O'ylab, sokin o'ynashni yoqtirganlarga mos.",
    moves: [
      "Markazni egallaydi. Bu piyodani farzin darhol qo'riqlab turadi.",
      'Raqib ham markazda to\'xtatadi.',
      "Chetdagi piyoda markazdagisiga hujum qiladi. Raqib olsa, markazdan "
          'uzoqlashadi.',
      "Raqib piyodani oldi, lekin markazi bo'shab qoldi.",
      "Filga yo'l ochadi va c4 dagi piyodaga hujum qiladi. Uni ushlab "
          "qolish raqibga qimmatga tushadi.",
      'Raqib piyodani tutib turmaydi, ot chiqaradi.',
      'Piyoda qaytdi va fil f7 ga qaragan kuchli joyga chiqdi.',
      "Raqib filning yo'lini to'sadi va o'z filiga yo'l ochadi.",
      'Ot chiqadi, rokirovkaga joy ochiladi.',
      'Raqib markazingizga chetdan zarba beradi.',
      "Shoh xavfsiz. Raqib d4 ni olsa, piyoda bilan qaytarib olib, "
          'donalarga ochiq yo\'l qoladi.',
    ],
    plan:
        "Nc3 va Qe2 bilan donalarni chiqaring, ruxni d1 ga qo'ying. Keyin e4 "
        'yurib markazni kengaytiring.',
    careful:
        "Raqib c4 ni olib, b5 bilan himoya qilsa, a4 yuring: piyodalari "
        'tarqalib ketadi.',
  ),
  OpeningLesson.london: OpeningText(
    name: 'London sistemasi',
    why:
        "Raqib nima yurmasin, deyarli bir xil joylashasiz. Kam yodlanadi va "
        "shoh doim xavfsiz: debyutga ko'p vaqt ajratmaydiganlarga mos.",
    moves: [
      "Markazni egallaydi va c1 dagi filga yo'l ochadi.",
      'Raqib ham markazda to\'xtatadi.',
      "Fil piyodalar orqasida qolib ketmasligi uchun e3 dan oldin chiqadi. "
          'Sistemaning asosiy g\'oyasi shu.',
      'Raqib ot chiqaradi.',
      "d4 ni mustahkamlaydi va ikkinchi filga yo'l ochadi.",
      'Raqib ham markazini mustahkamlaydi.',
      'Ot chiqadi va e5 katagini nazorat qiladi.',
      'Raqib d4 ga chetdan zarba beradi.',
      "d4 ni yana bir piyoda bilan himoya qiladi. Endi markazingiz "
          'uchburchakdek mustahkam.',
      'Raqib otini chiqarib, d4 ga bosimni oshiradi.',
      "Ot d2 da c3 ni to'smaydi va kerak bo'lsa e4 ga yordam beradi.",
      "Raqib kuchli filingizni almashmoqchi.",
      "Fil chekinadi. Raqib uni olsa, h piyodasi bilan qaytarib olib, ruxga "
          "ochiq yo'l olasiz.",
      'Raqib shohini yashiradi.',
      'Ikkinchi fil h7 ga qaraydi: shoh qanotiga hujum shu yerdan '
          'boshlanadi.',
    ],
    plan:
        "Ne5 yurib otni markazga qo'ying, keyin f4 bilan mustahkamlang. "
        'Shohingizni rokirovka bilan yashirishni unutmang.',
    careful:
        "Raqib Qb6 yursa, b2 dagi piyodaga hujum qiladi. Qb3 yoki Rb1 bilan "
        'uni himoya qiling.',
  ),
  OpeningLesson.english: OpeningText(
    name: 'Inglizcha debyut',
    why:
        "Markazni piyoda bilan emas, chetdan fil va ot bilan nazorat qilasiz. "
        "Raqib ko'pincha tayyor bo'lmaydi. Sokin va moslashuvchan o'yin.",
    moves: [
      "Chetdagi piyoda d5 katagini nazorat qiladi, markazdagi piyodalar esa "
          'keyinga saqlanadi.',
      "Raqib markazni egallaydi. O'yin teskari Sitsiliya himoyasiga "
          "o'xshaydi.",
      'Ot chiqadi va d5 ga bosimni oshiradi.',
      'Raqib ham ot chiqaradi va d5 ga tayyorlanadi.',
      "Fil uchun g2 da joy ochadi. U yerdan fil butun doskaga qaraydi.",
      'Raqib markazni ochadi va c4 ga hujum qiladi.',
      'Chetdagi piyodani markazdagisiga almashadi.',
      'Raqib oti bilan qaytarib oladi.',
      "Fil uzun diagonalga chiqdi va darhol d5 dagi otga hujum qiladi.",
      'Raqib ot xavfsiz joyga chekinadi, bunga bir yurish ketdi.',
      'Ot chiqadi, e5 ga hujum qiladi va rokirovkaga joy ochadi.',
      'Raqib e5 ni himoya qiladi.',
      'Shoh xavfsiz, g2 dagi fil uni yaxshi himoya qiladi.',
      'Raqib rokirovkaga tayyorlanadi.',
      "c1 dagi filga yo'l ochadi va markazni qo'riqlaydi.",
    ],
    plan:
        "a3 va b4 bilan farzin qanotida oldinga yuring, ruxni c1 ga qo'ying. "
        "g2 dagi filingiz shu tomonga yordam beradi.",
    careful:
        "g2 dagi filni bekorga almashmang: u ketsa, shoh atrofidagi oq "
        'kataklar zaiflashadi.',
  ),
  OpeningLesson.twoKnights: OpeningText(
    name: 'Ikki ot himoyasi',
    why:
        "1.e4 ga eng tabiiy javob e5: markazni teng bo'lasiz. Keyin otlarni "
        "chiqarib, darhol e4 ga bosim qilasiz. Italyancha o'yinga ishonchli "
        'javob.',
    moves: [
      'Raqib markazni egallaydi.',
      "Siz ham markazdan ulush olasiz va filingizga yo'l ochasiz.",
      'Raqib e5 ga hujum qiladi.',
      "Piyodani himoya qiladi va otni eng yaxshi joyiga chiqaradi.",
      'Raqib fili zaif f7 ga qaraydi.',
      "Himoya bilan cheklanmay, o'zingiz ham e4 ga hujum qilasiz.",
      'Raqib e4 ni himoya qiladi.',
      "Rokirovkaga tayyorlaydi. Fil e7 da kamtar turibdi, lekin mustahkam.",
      'Raqib shohini yashiradi.',
      "Siz ham shohingizni yashirdingiz, f7 ni endi rux ham qo'riqlaydi.",
      'Raqib e4 ni rux bilan mustahkamlaydi.',
      "e5 ni mustahkamlaydi va c8 dagi filga yo'l ochadi. Joylashuvingiz "
          'mustahkam.',
    ],
    plan:
        "Na5 yurib raqibning kuchli filini almashishga harakat qiling. Keyin "
        "c5 yoki d5 bilan markazda oldinga yuring.",
    careful:
        "To'rtinchi yurishda raqib Ng5 yursa, f7 ga ikki dona hujum qiladi. "
        "To'g'ri javob d5: fil yo'lini to'sadi.",
  ),
  OpeningLesson.sicilian: OpeningText(
    name: 'Sitsiliya himoyasi',
    why:
        "1.e4 ga qarshi eng ko'p uchraydigan javob. Chetdagi piyodani "
        "markazdagisiga almashib, yutuq uchun o'ynaysiz. O'yin keskin "
        "bo'ladi, shuning uchun ehtiyotkorlik kerak.",
    moves: [
      'Raqib markazni egallaydi.',
      "d4 katagini chetdan nazorat qiladi. Raqib d4 yursa, almashib olasiz.",
      'Raqib d4 ga tayyorlanadi.',
      "e5 katagini oladi, raqib piyodasi oldinga ketolmaydi. c8 dagi filga "
          "ham yo'l ochildi.",
      'Raqib markazni ochadi.',
      "Chetdagi piyodangizni markazdagisiga almashdingiz: endi markazda "
          "sizda ikkita, raqibda bitta piyoda.",
      'Raqib oti markazga chiqadi.',
      'Ot chiqadi va e4 ga hujum qiladi.',
      'Raqib e4 ni himoya qiladi.',
      "b5 katagini oladi: raqib oti va fili u yerga chiqolmaydi. Keyin b5 "
          'yurishni ham tayyorlaydi.',
      'Raqib filini chiqaradi, farzin qanotiga rokirovka qilmoqchi.',
      'Markazni egallaydi va d4 dagi otni quvadi.',
      'Raqib oti chetga chekinadi.',
      "Fil chiqadi va d5 katagini kuzatadi: aynan shu katak siz uchun eng "
          'muhim.',
    ],
    plan:
        "Be7, rokirovka va Nbd7. Keyin b5 bilan farzin qanotida hujum qiling, "
        'c chizig\'ida esa ruxingiz ishlaydi.',
    careful:
        "Donalar chiqmasdan piyoda yutishga berilmang: shohingiz markazda "
        'qolib ketsa, raqib tez hujum qiladi.',
  ),
  OpeningLesson.french: OpeningText(
    name: 'Fransuz himoyasi',
    why:
        "Mustahkam piyodalar zanjiri quriladi, keyin raqib markaziga zarba "
        "beriladi. Reja har doim aniq: d4 ni nishonga oling. Sabrli "
        "o'yinchiga mos.",
    moves: [
      'Raqib markazni egallaydi.',
      "d5 yurishni tayyorlaydi. Markazga bir yurishdan keyin "
          'kirasiz, lekin mustahkam tayanch bilan.',
      'Raqib markazni butunlay egallaydi.',
      'Markazga zarba va e4 ga hujum.',
      'Raqib piyodasi oldinga o\'tib, joy egallaydi.',
      "Zanjirning asosiga hujum: d4 yiqilsa, e5 ham zaiflashadi.",
      'Raqib d4 ni mustahkamlaydi.',
      'Ot chiqadi va d4 ga bosimni oshiradi.',
      'Raqib d4 ni yana himoya qiladi.',
      "Farzin d4 ga bosimga qo'shiladi va b2 dagi piyodaga ham qaraydi. Bu "
          'yerda farzinni erta chiqarish mumkin, uni quvish qiyin.',
      'Raqib rokirovkaga tayyorlanadi.',
      "Almashib, d4 ni himoyachisi kam nishonga aylantiradi.",
      'Raqib piyoda bilan qaytarib oladi.',
      "Ikkinchi ot f5 ga boradi va u ham d4 ga hujum qiladi. Hamma "
          'donalar bitta nishonga ishlaydi.',
    ],
    plan:
        "Nf5 bilan d4 ga yana bir dona qo'shing. Keyin Bd7 va rokirovka. f6 "
        'yurib, e5 ni ham buzish mumkin.',
    careful:
        "c8 dagi fil piyodalar orqasida qamalib qoladi. Bd7 orqali uni "
        "o'yinga kiritishni unutmang.",
  ),
  OpeningLesson.caroKann: OpeningText(
    name: 'Karo-Kann himoyasi',
    why:
        "1.e4 ga eng ishonchli himoyalardan biri. Fransuzchadan farqi: c8 "
        "dagi fil qamalib qolmaydi. Xatar kam, joylashuv mustahkam: "
        'boshlovchiga juda mos.',
    moves: [
      'Raqib markazni egallaydi.',
      "d5 yurishni tayyorlaydi. Raqib d5 da olsa, c piyodasi bilan "
          'qaytarib olasiz.',
      'Raqib markazni butunlay egallaydi.',
      'Markazga zarba va e4 ga hujum.',
      'Raqib e4 ni himoya qiladi.',
      "Markazdagi tortishuvni yechadi va filga yo'l ochiq qoladi.",
      'Raqib oti bilan qaytarib oladi.',
      "Fil e6 dan oldin tashqariga chiqadi va otga hujum qiladi. Bu "
          'himoyaning asosiy g\'oyasi shu.',
      'Raqib oti bilan filni quvadi.',
      'Fil diagonalda qoladi, faqat xavfsiz katakda.',
      'Raqib ot chiqaradi, Ne5 bilan tahdid qilishi mumkin.',
      "Ot e5 katagini oladi va boshqa ot f6 ga chiqsa, uni qo'llab turadi.",
      'Raqib fillarni almashmoqchi.',
      "Almashasiz: raqibning kuchli fili ketdi, sizda esa himoyaga "
          'yetarli dona qoldi.',
      'Raqib farzin bilan qaytarib oladi.',
      "Piyodalar zanjiri tayyor va qolgan filga yo'l ochildi. Endi e6 "
          'filni qamamaydi, u allaqachon tashqarida edi.',
    ],
    plan:
        "Ngf6, Be7 va rokirovka. Shundan keyin c5 yurib markazga zarba "
        'bering.',
    careful:
        "Fil g6 da turganda raqib h4-h5 bilan uni tutmoqchi bo'ladi. h4 "
        "ko'rsangiz, h6 yurib filga joy oching.",
  ),
  OpeningLesson.scandinavian: OpeningText(
    name: 'Skandinaviya himoyasi',
    why:
        "Birinchi yurishdayoq o'yinni o'zingiz bilgan yo'lga burasiz. Raqib "
        "nima qilsa ham reja deyarli bir xil, yodlash kam. Oq biroz "
        'yaxshiroq turadi, lekin boshlovchilar uchun qulay.',
    moves: [
      'Raqib markazni egallaydi.',
      "Darhol markazga zarba berasiz: raqib o'zi yoqtirgan debyutini "
          "o'ynay olmaydi.",
      'Raqib piyodani oladi.',
      'Farzin bilan qaytarib olasiz. Markaz tozalandi.',
      'Raqib ot chiqarib, farziningizni quvadi.',
      "Farzin a5 da xavfsiz va c3 dagi otga qarab turadi. U yerda uni quvish "
          'oson emas.',
      'Raqib markazni egallaydi.',
      'Ot chiqadi va d5, e4 kataklarini nazorat qiladi.',
      'Raqib ham ot chiqaradi.',
      "Farzinga orqaga yo'l ochadi va d5 katagini mustahkamlaydi.",
      'Raqib fili f7 ga qaraydi.',
      "Fil e6 dan oldin tashqariga chiqadi, aks holda qamalib qolardi.",
      'Raqib shohini yashiradi.',
      "c4 dagi filning f7 ga yo'lini to'sadi va oxirgi filga yo'l ochadi. "
          'Mustahkam joylashuv tayyor.',
    ],
    plan:
        "Nbd7, Be7 va rokirovka. Farzinga xavf tug'ilsa, u d8 yoki c7 ga "
        'qaytadi.',
    careful:
        "Farzin a5 da turganda raqib Bd2 yursa, c3 dagi ot ketib unga "
        "to'satdan hujum ochiladi. Shuning uchun c6 ni kechiktirmang.",
  ),
  OpeningLesson.queensGambitDeclined: OpeningText(
    name: 'Rad etilgan farzin gambiti',
    why:
        "1.d4 ga eng klassik javob. Piyodani olmaysiz, markazni ushlab "
        "turasiz. Joylashuv juda mustahkam, donalar tabiiy joylariga "
        'chiqadi.',
    moves: [
      'Raqib markazni egallaydi.',
      'Markazda to\'xtatasiz: e4 yurish endi oson emas.',
      'Raqib d5 ga hujum qiladi.',
      "Piyodani olmay, uni himoya qilasiz: markaz sizda qoladi va f8 dagi "
          "filga yo'l ochiladi.",
      'Raqib d5 ga bosimni oshiradi.',
      'Ot chiqadi va d5 ni yana himoya qiladi.',
      "Raqib otingizni bog'laydi: u ketsa, farzin ochilib qoladi.",
      "Bog'lanishni bo'shatadi: endi ot erkin yuradi.",
      'Raqib ikkinchi filiga yo\'l ochadi.',
      'Shoh xavfsiz joyda, rux ham tayyor.',
      'Raqib otini chiqaradi.',
      "Fildan so'raysiz: olasanmi yoki ketasanmi? Shoh uchun ham bitta "
          "qo'shimcha katak ochiladi.",
      'Raqib bog\'lanishni saqlab chekinadi.',
      "c8 dagi filga b7 da joy tayyorlaydi. Bu debyutda eng qiyin dona "
          'aynan shu fil.',
    ],
    plan:
        "Bb7 va Nbd7. Donalar chiqib bo'lgach, c5 yurib markazni oching: bu "
        'sizning asosiy zarbangiz.',
    careful:
        "f6 dagi ot bog'langan paytda, Be7 yurmasdan turib uni qimirlatmang: "
        "farzinni yo'qotish mumkin.",
  ),
  OpeningLesson.slav: OpeningText(
    name: 'Slavyancha himoya',
    why:
        "d5 ni c piyodasi bilan himoya qilasiz, shuning uchun c8 dagi fil "
        "ochiq qoladi. Mustahkam va tushunarli: 1.d4 ga ishonchli javob.",
    moves: [
      'Raqib markazni egallaydi.',
      "Markazda to'xtatasiz.",
      'Raqib d5 ga hujum qiladi.',
      "d5 ni himoya qiladi, lekin e6 dan farqli o'laroq filning yo'lini "
          "to'smaydi.",
      'Raqib ot chiqaradi.',
      'Ot chiqadi va d5 ni yana himoya qiladi.',
      'Raqib d5 ga bosimni oshiradi.',
      "Endi piyodani olasiz: b5 bilan uni ushlab qolish xavfi raqibni "
          'vaqt sarflashga majbur qiladi.',
      "Raqib b5 yurishingizni to'xtatadi, lekin b4 katagi zaiflashdi.",
      "Fil tashqariga chiqadi va e4 yurishini to'xtatadi. c6 himoyasining "
          'maqsadi shu edi.',
      'Raqib c4 ni qaytarib olmoqchi.',
      "Fil allaqachon tashqarida, endi zanjirni xotirjam yopasiz.",
      'Raqib piyodasini qaytarib oladi.',
      "Fil a4 dan keyin zaiflashgan b4 ga chiqadi va c3 dagi otni "
          "kuzatadi.",
      'Raqib shohini yashiradi.',
      'Siz ham. Hamma donalar yaxshi joyda, tenglik.',
    ],
    plan:
        "Nbd7 yurib oxirgi otni chiqaring. Keyin e5 yoki c5 bilan markazni "
        'oching.',
    careful:
        "c4 dagi piyodani har qanday yo'l bilan ushlab qolishga urinmang: "
        'donalaringiz orqada qoladi.',
  ),
  OpeningLesson.kingsIndian: OpeningText(
    name: "Shoh hind himoyasi",
    why:
        "Raqibga markazni egallashga ruxsat berasiz, keyin unga zarba "
        "berasiz. Shohingiz erta yashirinadi va o'zingiz hujum qilasiz. "
        "Keskin o'yinni yoqtirganlarga mos.",
    moves: [
      'Raqib markazni egallaydi.',
      'Ot chiqadi va e4 yurishni qiyinlashtiradi.',
      'Raqib markazda ko\'proq joy oladi.',
      "Fil uchun g7 da joy ochadi.",
      'Raqib e4 ga tayyorlanadi.',
      "Fil uzun diagonalga chiqdi: ot ketsa, u d4 ga bosim qiladi. "
          'Shohni ham yaxshi himoya qiladi.',
      'Raqib katta markaz quradi.',
      "e5 ga yo'l qo'ymaydi: aks holda ot quvilib ketardi.",
      'Raqib ot chiqaradi.',
      'Shoh xavfsiz. Endi markazga zarba berish mumkin.',
      'Raqib rokirovkaga tayyorlanadi.',
      "Markazga asosiy zarba. Raqib e5 ni olsa, farzinlar almashadi va "
          'piyoda qaytadi.',
      'Raqib shohini yashiradi.',
      "d4 ga bosimni oshirib, raqibni qaror qabul qilishga majbur "
          'qiladi.',
      'Raqib oldinga yurib, markazni yopadi va otni quvadi.',
      "Ot shoh qanotiga o'tadi. Markaz yopiq, endi siz o'sha tomonda hujum "
          'qilasiz.',
    ],
    plan:
        "Nd7 va f5 yuring, keyin f4 va g5 bilan raqib shohiga qarab boring. "
        'Raqib esa farzin qanotida c5 yuradi: kim tezroq, o\'sha yutadi.',
    careful:
        "g7 dagi filni almashtirib yubormang: u ketsa, shoh atrofidagi qora "
        'kataklar ochilib qoladi.',
  ),
};
