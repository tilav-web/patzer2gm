import 'package:analysis_core/analysis_core.dart'
    show
        ChessPlayer,
        CoachEnd,
        ChessSite,
        Factor,
        GamePhase,
        GameResult,
        GameSort,
        Pace,
        SiteException;

import '../screens/main_screen.dart' show MainTab;

import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../engine_factory.dart' show EnginePower;
import '../game_controller.dart' show ReviewPage;
import '../formatting.dart';
import '../game_analysis.dart' show AnalysisLevel;
import '../endgames/endgame_lessons.dart';
import '../remote/telemetry.dart' show FeedbackKind;
import '../puzzles/puzzle.dart';
import '../theme.dart' show BoardTheme;
import 'language.dart';
import 'coach_strings.dart';
import 'coach_strings_uz.dart';

extension StringsContext on BuildContext {
  /// Joriy tildagi matnlar.
  Strings get strings =>
      dependOnInheritedWidgetOfExactType<StringsScope>()?.strings ??
      const Strings();
}

/// Ilova tilini pastdagi barcha ekranlarga yetkazadi.
class StringsScope extends InheritedWidget {
  const StringsScope({super.key, required this.strings, required super.child});

  final Strings strings;

  @override
  bool updateShouldNotify(StringsScope old) => old.strings != strings;
}

/// Ekranlardagi barcha matnlar, o'zbekcha.
///
/// Boshqa tillar uni `implements` qiladi: birorta matni yetishmasa, ilova
/// yig'ilmaydi. Son va nom qatnashgan gaplar
/// funksiya, chunki har tilda ular boshqacha tuziladi.
class Strings {
  const Strings();

  AppLanguage get language => AppLanguage.uz;

  /// Yurishlar va xatolar haqidagi gaplar.
  CoachStrings get coach => const UzCoachStrings();

  // Umumiy

  String get cancel => 'Bekor qilish';
  String get close => 'Yopish';
  String get delete => "O'chirish";
  String get stop => "To'xtatish";
  String get tryAgain => 'Qayta urinish';
  String get toTop => 'Tepaga qaytish';
  String get chooseGame => "O'yin tanlash";
  String get computing => 'Hisoblanmoqda...';

  /// O'yinchi ismi yonida: `Ism · siz`.
  String get you => 'siz';

  static const _months = [
    'Yanvar', 'Fevral', 'Mart', 'Aprel', 'May', 'Iyun', //
    'Iyul', 'Avgust', 'Sentabr', 'Oktabr', 'Noyabr', 'Dekabr',
  ];

  /// `Dekabr 2026`.
  String month(DateTime date) {
    final d = date.toLocal();
    return '${_months[d.month - 1]} ${d.year}';
  }

  /// `Bugun 17:10`, `Kecha 09:05` yoki `24-dekabr 17:10`, [withYear] bilan
  /// `24-dekabr 2025 17:10`.
  String day(DateTime date, {DateTime? now, bool withYear = false}) {
    final d = date.toLocal();
    final day = switch (daysBetween(d, now ?? DateTime.now())) {
      0 => 'Bugun',
      1 => 'Kecha',
      _ =>
        '${d.day}-${_months[d.month - 1].toLowerCase()}'
            '${withYear ? ' ${d.year}' : ''}',
    };
    return hasTime(d) ? '$day ${formatTime(d)}' : day;
  }

  /// `~40 soniya` yoki `~4 daqiqa`.
  String aboutTime(Duration time) {
    final seconds = time.inMilliseconds / 1000;
    return seconds <= 55
        ? '~${(seconds / 10).ceil().clamp(1, 6) * 10} soniya'
        : '~${(seconds / 60).ceil()} daqiqa';
  }

  /// `5,5 GB`.
  String bytes(int bytes) => formatBytes(bytes, point: ',');

  String networkError(Object error, ChessSite site) => switch (error) {
    SiteException(isNotFound: true) =>
      "${site.title}'da bunday foydalanuvchi topilmadi.",
    SiteException(isRateLimited: true) =>
      "So'rovlar juda ko'p. Bir daqiqadan keyin qayta urinib ko'ring.",
    SiteException(:final statusCode) => '${site.title} xatosi: $statusCode.',
    _ => "${site.title}'ga ulanib bo'lmadi. Internetni tekshiring.",
  };

  // Kirish sahifasi

  String get addProfile => "Profil qo'shish";
  String get slogan => 'Havaskordan grossmeystergacha';
  String get homeTitle => "O'yiningizda nima xato ketganini tushuning";
  String get homeText =>
      "Lichess va Chess.com o'yinlaringiz bepul tahlil qilinadi. Har bir xato oddiy "
      "tilda tushuntiriladi va to'g'ri yurish doskada ko'rsatiladi.";
  String usernameLabel(ChessSite site) => '${site.title} username yoki havola';
  String get usernameInvalid => 'Username yoki profil havolasini kiriting.';
  String get loading => 'Yuklanmoqda...';
  String get showMyGames => "O'yinlarimni ko'rsat";
  String get noPasswordNeeded =>
      "Parol kerak emas: faqat ommaviy o'yinlar o'qiladi.";
  String get homeExample => 'Namuna: endi raqib 1 yurishda mat qila oladi.';

  // O'yinlar ro'yxati va profillar

  String get profileMenu => 'Profil menyusi';
  String get openProfile => 'Ochiq profil';
  String get logOut => 'Profildan chiqish';
  String get logOutAction => 'Chiqish va tozalash';
  String logOutTitle(String username) => '$username profilidan chiqilsinmi?';
  String logOutText({
    required ChessSite site,
    required int analyses,
    required int exercises,
    required int favorites,
    required int imported,
    required bool coach,
    required bool friends,
    required bool analysing,
  }) =>
      '${analysing ? "Hozir ketayotgan tahlil to'xtaydi. " : ''}'
      "Shu profilning qurilmadagi barcha ma'lumoti o'chadi: $analyses ta "
      "tahlil, $exercises ta mashq va $favorites ta sevimli o'yin. "
      "${imported == 0 ? '' : "PGN'dan qo'shgan $imported ta o'yiningiz ham o'chadi. "}"
      "${coach ? "Ustoz bilan o'yinlaringiz ham o'chadi. " : ''}"
      "${friends ? "Do'st uslubidagi raqiblar ham o'chadi. " : ''}"
      "${site.title}'dagi o'yinlaringiz o'z joyida qoladi.";

  /// `Lichess · 120 ta o'yin`. Soni noma'lum bo'lsa, faqat sayt nomi.
  String profileInfo(ChessSite site, int? games) =>
      [site.title, if (games != null) "$games ta o'yin"].join(' · ');
  String get refreshGames => "O'yinlarni yangilash";
  String newGames(int count) =>
      count == 0 ? "Yangi o'yin yo'q." : "$count ta yangi o'yin qo'shildi.";
  String get noGames => "O'yinlar yo'q.";
  String get allGamesLoaded => "Barcha o'yinlar yuklandi.";

  // PGN'dan qo'shilgan o'yinlar

  String get pgnGames => "PGN o'yinlar";
  String get noPgnGamesTitle => "Boshqa joydagi o'yiningiz bormi?";
  String get noPgnGamesText =>
      "Turnirda yoki boshqa saytda o'ynagan o'yiningizni PGN ko'rinishida "
      "qo'shing: u ham tahlil qilinadi va mashqqa aylanadi.";
  String get addPgn => "PGN qo'shish";
  String get addPgnHint =>
      "PGN: shaxmat o'yini yozilgan matn. Uni ko'p sayt va dasturlar fayl "
      "qilib beradi. Bitta faylda bir nechta o'yin bo'lishi mumkin.";
  String get choosePgnFile => 'Fayl tanlash';
  String get pastePgn => 'Yoki PGN matnini shu yerga joylang';
  String get pgnTooBig => "Juda katta: ko'pi bilan 5 MB bo'lishi mumkin.";
  String get pgnFileError => "Faylni o'qib bo'lmadi.";
  String pgnFound(int games) => games == 0
      ? "Qo'shib bo'ladigan o'yin topilmadi."
      : "$games ta o'yin topildi.";
  String pgnUnreadable(int games) => "$games ta o'yinni o'qib bo'lmadi.";
  String pgnUnfinished(int games) =>
      "$games ta o'yinning natijasi yozilmagan. Faqat tugagan o'yin qo'shiladi.";
  String get whoAreYou => 'Siz kimsiz?';
  String get whoAreYouHint =>
      "Faqat shu o'yinchining o'yinlari qo'shiladi, xatolar uning tomonidan "
      'hisoblanadi.';
  String allPlayers(int count) => "Barcha o'yinchilar ($count)";
  String gameCount(int games) => "$games ta o'yin";
  String addGames(int games) =>
      games == 0 ? "O'yinchini tanlang" : "$games ta o'yinni qo'shish";
  String pgnAdded(int games) => games == 0
      ? "Yangi o'yin yo'q: bular oldin qo'shilgan."
      : "$games ta o'yin qo'shildi.";
  String selectedCount(int games) => '$games ta tanlandi';
  String removeGamesTitle(int games) => "$games ta o'yin o'chirilsinmi?";
  String get removeGamesText =>
      "Tahlili va mashqlari ham o'chadi. Qaytarish uchun PGN'ni qayta "
      "qo'shish kerak bo'ladi.";
  String get favoriteGames => "Sevimli o'yinlar";
  String favorites(int count) =>
      count == 0 ? 'Sevimlilar' : 'Sevimlilar ($count)';
  String get addFavorite => "Sevimlilarga qo'shish";
  String get removeFavorite => 'Sevimlilardan olish';
  String get noFavoritesTitle => "Hali sevimli o'yin yo'q";
  String get noFavoritesText =>
      "O'yin yonidagi yulduzchani bosing. O'yin shu yerda turadi, "
      "eski tahlillar tozalanganda ham tahlili o'chmaydi.";

  // Qidirish va saralash

  String get searchHint => 'Raqib yoki debyut';
  String get clearSearch => 'Qidiruvni tozalash';
  String get filterTooltip => 'Saralash va filtr';
  String get removeFilter => 'Olib tashlash';
  String get sortTitle => 'Tartib';
  String gameSort(GameSort sort) => switch (sort) {
    GameSort.newest => 'Avval yangilari',
    GameSort.strongestOpponent => 'Avval kuchli raqiblar',
    GameSort.lowestAccuracy => 'Avval aniqligi past',
  };
  String get resultTitle => 'Natija';
  String gameResult(GameResult result) => switch (result) {
    GameResult.win => won,
    GameResult.draw => drawn,
    GameResult.loss => lost,
  };
  String get sideTitle => 'Mening rangim';
  String playedSide(Side side) => side == Side.white ? white : black;
  String get speedTitle => "O'yin turi";
  String get analysisTitle => 'Tahlil';
  String analysedState(bool analysed) =>
      analysed ? 'Tahlil qilingan' : 'Tahlil qilinmagan';
  String get clearFilter => 'Tozalash';
  String get applyFilter => "Ko'rsatish";
  String foundGames(int found, int total) =>
      "$total ta o'yin ko'rildi, $found tasi mos.";
  String get searchFurther => "Eskiroqlarini ham ko'rish";
  String get noMatches => "Mos o'yin topilmadi.";
  String get noMatchesYet => "Hozircha mos o'yin topilmadi.";
  String get clearAll => 'Qidiruv va filtrni tozalash';

  // O'yin kartasi

  String playerName(ChessPlayer player) => switch (player.aiLevel) {
    final level? => 'Kompyuter ($level-daraja)',
    null => player.name ?? 'Anonim',
  };
  String get won => "G'alaba";
  String get lost => "Mag'lubiyat";
  String get drawn => 'Durang';
  String get notPlayed => "O'ynalmagan";
  String get unrated => 'reytingsiz';
  String moveCount(int count) => '$count yurish';
  String get notAnalysed => 'Hali tahlil qilinmagan';
  String get analyse => 'Tahlil qilish';
  String get gameMenu => "O'yin menyusi";
  String get yourAccuracy => "O'yiningiz aniqligi";

  /// Lichess'ning `speed` maydoni.
  String speed(String speed) => switch (speed) {
    'ultraBullet' => 'UltraBullet',
    'bullet' => 'Bullet',
    'blitz' => 'Blits',
    'rapid' => 'Rapid',
    'classical' => 'Klassik',
    'correspondence' => 'Yozishmali',
    _ => speed,
  };

  /// Lichess'ning `status` maydoni: o'yin qanday tugagani.
  String gameStatus(String status) => switch (status) {
    'mate' => 'mat',
    'resign' => 'taslim',
    'outoftime' => 'vaqt tugadi',
    'timeout' => 'raqib chiqib ketdi',
    'stalemate' => 'pat',
    'draw' => 'durang',
    'aborted' => 'bekor qilingan',
    'noStart' => 'boshlanmagan',
    _ => status,
  };

  // O'yin sahifasi

  String get game => "O'yin";
  String get legendTooltip => 'Belgilar nimani bildiradi?';
  String get more => 'Yana';
  String get flipBoard => 'Doskani aylantirish';
  String get clearAnalysis => "Tahlilni o'chirish";
  String get clearAnalysisTitle => "Tahlil o'chirilsinmi?";
  String get clearAnalysisText =>
      "O'yinning o'zi qoladi, uni istalgan payt qayta tahlil qilish mumkin.";
  String get unreadableGame => "Bu o'yin yurishlarini o'qib bo'lmadi.";
  String startAnalysis(Duration time) =>
      'Tahlilni boshlash (${aboutTime(time)})';
  String deeperAnalysis(Duration time) =>
      'Chuqurroq tahlil (${aboutTime(time)})';
  String get analyseWithStrongEngine => 'Kuchli dvijokda tahlil';
  String analysisLeft(
    Duration time, {
    required bool strong,
    required bool deep,
  }) {
    final name = strong
        ? strongEngine
        : deep
        ? 'Chuqur tahlil'
        : 'Tahlil';
    return '$name: ${aboutTime(time)} qoldi';
  }

  String get stopping => "To'xtayapti...";
  String get deepResultTitle => 'Chuqur tahlil natijasi';
  String get deepResultSame =>
      "Hech narsa o'zgarmadi: oddiy tahlil xulosalari tasdiqlandi.";
  String deepResultSummary({
    required int cancelled,
    required int found,
    required int changed,
  }) {
    final parts = [
      if (cancelled > 0) "$cancelled ta xato bekor bo'ldi",
      if (found > 0) '$found ta yangi xato topildi',
      if (changed > 0) '$changed ta xatoning izohi aniqlashdi',
    ];
    return '${parts.join(', ')}.';
  }

  String get reviewCancelled => 'xato emas ekan';
  String get reviewFound => 'xato ekan';
  String get reviewRegraded => "bahosi o'zgardi";
  String get reviewNewBest => "yaxshiroq yurish boshqa ekan";
  String showMore(int count) => 'Yana $count ta';
  String get previousMove => 'Oldingi yurish';
  String get nextMove => 'Keyingi yurish';
  String keyMoments(int count) =>
      count == 0 ? 'Muhim lahzalar' : 'Muhim lahzalar ($count)';
  String nextMoment(int number, int count) => 'Keyingi lahza ($number/$count)';
  String get gameUnfinished => "O'yin tugagandan keyin tahlil qilinadi.";
  String get variantUnsupported => "Bu shaxmat turi uchun tahlil hali yo'q.";
  String get engineMissing => 'Bu qurilmada Stockfish hali ulanmagan.';
  String get engineFailed =>
      "Tahlil to'xtadi: Stockfish javob bermadi. O'yinni qayta oching.";

  String get calculating => 'Hisoblanmoqda';
  String whiteWinChance(int percent) => 'Oqlarning yutish ehtimoli: $percent%';
  String get chartTitle => "O'yin qanday kechdi (tepa: siz yutyapsiz)";
  String get gameStart => 'Boshlanish';
  String get accuracy => 'Aniqlik';
  String get white => 'Oq';
  String get black => 'Qora';

  // Video

  String get videoTitle => 'Video yasash';
  String get makeVideo => 'Video';
  String get videoMoment => 'Bitta yurish';
  String get videoRange => 'Bir qismi';
  String get videoFull => "To'liq o'yin";
  String get videoOwnLine => "O'z variantimni tuzish";
  String get videoEditLine => "Variantni o'zgartirish";
  String get lineTitle => "O'z variantim";
  String get lineHint =>
      "Doskada ikkala tomon uchun yuring: video shu yurishlardan yasaladi. "
      "Boshlanish joyini pastdagi tugmalar bilan tanlang.";
  String get lineFromStart => "O'yin boshidan";
  String lineFrom(String move) => '$move yurishidan keyin';
  String get lineClear => 'Yurishlarni tozalash';
  String get lineDone => 'Tayyor';
  String get videoVertical => 'Tik';
  String get videoSquare => 'Kvadrat';
  String get videoNames => "O'yinchilar ismi ko'rinsin";
  String get videoWithSound => 'Tovush bilan';
  String get videoSoundHint => 'Tayyor videoda eshitiladi';
  String videoFromTo(String from, String to) => '$from dan $to gacha';
  String videoLength(int seconds) => '$seconds soniya, MP4';
  String get videoCreate => 'Videoni yaratish';
  String videoCreating(int percent) => 'Video tayyorlanmoqda: $percent%';
  String get videoShare => 'Ulashish';
  String get videoSave => 'Saqlash';
  String get videoSaved => 'Galereyaga saqlandi.';
  String get videoSaveUnsupported =>
      "Bu Android'da galereyaga saqlab bo'lmaydi. \"Ulashish\"dan foydalaning.";
  String get videoSaveDenied =>
      "Galereyaga ruxsat yo'q. Uni iPhone sozlamalarida yoqing yoki "
      "\"Ulashish\"dan foydalaning.";
  String get videoInDownloads => 'Video "Yuklanmalar" papkasida.';
  String get videoReveal => "Papkada ko'rsatish";
  String get videoFailed => "Videoni yaratib bo'lmadi. Qayta urinib ko'ring.";
  String get videoMate => 'Mat!';
  String get videoSacrifice =>
      "Dona qurbon qilindi, lekin bu eng kuchli yurish.";

  // Tahlildan oldingi ogohlantirishlar

  String lowBatteryTitle(int percent) => 'Zaryad kam: $percent%';
  String get lowBatteryText =>
      "Tahlil batareyani tez sarflaydi. Quvvatlagichga ulab, keyin davom "
      'ettirgan yaxshi.';
  String get continueAnyway => 'Baribir davom etish';
  String lowStorageTitle(int freeBytes) =>
      'Qurilmada joy kam: ${bytes(freeBytes)} qoldi';
  String get lowStorageText =>
      "Tahlil saqlanmay qolishi mumkin. Keraksiz fayllardan joy bo'shating.";
  String lowStorageClean({
    required int count,
    required int bytes,
    required int kept,
  }) =>
      '$count ta eski tahlilni tozalab, ${this.bytes(bytes)} '
      "bo'shatish mumkin. ${recentKept(kept)}";
  String get cleanAndStart => 'Eskilarini tozalab, boshlash';
  String get startAnyway => 'Baribir boshlash';
  String get strongOfferTitle => 'Kuchliroq dvijok kerakmi?';
  String strongOfferText(int bytes) =>
      'Nozik xatolarni aniqroq topadi. ${this.bytes(bytes)} bir '
      'marta yuklanadi, Wi-Fi tavsiya qilinadi.';
  String get continueWithCurrent => 'Hozirgisi bilan davom etish';

  // Sozlamalar

  String get settings => 'Sozlamalar';
  String get languageTitle => 'Til';
  String get themeTitle => 'Mavzu';
  String themeMode(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Qurilmadagidek',
    ThemeMode.light => "Yorug'",
    ThemeMode.dark => "Qorong'i",
  };
  String get boardTitle => 'Doska rangi';
  String boardTheme(BoardTheme board) => switch (board) {
    BoardTheme.pine => 'Yashil',
    BoardTheme.brown => 'Jigarrang',
    BoardTheme.blue => "Ko'k",
    BoardTheme.purple => 'Binafsha',
    BoardTheme.grey => 'Kulrang',
  };
  String get analysisSettings => 'Tahlil';
  String analysisLevel(AnalysisLevel level) => switch (level) {
    AnalysisLevel.fast => 'Tez',
    AnalysisLevel.normal => "O'rtacha",
    AnalysisLevel.thorough => 'Puxta',
  };
  String analysisLevelHint(Duration time) =>
      "40 yurishli o'yinga ${aboutTime(time)}. Yangi tahlillarga ta'sir "
      'qiladi.';
  String get autoAnalyse => "O'yin ochilganda tahlil o'zi boshlansin";
  String get enginePowerTitle => 'Dvijok kuchi';
  String enginePower(EnginePower power) => switch (power) {
    EnginePower.saver => 'Tejamkor',
    EnginePower.normal => "O'rtacha",
    EnginePower.strong => 'Kuchli',
  };
  String enginePowerHint(EnginePower power) => switch (power) {
    EnginePower.saver =>
      'Kompyuter jim va salqin qoladi, lekin tahlil sayozroq.',
    EnginePower.normal => 'Tahlil paytida boshqa ishlar sekinlashmaydi.',
    EnginePower.strong =>
      'Eng chuqur tahlil. Shu payt kompyuter sekinlashishi mumkin.',
  };
  String get storageHint => 'Saqlangan tahlillar va egallangan joy';
  String get privacyPolicy => 'Maxfiylik siyosati';
  String get privacyPolicyHint => "Ma'lumotlaringiz bilan nima bo'ladi";
  String get sourceCode => 'Manba kodi';
  String get sourceCodeHint => 'Ilova kodi ochiq, GPL-3.0 litsenziyasida';
  String get licenses => 'Litsenziyalar';
  String get licensesHint => 'Stockfish va boshqa ochiq dasturlar';
  String get independentApp =>
      "Patzer2GM mustaqil ilova. Lichess va Chess.com bilan rasmiy aloqasi "
      "yo'q.";
  String linkNotOpened(String link) => "Havolani ochib bo'lmadi: $link";

  // Xotira va kuchli dvijok

  String get storage => 'Xotira';
  String savedAnalyses(String username) => '$username: saqlangan tahlillar';
  String get noSavedAnalyses => "Hali saqlangan tahlil yo'q.";
  String analysesSize(int count, int bytes) =>
      '$count ta tahlil, ${this.bytes(bytes)}';
  String freeSpace(int bytes) =>
      "Qurilmada ${this.bytes(bytes)} bo'sh joy bor.";
  String get cleanOldTitle => 'Eski tahlillar tozalansinmi?';
  String cleanOld(int count) => 'Eskilarini tozalash ($count ta)';
  String recentKept(int count) => 'Oxirgi $count tasi va sevimlilar qoladi.';
  String get cleanAllTitle => 'Barcha tahlillar tozalansinmi?';
  String get cleanAll => 'Hammasini tozalash';
  String cleanText(int count, int bytes) =>
      "$count ta tahlil o'chiriladi, ${this.bytes(bytes)} bo'shaydi. "
      "O'yinlaringiz, sevimlilar va mashqlar qoladi, o'yinlarni qayta "
      'tahlil qilish mumkin.';
  String get clean => 'Tozalash';
  String get strongEngine => 'Kuchli dvijok';
  String strongEngineText(int bytes) =>
      'Chuqur tahlilda nozik xatolarni aniqroq topadi. '
      '${this.bytes(bytes)} joy egallaydi.';
  String get download => 'Yuklash';
  String resumeDownload(String percent) => 'Davom ettirish ($percent)';
  String downloadNoSpace({required int needed, required int free}) =>
      'Joy yetarli emas: ${bytes(needed)} kerak, '
      "${bytes(free)} bo'sh.";
  String get downloadNotSaved =>
      "Faylni saqlab bo'lmadi. Bo'sh joyni tekshiring.";
  String get downloadFailed =>
      "Yuklab bo'lmadi. Internetni tekshirib, davom ettiring.";

  // Yurish izohi kartasi

  String get moveComputing => 'Bu yurish hali hisoblanmoqda...';
  String get overviewRunning =>
      "Stockfish o'yiningizni ko'rib chiqmoqda. Kutmasdan yurishlarni "
      "ko'rishni boshlashingiz mumkin.";
  String get overviewIdle =>
      "Yurishlarni pastdagi tugmalar bilan ko'rib chiqing.";
  String gameSummary({
    required int blunders,
    required int mistakes,
    required int good,
  }) {
    final errors = [
      if (blunders > 0) "$blunders ta qo'pol xato",
      if (mistakes > 0) '$mistakes ta xato',
    ].join(' va ');
    if (errors.isEmpty) {
      return "Zo'r o'yin! Katta xato qilmadingiz"
          "${good > 0 ? ' va $good ta aniq yurish topdingiz' : ''}.";
    }
    return good > 0
        ? 'Siz $good ta aniq yurish topdingiz. $errors ham bor, '
              "ularni birga ko'rib chiqamiz."
        : "Bu o'yinda $errors bor, ularni birga ko'rib chiqamiz.";
  }

  String practiceMistakes(int count) => 'Xatolarni mashq qilish ($count)';

  /// Yurishni kim qilgani.
  String movedBy(String move, {required bool mine}) =>
      '${mine ? 'Siz' : 'Raqib'}: $move';
  String get opponentIdea => "Raqibning g'oyasi";
  String get showOnBoard => "Doskada ko'rsat";
  String get hide => 'Yashirish';
  String get playedBest => "O'yinda aynan shunday yurdingiz";

  /// Kimga tegishli ekani doim aytiladi: [mine] foydalanuvchining yurishi.
  String betterMove({required bool mine}) =>
      mine ? 'Siz uchun yaxshiroq yurish' : 'Raqib uchun yaxshiroq yurish';
  String bestReply({required bool mine}) =>
      mine ? 'Sizning eng kuchli javobingiz' : 'Raqibning eng kuchli javobi';

  /// Telefondagi izoh sahifalarining qisqa nomi.
  String reviewPage(ReviewPage page) => switch (page) {
    ReviewPage.what => 'Izoh',
    ReviewPage.why => 'Nega',
    ReviewPage.better => 'Yaxshisi',
    ReviewPage.reply => 'Javob',
    ReviewPage.tip => 'Maslahat',
  };
  String get whyTitle => "Nega bunday bo'ldi?";
  String get differenceTitle => 'Farqi nimada?';
  String get benefitTitle => 'Nimasi yaxshi?';
  String get alternativeTitle => 'Boshqacha yurilsa-chi?';
  String get rememberTitle => 'Eslab qoling';
  String get winChance => 'Yutish imkoningiz';
  String get turningPoint => "O'yin shu yerda burildi";
  String moveNumber(int number) => '$number-yurish';
  String get playLine => "Doskada o'ynab ko'rsatish";
  String get previewText =>
      "Doskaga qarang: bu taxminiy variant, haqiqiy o'yin emas.";
  String get backToGame => "O'yinga qaytish";
  String bestContinuation({required bool mine}) => mine
      ? "Keyin sizning eng kuchli yurishingiz"
      : "Keyin raqibning eng kuchli yurishi";
  String get noClearIdea => 'Bu yerdagi eng foydali yurish shu.';

  // Belgilar izohi

  String get drawingTitle => "Sichqonchaning o'ng tugmasi";
  String get drawingText =>
      "Bosib torting: chiziq. Bir katakni bosing: doira. Shift qizil, Alt "
      "ko'k, ikkalasi birga sariq chizadi. Chap tugma hammasini tozalaydi.";
  String get legendTitle => 'Bu nimani bildiradi?';
  String get goldLine => 'Oltin chiziq';
  String get goldLineText =>
      "Yurish g'oyasi: nimaga hujum qiladi yoki nimani himoya qiladi";
  String get greenLine => 'Yashil chiziq';
  String get greenLineText => "Siz uchun yaxshiroq bo'lgan yurish";
  String get blueLine => "Ko'k chiziq";
  String get blueLineText =>
      "Eng kuchli javob: siz yurgan bo'lsangiz raqibniki, raqib yurgan "
      "bo'lsa sizniki";
  String get redLine => 'Qizil chiziq va doira';
  String get redLineText =>
      'Xatoning sababi: qaysi dona xavf ostida va unga kim hujum qiladi';
  String get orangeLine => "To'q sariq chiziq";
  String get orangeLineText => "O'yinda siz aslida qilgan yurish";

  // Bo'limlar va asosiy sahifa

  String tab(MainTab tab) => switch (tab) {
    MainTab.home => 'Asosiy',
    MainTab.training => 'Mashq',
    MainTab.play => "O'ynash",
    MainTab.stats => 'Statistika',
    MainTab.settings => settings,
  };
  String get playTitle => "Kim bilan o'ynaysiz?";
  String get playWithCoach => "Ustoz bilan o'ynash";
  String get chooseFriend => "Do'st tanlash";
  String get myMistakes => 'Xatolarim';
  String get previousMistake => 'Oldingi xato';
  String get nextMistake => 'Keyingi xato';
  String get findRightMove => "To'g'risini topish";
  String get unknownPlayer => 'Anonim';
  String against(String name) => "$name bilan o'yinda";

  // Mashq

  String get training => 'Xatolarim ustida mashq';
  String get trainingCardEmpty =>
      "O'yinni tahlil qiling, xatolaringiz shu yerda mashqqa aylanadi.";
  String get trainingCardDone => 'Bugungi mashqlar bajarildi.';
  String trainingCardDue(int count) => '$count ta mashq tayyor';
  String dueParts({required int repeats, required int fresh}) => [
    if (repeats > 0) '$repeats ta takrorlash',
    if (fresh > 0) '$fresh ta yangi',
  ].join(' · ');
  String get startTraining => 'Boshlash';
  String learnedHint(int times) =>
      "Yordamsiz $times marta topilgan mashq o'zlashtirilgan hisoblanadi.";
  String get scheduleTitle => 'Keyingi kunlar';
  String get scheduleHint =>
      "Topilgan mashq borgan sari kechroq qaytadi: shunda esda qoladi.";
  String dayAhead(DateTime date, int days) => days == 1
      ? 'Ertaga'
      : '${date.day}-${_months[date.month - 1].toLowerCase()}';
  String get laterDays => 'Undan keyin';
  String get topicsTitle => "Xato turi bo'yicha";
  String get topicsHint =>
      "Bitta xato faqat bitta turga kiradi. Pastdagi bo'limlarda ham shu xatolarning o'zi, faqat boshqacha saralangan.";
  String get byTime => "Vaqt bo'yicha";
  String get allMistakesDone =>
      'Hozircha hammasini ishladingiz. Takrorlash vaqti kelgani yoki yangi xato shu yerda chiqadi.';
  String get timeTrouble => 'Vaqt tanqisligidagi xatolar';
  String get noExercisesTitle => "Hali mashq yo'q";
  String get noExercisesText =>
      "O'yinlaringizdan birini tahlil qiling. Unda jiddiy xato topilsa, "
      "shu yerda mashq paydo bo'ladi: siz xato qilgan joyda to'g'ri "
      'yurishni topasiz.';
  String get trainingDoneTitle => 'Bugungi mashqlar bajarildi';
  String learned(int count, int total) => "O'zlashtirildi: $count / $total.";
  String get analyseForMore => "Yangi mashq uchun yana o'yin tahlil qiling.";
  String nextTraining(int days) =>
      'Keyingisi ${days <= 1 ? 'ertaga' : '$days kundan keyin'}.';
  String get backToGames => "O'yinlarga qaytish";
  String get practiceAnyway => 'Baribir mashq qilish';
  String restoreRemoved(int count) => 'Olib tashlanganlarni qaytarish ($count)';
  String get allFoundTitle => "Zo'r! Hammasini topdingiz";
  String get sessionOverTitle => "Mashg'ulot tugadi";
  String get removedNotShown => 'Olib tashlangan mashqlar boshqa chiqmaydi.';
  String sessionResult({required int found, required int total}) =>
      '$total ta mashqdan $found tasini birinchi urinishda '
      'topdingiz. Ular ertaga va keyingi kunlarda yana chiqadi: shunda '
      'esda qoladi.';
  String continueTraining(int count) => 'Davom etish (yana $count ta)';
  String get finish => 'Tugatish';

  String get findBetter => 'Yaxshiroq yurishni toping';
  String get findAgain => "Yana bir bor urinib ko'ring";
  String get findNext => "To'g'ri! Endi davomini toping";
  String opponentReplied(String move) => 'Raqib javobi: $move.';
  String youPlayed(String move) => "O'yinda siz: $move";
  String playedInGame(String move) => "O'yinda: $move";
  String repeatedMistake(int games) =>
      "Bu pozitsiyada $games ta o'yinda adashgansiz.";
  String get checking => 'Tekshirilmoqda...';
  String get uncheckedTitle => "Yurishni tekshirib bo'lmadi";
  String get uncheckedText =>
      'Dvijok javob bermadi. Bu xato hisoblanmaydi: qayta urinib '
      "ko'ring yoki javobni oching.";
  String get correct => "To'g'ri!";
  String get opponentThinking => 'Raqib javob beryapti...';
  String get sameMistake => "Bu o'yindagi xatoning o'zi";
  String get notGoodMove => 'Bu yurish yaxshi emas';
  String get strongerExists => 'Bundan kuchliroq yurish bor.';
  String get rightAnswer => "To'g'ri javob";
  String get alsoGood => 'Bu ham yaxshi yurish!';
  String get foundMate => 'Mat! Barakalla!';
  String get foundBest => 'Barakalla, topdingiz!';
  String strongest(String move) => 'Eng kuchlisi: $move.';
  String get youWhite => 'Siz oqlarda';
  String get youBlack => 'Siz qoralarda';
  String opponent(String name) => 'raqib $name';
  String get hint => 'Maslahat';
  String get mateHere => 'Bu yerda mat bor!';
  String get showAnswer => "Javobni ko'rsat";
  String get showContinuation => "Davomini ko'rsat";
  String get next => 'Keyingi';
  String get finishSession => 'Yakunlash';
  String get removeExercise => 'Bu mashq kerak emas';
  String get removeExerciseTitle => 'Mashq olib tashlansinmi?';
  String get removeExerciseText =>
      'U boshqa chiqmaydi. Keyin mashqlar tugagan sahifadan '
      'qaytarishingiz mumkin.';
  String get remove => 'Olib tashlash';

  // Bir nechta o'yin tahlili

  String batchTile(int count) => "$count ta o'yin tahlili";
  String get batchTileText => 'Hammasi birdaniga';
  String get choosingGames => "O'yinlar qidirilmoqda...";
  String get batchTitle => "Qaysi o'yinlar tahlil qilinsin?";
  String latestGames(int count) => "Oxirgi $count ta o'yin";
  String get latestGamesText =>
      "Tavsiya qilinadi: statistika haqiqiy o'yiningizni ko'rsatadi.";
  String latestLosses(int count) => "Oxirgi $count ta mag'lubiyat";
  String get latestLossesText =>
      "Nega yutqazayotganingizni ko'rsatadi. Statistika odatdagidan "
      "yomonroq chiqadi.";
  String get chooseManually => "O'zim tanlayman";
  String chooseManuallyText(int count) =>
      "Ro'yxatdan $count tagacha o'yin belgilaysiz.";
  String batchNote({required bool continues}) => continues
      ? "Tahlil qilingan o'yinlar qayta hisoblanmaydi. Ilovadan chiqsangiz "
            'ham tahlil davom etadi.'
      : "Tahlil qilingan o'yinlar qayta hisoblanmaydi. Tahlil paytida ilova "
            'ochiq tursin.';
  String get nothingToAnalyse => "Tahlil qilinmagan mos o'yin topilmadi.";
  String selectionHint(int count) =>
      "Tahlil uchun $count tagacha o'yinni belgilang. Tahlil qilinganlari "
      'xira turadi.';
  String selected(int count, int max) => '$count / $max tanlandi';
  String batchProgress(int done, int total) =>
      "Tahlil: $done / $total o'yin tayyor";
  String batchLeft(Duration time) =>
      "${aboutTime(time)} qoldi. O'yinlarni ko'rib turishingiz mumkin.";
  String get batchWaiting =>
      "To'xtab turibdi: Stockfish hozir boshqa sahifada band.";
  String batchPaused(int done, int total) =>
      "Tahlil to'xtagan: $done / $total tayyor";
  String get batchPausedText => "Tayyor o'yinlar saqlangan.";
  String continueBatch(int left) => "Qolgan $left ta o'yinni davom ettirish";
  String leaveBatchTitle(int done, int total) =>
      'Tahlil ketyapti: $done / $total tayyor';
  String get leaveBatchText =>
      "Boshqa profilga o'tilsa, tahlil to'xtaydi. Shu profilga qaytganingizda "
      'qolganini davom ettirishingiz mumkin.';
  String get leaveBatch => "To'xtatib, o'tish";
  String batchDone(int count) => "$count ta o'yin tahlil qilindi";
  String get batchDoneText =>
      "Eng ko'p qaysi xatoni qilayotganingizni ko'ring va mashq qiling.";
  String get showStats => "Statistikani ko'rish";
  String get batchFailed => "Tahlil to'xtadi";
  String batchFailedText(int done, int total) =>
      "Stockfish javob bermadi. $total ta o'yindan $done tasi tayyor, "
      'qolganini davom ettirish mumkin.';

  // Ilovadan chiqilgandagi bildirishnoma

  /// Android sozlamalarida bildirishnoma turi nomi.
  String get workChannel => 'Tahlilning borishi';
  // Qisqa bo'lsin: yonida qolgan vaqt ham turadi.
  String get workGame => "O'yin tahlili";
  String workBatch(int number, int total) => 'Tahlil: $number / $total';
  String workLeft(Duration time) => '${aboutTime(time)} qoldi';
  String get workGameDone => "O'yin tahlil qilindi";
  String get workGameDoneText => "Natijani ko'rish uchun bosing.";
  String get workPaused => "Tahlil to'xtadi";
  String get workPausedText => 'Davom ettirish uchun ilovani oching.';

  // Xatolar statistikasi

  /// `4,2`
  static String _decimal(double value) =>
      value.toStringAsFixed(1).replaceFirst('.', ',').replaceFirst(',0', '');

  // Do'st uslubidagi raqib

  String get friendsTitle => "Do'st uslubidagi raqib";
  String get friendsIntro =>
      "Do'stingizning ochiq o'yinlaridan debyutlari va kuchi o'rganiladi. "
      "Keyin uning uslubida o'ynaydigan raqib bilan mashq qilasiz.";
  String get friendsPrivacy =>
      "Faqat ochiq o'yinlar olinadi va ular shu qurilmada qoladi.";
  String get addFriend => "Do'st qo'shish";
  String get add => "Qo'shish";
  String get frequentOpponents => "Ko'p o'ynagan raqiblaringiz";
  String friendsFull(int max) =>
      "Ko'pi bilan $max ta do'st saqlanadi. Yangisi uchun birini o'chiring.";
  String get noFriendGames =>
      "Bu o'yinchining oddiy shaxmatdan ochiq o'yini topilmadi.";
  String friendStyle(String name) => '$name uslubida';
  String friendBasis(int games, int mutual) =>
      "$games ta ochiq o'yinidan o'rganildi"
      "${mutual > 0 ? ", $mutual tasi siz bilan" : ''}.";
  String studying(int percent) => "Kuchi o'rganilmoqda: $percent%";
  String get studyingNote =>
      "Hozir ham o'ynash mumkin: debyutlari tayyor, kuchi esa hozircha "
      "o'rtacha havaskornikidek.";
  String get studyWaiting => "Kuchini o'rganish navbat kutmoqda";
  String get studyLowBattery =>
      "Zaryad kam: kuchini o'rganish to'xtab turibdi.";
  String get studyFailed => "Kuchini o'rganib bo'lmadi.";
  String get continueStudy => 'Davom ettirish';
  String get likenessTitle => "Nimasi o'xshaydi?";
  String get likenessOpening =>
      "Debyuti: o'yinlarida uchragan holatlarda aynan o'zi qilgan yurishlar.";
  String get likenessStrength =>
      "Kuchi: xatolari uningdek tez-tez va uningdek katta.";
  String get likenessRest =>
      "Qolgani taxminiy: notanish holatda u emas, uning kuchidagi oddiy odam "
      "o'ynagandek bo'ladi.";
  String get coachWarns => 'Ustoz ogohlantirib tursin';
  String get coachWarnsText =>
      "Xato qilsangiz, ustoz to'xtatib aytadi. Raqib esa xatoyingizni "
      "ko'rmay qolishi ham mumkin.";
  String get weakOpenings => 'Qiynaladigan debyutlari';
  String get weakOpeningsHint =>
      "Odatdagidan kam ochko olgan. Shu joydan boshlab o'ynab ko'ring.";
  String get noWeakOpenings =>
      "Yaqqol zaif debyuti topilmadi: hammasida natijasi deyarli bir xil.";
  String weakOpening(Side side, int games, int percent) =>
      "${side == Side.white ? 'Oqlarda' : 'Qoralarda'} · $games ta o'yin · "
      '$percent% ochko';
  String get play => "O'ynash";
  String get friendPhasesHint => 'Har 100 yurishida nechta jiddiy xato';
  String get friendMistakes => 'Qanday xatolar qiladi';
  String friendMistakesBasis(int moves) =>
      "O'yinlaridan tanlab olingan $moves ta yurish bo'yicha";
  String get removeFriend => "Do'stni o'chirish";
  String removeFriendTitle(String name) => "$name o'chirilsinmi?";
  String get removeFriendText =>
      "Undan o'rganilgani va uning uslubidagi raqib bilan o'yinlaringiz shu "
      "qurilmadan o'chadi.";
  String friendMoved(String name, String move) => '$name yurishi: $move.';
  String friendHistory(int same, int all) => all == 1
      ? "O'yinlarida bu holat bir marta uchragan va aynan shunday yurgan."
      : same == all
      ? "O'yinlarida bu holatda doim shunday yurgan ($all marta)."
      : "O'yinlarida bu holatda $all martadan $same marta shunday yurgan.";
  String get friendImprovised =>
      "Bu holat o'yinlarida uchramagan, shuning uchun taxminiy yurdi.";
  String friendThinking(String name) => "$name o'ylayapti...";
  String friendBeaten(String name) =>
      "Barakalla! $name uslubidagi raqibni yengdingiz.";
  String strongestReply(String move) => 'Eng xavfli javob: $move.';

  // Ustoz bilan o'yin

  String get coachGame => "Ustoz bilan o'yin";
  String get coachIntro =>
      "Kompyuter to'liq kuchda o'ynaydi, lekin xato qilsangiz, jazolashdan "
      "oldin nima qilmoqchiligini aytadi. Yurishni qaytarib, qayta o'ylab "
      "ko'rasiz. To'g'ri yurishni faqat o'zingiz so'rasangiz ko'rsatadi.";
  String get coachSide => "Qaysi rangda o'ynaysiz?";
  String get whiteSide => 'Oqlar';
  String get blackSide => 'Qoralar';
  String get randomSide => "Farqi yo'q";
  String get startGame => "O'yinni boshlash";
  String get yourMove => 'Sizning navbatingiz';
  String get coachThinking => "O'ylayapman...";
  String get coachFirstMove => "O'yinni siz boshlaysiz.";
  String coachMoved(String move) => 'Mening yurishim: $move.';

  /// [chance]: foydalanuvchi yutuqli yurishni ko'rmadi, xavf esa yo'q.
  String warningTitle({required bool chance}) =>
      chance ? 'Shoshilmang!' : "To'xtang!";
  String get rethink => "Qayta o'ylayman";
  String get insist => 'Baribir yuraman';
  String get findAnother => 'Boshqa yurish toping';
  String get help => 'Yordam';
  String get showMove => "Yurishni ko'rsating";
  String coachAdvice(String move) => "Kuchli yurish: $move.";
  String get whyWrong => 'Nega xato?';
  String get seeWhy => "Nega? Doskada ko'ring";
  String lineStart(String move) =>
      "Sizning yurishingiz: $move. Buning oqibatini qadam-baqadam ko'ramiz.";
  String yourBestReply(String move) => 'Eng yaxshi javobingiz: $move.';
  String get piecesLost => "Yo'qotdingiz";
  String get piecesTaken => 'Oldingiz';
  String chanceChange(int before, int after) =>
      'Yutish ehtimolingiz: $before% → $after%';
  String get nextStep => 'Keyingi qadam';
  String get stepBack => 'Orqaga';
  String get understood => 'Tushundim';

  /// Ustoz tilidan: "men" kompyuter.
  String standing(Advantage advantage) => switch (advantage) {
    Advantage.winning => 'Siz yutyapsiz',
    Advantage.better => 'Ustunlik sizda',
    Advantage.equal => 'Kuchlar teng',
    Advantage.worse => 'Ustunlik menda',
    Advantage.losing => 'Men yutyapman',
  };
  String get territoryMap => 'Hududlar';
  String get yourSquares => 'Sizniki';
  String get mySquares => 'Meniki';
  String get lostSquares => 'Boy berilgan';
  String get changeSinceTurn =>
      "O'ngdagi raqam: oldingi navbatingizdan beri "
      "o'zgarish";
  String get changeSinceMistake =>
      "O'ngdagi raqam: xato yurishdan oldingiga "
      "nisbatan o'zgarish";
  String factor(Factor factor) => switch (factor) {
    Factor.material => 'Donalar',
    Factor.territory => 'Hudud',
    Factor.center => 'Markaz',
    Factor.activity => 'Faollik',
    Factor.kingDanger => 'Shohga xavf',
  };
  String factorMeaning(Factor factor) => switch (factor) {
    Factor.material =>
      'Donalar qiymati: piyoda 1, ot va fil 3, rux 5, farzin 9. Eng muhim '
          "ustunlik: ko'p donasi bor tomon almashib borib ham yutadi.",
    Factor.territory =>
      "Nechta katakni nazorat qilasiz. Hududi ko'p tomonning donalariga joy "
          'keng, raqibiniki esa siqilib qoladi.',
    Factor.center =>
      "O'rtadagi to'rt katakdan (d4, e4, d5, e5) nechtasi sizniki. Markazdan "
          'donalar doskaning istalgan tomoniga tez yetadi.',
    Factor.activity =>
      'Donalaringiz nechta xavfsiz katakka bora oladi. Burchakda qamalgan '
          "dona bor bo'lsa ham, jangda qatnashmaydi.",
    Factor.kingDanger =>
      "Shohning atrofidagi nechta katakni raqib nazorat qiladi. Kam bo'lgani "
          "yaxshi: ko'paysa, mat xavfi ortadi.",
  };
  String get aboutAdvantage => 'Ustunlik nima?';
  String get advantageIntro =>
      "Shaxmatda ustunlik faqat donalar soni emas. U bir necha narsadan "
      "yig'iladi, birini boy berib, boshqasini yutish mumkin.";
  String get barTitle => 'Doska yonidagi ustun';
  String get barText =>
      "Oq qismi qancha baland bo'lsa, oqlar shuncha ustun. Bu eng ishonchli "
      "umumiy baho: kompyuter ko'p yurish oldinga hisoblab chiqaradi. "
      "Quyidagi sanoqlar esa uning sababini tushunishga yordam beradi, "
      "shuning uchun ular ba'zan ustun bilan mos kelmaydi.";
  String get territoryMapText =>
      "Doskada ko'k kataklar sizniki, qizillari meniki. Katak uni arzonroq "
      "dona bilan urgan tomonniki, teng bo'lsa ko'proq dona bilan urganniki. "
      "Bo'yalmagan katak bahsli. Chiziqli qizil katakni xato yurishdan keyin "
      "boy bergansiz.";
  String get youTitle => 'Siz';

  /// Kompyuter, ustoz tilidan.
  String get meTitle => 'Men';

  /// O'yinni to'xtatmaydigan, lekin yaxshisi bor yurish.
  String get opponentTitle => 'Raqib';
  String get slipNote =>
      "Oxirgi yurishingiz biroz sust bo'ldi, yaxshirog'i bor edi.";
  String get costlyNote => "Shu yerda eng ko'p yo'qotgan edingiz.";
  String get takeBack => 'Yurishni qaytarish';
  String get youWon => 'Siz yutdingiz!';
  String get youLost => 'Mat';
  String get gameDrawn => 'Durang';
  String get youWonText => "Barakalla! To'liq kuchdagi kompyuterni yengdingiz.";
  String get youLostText =>
      "Yurishni qaytarib, boshqa yo'l qidirib ko'rsangiz bo'ladi.";
  String drawText(CoachEnd end) => switch (end) {
    CoachEnd.stalemate => "Pat: yurish qolmadi, lekin shoh kisht ostida emas.",
    CoachEnd.repetition => 'Bir xil holat uch marta takrorlandi.',
    CoachEnd.fiftyMoves =>
      '50 yurish davomida dona olinmadi va piyoda surilmadi.',
    _ => "Mat qilish uchun donalar yetmaydi.",
  };
  String warningCount(int count) =>
      count == 0 ? "Tanbehsiz o'ynadingiz." : 'Tanbehlar: $count ta.';
  String get whyThisMove => 'Nega bunday yurdingiz?';
  String get noSpecialReason =>
      "Aniq zarba yo'q: donalarimni asta-sekin yaxshiroq joylashtiryapman.";
  String get declinedTitle => 'Ahvol asta yomonlashdi';

  /// [move]: so'nggi yurishlardan eng ko'p yo'qotilgani.
  String declinedText(int move) =>
      "Katta xato bo'lmadi, lekin mayda noaniqliklar yig'ilib qoldi. "
      "So'nggi yurishlardan eng ko'p zarari $move-yurishda bo'ldi. O'shanga "
      "qaytib, yaxshirog'ini topib ko'rasizmi?";
  String get goBackThere => "O'sha yerga qaytish";
  String get playOn => 'Davom etaman';
  String get coachContinues => 'Shu yerdan davom etamiz.';
  String get unfinishedGame => "Tugamagan o'yin bor";
  String resumeGame(int move) => 'Davom ettirish ($move-yurish)';
  String get newGameTitle => "Yangi o'yin boshlansinmi?";
  String get newGameText =>
      "Tugamagan o'yiningiz o'chadi. Undagi xatolardan yasalgan mashqlar "
      'qoladi.';
  String pastCoachGames(int count) => "Oldingi o'yinlar ($count)";
  String get playFromHere => "Shu yerdan ustoz bilan o'ynash";
  String get newGame => "Yangi o'yin";
  String get coachFailed => 'Dvijok javob bermadi. Qayta urinib ko\'ring.';
  String get playAgain => "Yana o'ynash";

  // O'yinlar ro'yxati tepasi
  String get statsTileTitle => 'Statistika';
  String statsTile(int games) =>
      games == 0 ? "Hali bo'sh" : "$games ta o'yin asosida";
  String get noStatsTitle => "Hali statistika yo'q";
  String get noStatsText =>
      "Bir nechta o'yinni tahlil qiling. Shunda qaysi xatoni ko'p "
      'qilayotganingiz shu yerda chiqadi.';
  String get chooseGames => "O'yinlarni tanlash";
  String statsBasis(int games, int mistakes) =>
      "$games ta tahlil qilingan o'yin, $mistakes ta jiddiy xato";
  String fewGames(int needed) =>
      "Hali o'yin kam. Ishonchli xulosa uchun kamida $needed ta o'yin tahlil "
      'qiling.';
  String mostlyLosses(int losses, int games) =>
      "$games ta o'yindan $losses tasi mag'lubiyat, shuning uchun natija "
      'odatdagi darajangizdan yomonroq chiqqan.';
  String get mainWeakness => 'Avval shu xatoni tuzating';
  String mistakesOfTotal(int count, int total) =>
      '$total ta xatodan $count tasi';
  String practiceKind(int count) => 'Mashq qilish ($count)';
  String get noMistakes => "Zo'r! Bu o'yinlarda jiddiy xato topilmadi.";
  String lastGames(int games) => "Oxirgi $games ta o'yinda";
  String get averageAccuracy => "O'rtacha aniqlik";
  String get mistakesPerGame => "Har o'yinda xato";
  String perGame(double value) => '${_decimal(value)} ta';
  String percent(double value) => '${value.round()}%';
  String before(String value, int games) => "Oldingi $games ta o'yinda: $value";
  String progressLater(int games) =>
      "O'sishingiz $games ta o'yin tahlil qilingach ko'rinadi.";
  String get mistakeKinds => 'Xato turlari';
  String get mistakeKindsHint => "Mashq qilish uchun turini bosing.";
  String get phases => "O'yinning qaysi qismida";
  String get phasesHint => 'Har 100 yurishingizda nechta jiddiy xato';
  String phase(GamePhase phase) => switch (phase) {
    GamePhase.opening => "O'yin boshi",
    GamePhase.middlegame => "O'yin o'rtasi",
    GamePhase.endgame => 'Oxirgi qismi',
  };
  String get mistakesTab => 'Xatolar';
  String get openingsTab => 'Debyutlar';
  String openingsAs(Side side) =>
      side == Side.white ? 'Oqlar bilan' : 'Qoralar bilan';
  String openingsBasis(int games, {bool imported = false}) =>
      "${imported ? "$games ta o'yiningizdagi debyutlar, PGN'dan qo'shilganlari bilan." : "Oxirgi $games ta o'yiningizdagi debyutlar."} O'yinlarini ko'rish uchun "
      'bosing.';
  String get noOpeningsTitle => "Debyutlar topilmadi";
  String openingResults({
    required int wins,
    required int draws,
    required int losses,
  }) => [
    if (wins > 0) "$wins ta g'alaba",
    if (draws > 0) '$draws ta durang',
    if (losses > 0) "$losses ta mag'lubiyat",
  ].join(' · ');
  String openingDetails(double? accuracy, int? firstMistake) => [
    if (accuracy != null) 'aniqlik ${percent(accuracy)}',
    if (firstMistake != null) 'birinchi xato odatda $firstMistake-yurishda',
  ].join(' · ');
  String get littleData => "ma'lumot kam";
  String get mistakesByGame => "O'yinma-o'yin xatolar";
  String gameStats(DateTime date, int mistakes, double? accuracy) => [
    day(date),
    '$mistakes ta xato',
    if (accuracy != null) 'aniqlik ${percent(accuracy)}',
  ].join(' · ');
  String get older => 'Eskiroq';
  String get newer => 'Yangi';

  // Yangiliklar

  String get news => 'Yangiliklar';
  String get newsHint => "Ilovadagi o'zgarishlar va e'lonlar";
  String get noNews => "Hali yangilik yo'q";
  String get noNewsText => 'Yangi imkoniyatlar chiqqanda shu yerda yozamiz.';
  String get newsFailed => 'Yangiliklar yuklanmadi';
  String get newsFailedText => "Internetni tekshirib, qayta urinib ko'ring.";

  // Masofaviy sozlamalar

  String get updateTitle => "Yangi versiya bor";
  String get updateAction => "Yangilash";
  String get updateRequiredTitle => "Yangilash kerak";
  String get updateRequiredText =>
      "Ilovaning bu versiyasi endi ishlamaydi. Yangisini o'rnating: tahlillaringiz va mashqlaringiz joyida qoladi.";
  String get featureOffTitle => "Vaqtincha ishlamayapti";
  String get featureOffText => "Bu bo'limni tuzatyapmiz. Tez orada qaytadi.";

  // Statistika va fikrlar

  String get consentTitle => "Ilovani yaxshilashga yordam berasizmi?";
  String get consentText =>
      "Rozi bo'lsangiz, ilova qaysi bo'limlar ochilgani, tahlil va darslar tugatilgani, qaysi yangiliklar ko'rilgani hamda yuz bergan xatoliklarni yuboradi. Shunda nimani tuzatish kerakligini va yangiliklar necha kishiga yetganini bilamiz.";
  String get consentNever =>
      "Username, o'yinlaringiz va kimligingiz hech qachon yuborilmaydi.";
  String get consentLater =>
      "Istalgan payt sozlamalarda o'zgartirasiz. O'chirsangiz, yuborilganlari ham o'chiriladi.";
  String get consentAccept => "Roziman";
  String get consentDecline => "Yo'q";
  String get statisticsSwitch => "Statistika va xatoliklarni yuborish";
  String get statisticsSwitchHint =>
      "Username va o'yinlaringiz yuborilmaydi. O'chirsangiz, serverdagilari ham o'chadi";
  String get feedback => "Fikr bildirish";
  String get feedbackHint => "Taklif yoki muammoni bizga yozing";
  String get feedbackText => "Xabaringiz";
  String get feedbackContact => "Aloqa uchun (ixtiyoriy)";
  String get feedbackContactHint =>
      "Javob kutsangiz, email yoki Telegram yozing";
  String get feedbackSend => "Yuborish";
  String get feedbackSent => "Rahmat, xabaringiz yetib keldi";
  String get feedbackFailed =>
      "Yuborilmadi. Internetni tekshirib, qayta urinib ko'ring.";
  String feedbackKind(FeedbackKind kind) => switch (kind) {
    FeedbackKind.problem => "Muammo",
    FeedbackKind.idea => "Taklif",
    FeedbackKind.other => "Boshqa",
  };
  String feedbackIncludes(String system, int build) =>
      "Xabar bilan birga ilova tili, versiyasi va tizim nomi yuboriladi: $system, versiya $build.";

  // Boshqotirmalar

  String get puzzles => 'Boshqotirmalar';
  String get puzzlesHint =>
      "Vilka, mat, bog'lash: mavzu va darajangizga qarab.";
  String get puzzleTopics => 'Mavzular';
  String get dailyPuzzle => 'Kun boshqotirmasi';
  String get dailyPuzzleDone => 'Bugungisi tugadi. Ertaga yangisi chiqadi.';
  String get findWinning => 'Eng kuchli yurishni toping';
  String get puzzleWrong => 'Bu yurish emas';
  String get puzzleWrongText =>
      "Raqib bunga qanday javob berishini o'ylab, boshqasini qidiring.";
  String puzzlesSolved(int solved, int total) =>
      '$total tadan $solved tasi yechildi';
  String puzzleRating(int rating) => 'Reyting: $rating';
  String sideToMove(Side side) =>
      side == Side.white ? 'Oqlar yuradi' : 'Qoralar yuradi';
  String puzzleLevel(PuzzleLevel level) => switch (level) {
    PuzzleLevel.easy => 'Oson',
    PuzzleLevel.medium => "O'rta",
    PuzzleLevel.hard => 'Qiyin',
  };

  /// Mavzuning nomi va bir gapda nimaligi.
  (String, String) puzzleTheme(PuzzleTheme theme) => switch (theme) {
    PuzzleTheme.mateIn1 => ('Bir yurishda mat', "Shohga darhol mat qo'ying."),
    PuzzleTheme.mateIn2 => (
      'Ikki yurishda mat',
      'Birinchi yurishingizdan keyin raqib nima qilsa ham, ikkinchisi mat.',
    ),
    PuzzleTheme.mateIn3 => (
      'Uch yurishda mat',
      "Mat uchinchi yurishingizda keladi, raqibda najot yo'q.",
    ),
    PuzzleTheme.backRankMate => (
      'Oxirgi qatorda mat',
      "Shohni o'z piyodalari to'sib qo'ygan, oxirgi qatordan mat keladi.",
    ),
    PuzzleTheme.hangingPiece => (
      'Himoyasiz dona',
      'Raqibning himoyasiz qolgan donasini oling.',
    ),
    PuzzleTheme.fork => (
      'Vilka',
      "Bitta dona birdan ikki yoki undan ko'p donaga hujum qiladi.",
    ),
    PuzzleTheme.pin => (
      "Bog'lash",
      "Dona qimirlasa, orqasidagi qimmatrog'i ochilib qoladi.",
    ),
    PuzzleTheme.skewer => (
      'Orqadagini olish',
      'Oldindagi qimmat dona qochadi, orqasidagisi sizniki.',
    ),
    PuzzleTheme.discoveredAttack => (
      'Ochilgan hujum',
      "Bir dona chetlanadi va orqasidagisiga hujum yo'li ochiladi.",
    ),
    PuzzleTheme.deflection => (
      "Chalg'itish",
      "Himoyachi o'z joyidan ketishga majbur qilinadi.",
    ),
    PuzzleTheme.trappedPiece => (
      'Tuzoqqa tushgan dona',
      'Dona qochadigan xavfsiz katak qolmaydi.',
    ),
    PuzzleTheme.promotion => (
      'Piyodani aylantirish',
      'Piyodani oxirgi qatorga yetkazing.',
    ),
    PuzzleTheme.sacrifice => (
      'Qurbon',
      "Dona berib, evaziga ko'prog'ini oling.",
    ),
  };

  // O'yinni boshlash

  String get startOfGame => "O'yinni boshlash";
  String get startOfGameHint =>
      "Asosiy qoidalar va mashhur debyutlar: har yurish nega qilinishi bilan.";
  String startOfGameProgress(int learned, int total) =>
      "$total tadan $learned tasi o'rganildi";
  String get openingRulesTitle => 'Asosiy qoidalar';
  String get openingRulesHint =>
      "Ular har qanday debyutda ishlaydi, yurishlarni yodlamasangiz ham.";
  String get openingRulesOpen => "Qoidalarni ko'rish";
  String get withWhite => 'Oqlar bilan';
  String get withBlack => 'Qoralar bilan';
  String get openingLearned => "O'rganildi";
  String get whyThisWay => 'Nega shunday boshlanadi?';
  String get openingPlan => 'Keyingi reja';
  String get openingCareful => "Ehtiyot bo'ling";
  String get startLesson => 'Darsni boshlash';
  String get previous => 'Oldingi';
  String get tryYourself => "O'zingiz o'ynang";
  String get backToLesson => 'Darsga qaytish';
  String get yourLessonMove => 'Sizning yurishingiz';
  String get opponentReplies => 'Raqib javob beradi';
  String get repeatLesson =>
      'Darsdagi yurishlarni takrorlang, raqib uchun ilova yuradi.';
  String get notLessonMove => 'Bu darsdagi yurish emas';
  String get notLessonMoveText =>
      "U ham yomon bo'lmasligi mumkin, lekin hozir shu debyutni o'rganyapmiz. Qayta urinib ko'ring yoki maslahat oling.";
  String get openingDone => 'Debyut tayyor!';
  String get openingDoneText =>
      "Yurishlarni oxirigacha to'g'ri topdingiz. Raqib boshqacha yursa, asosiy qoidalarga tayaning.";

  // Endshpil darslari

  String get endgames => "O'yinni yakunlash";
  String get endgamesHint =>
      "Yutuqni oxiriga yetkazish va yomon holatni durangga olib chiqish. Har dars oxirida Stockfish'ga qarshi o'ynaysiz.";
  String get endgamesCardHint =>
      "Mat qo'yish, piyodani farzin qilish va durangni saqlash.";
  String get mainIdea => 'Asosiy g\'oya';
  String endgameGoal(EndgameGoal goal) => switch (goal) {
    EndgameGoal.mate => 'Mat qo\'ying',
    EndgameGoal.win => 'Yutib oling',
    EndgameGoal.draw => 'Durangni saqlang',
  };
  String get playEngine => "Stockfish'ga qarshi o'ynang";
  String get endgameFreeMoves =>
      "Darsdagi yurishlarni aynan takrorlash shart emas: natijani saqlaydigan har qanday yurish to'g'ri.";
  String endgameHold(int played, int total) =>
      "Yana ${total - played} yurish chidang.";
  String get checkingMove => 'Dvijok o\'ylayapti';
  String endgameReplied(String move) => 'Raqib javobi: $move.';
  String get stalemateSlip =>
      'Pat! Raqibda yurish qolmadi va shoh ostida emas, bu durang. Yurish qaytarildi, boshqasini toping.';
  String get winSlip =>
      "Bu yurishdan keyin raqib durang qila oladi. Yurish qaytarildi, boshqasini toping.";
  String get drawSlip =>
      "Bu yurishdan keyin raqib yutadi. Yurish qaytarildi, boshqasini toping.";
  String get endgameDrawn => "Durang bo'lib qoldi";
  String get endgameDrawnText =>
      "Holat uch marta takrorlandi yoki 50 yurish ichida natija bo'lmadi. Rejani eslab, boshidan urinib ko'ring.";
  String endgameDone(EndgameGoal goal) => goal == EndgameGoal.draw
      ? 'Durang saqlandi!'
      : goal == EndgameGoal.mate
      ? 'Mat!'
      : "Yutuq qo'lda!";
  String endgameDoneText(int moves) =>
      "Buni Stockfish'ga qarshi $moves yurishda uddaladingiz. Bir necha kundan keyin yana o'ynab ko'ring, shunda esda qoladi.";

  // Vaqt sarfi

  String get timeUse => "Vaqtni qanday sarflaysiz";
  String get timeUseHint =>
      "10-yurishdan keyingi har 100 yurishingizda nechta jiddiy xato. Mashq qilish uchun bosing.";
  String pace(Pace pace) => switch (pace) {
    Pace.rushed => 'Shoshib yurganda',
    Pace.normal => 'Odatdagi sur\'atda',
    Pace.long => 'Uzoq o\'ylaganda',
    Pace.low => 'Vaqt tugay deganda',
  };
  String rushedMistakes(int count, int total) =>
      "$total ta xatodan $count tasi vaqt yetarli bo'la turib shoshganda qilingan.";
  String paceAdvice(Pace? worst) => switch (worst) {
    Pace.rushed => "Shoshganda ko'proq xato qilasiz. Yurishdan oldin raqib nimaga hujum qilayotganini tekshiring.",
    Pace.long => "Uzoq o'ylagan yurishlaringizda ham xato ko'p. 2-3 ta yurishni tanlab, faqat shularni solishtiring.",
    Pace.low => "Xatolar vaqt tugay deganda ko'payadi. O'yin o'rtasida tezroq qaror qilib, oxiriga vaqt qoldiring.",
    _ => "Hozircha sur'at xatolar soniga sezilarli ta'sir qilmayapti.",
  };
  String get longThinks => "Eng ko'p vaqt ketgan yurishlar";
  String get longThinksHint => "O'yinni ochish uchun bosing.";
  String longThink(DateTime date, int number, String san) =>
      '$number-yurish $san · ${day(date)}';
  String thinkTime(Duration time) => time.inSeconds < 60
      ? '${time.inSeconds} soniya'
      : '${time.inMinutes} daq ${time.inSeconds % 60} s';
  String longThinkNote({
    required double share,
    required bool isMistake,
    required bool ranLow,
  }) => [
    "vaqtning ${(100 * share).round()} foizi",
    if (isMistake) 'baribir xato',
    if (ranLow) 'keyin vaqt yetmadi',
  ].join(' · ');
  String get gameNotLoaded => "O'yinni yuklab bo'lmadi. Internetni tekshiring.";
}
