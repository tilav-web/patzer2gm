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
import 'coach_strings_ru.dart';
import 'strings.dart';

/// `1 ошибка`, `2 ошибки`, `5 ошибок`, `21 ошибка`: son va unga mos so'z.
String ruCount(int count, String one, String few, String many) =>
    '$count ${ruPlural(count, one, few, many)}';

/// [count] ga mos so'z, sonning o'zisiz.
String ruPlural(int count, String one, String few, String many) {
  final tens = count % 100, units = count % 10;
  if (tens >= 11 && tens <= 14) return many;
  return switch (units) {
    1 => one,
    2 || 3 || 4 => few,
    _ => many,
  };
}

/// Ekranlardagi barcha matnlar, ruscha.
class RuStrings implements Strings {
  const RuStrings();

  @override
  AppLanguage get language => AppLanguage.ru;

  @override
  CoachStrings get coach => const RuCoachStrings();

  static String _games(int count) =>
      ruCount(count, 'партия', 'партии', 'партий');
  static String _exercises(int count) =>
      ruCount(count, 'упражнение', 'упражнения', 'упражнений');
  static String _analyses(int count) =>
      ruCount(count, 'анализ', 'анализа', 'анализов');
  static String _mistakes(int count) =>
      ruCount(count, 'ошибка', 'ошибки', 'ошибок');

  // Umumiy

  @override
  String get cancel => 'Отмена';
  @override
  String get close => 'Закрыть';
  @override
  String get delete => 'Удалить';
  @override
  String get stop => 'Остановить';
  @override
  String get tryAgain => 'Повторить';
  @override
  String get toTop => 'Наверх';
  @override
  String get chooseGame => 'Выбрать партию';
  @override
  String get computing => 'Вычисляется...';
  @override
  String get you => 'вы';

  static const _months = [
    'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь', //
    'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
  ];
  static const _monthsOfDay = [
    'января', 'февраля', 'марта', 'апреля', 'мая', 'июня', //
    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
  ];

  @override
  String month(DateTime date) {
    final d = date.toLocal();
    return '${_months[d.month - 1]} ${d.year}';
  }

  @override
  String day(DateTime date, {DateTime? now, bool withYear = false}) {
    final d = date.toLocal();
    final day = switch (daysBetween(d, now ?? DateTime.now())) {
      0 => 'Сегодня',
      1 => 'Вчера',
      _ =>
        '${d.day} ${_monthsOfDay[d.month - 1]}'
            '${withYear ? ' ${d.year}' : ''}',
    };
    return hasTime(d) ? '$day ${formatTime(d)}' : day;
  }

  @override
  String aboutTime(Duration time) {
    final seconds = time.inMilliseconds / 1000;
    return seconds <= 55
        ? '~${(seconds / 10).ceil().clamp(1, 6) * 10} секунд'
        : '~${ruCount((seconds / 60).ceil(), 'минута', 'минуты', 'минут')}';
  }

  @override
  String bytes(int bytes) =>
      formatBytes(bytes, point: ',', units: const ['КБ', 'МБ', 'ГБ']);

  @override
  String networkError(Object error, ChessSite site) => switch (error) {
    SiteException(isNotFound: true) =>
      'На ${site.title} нет такого пользователя.',
    SiteException(isRateLimited: true) =>
      'Слишком много запросов. Попробуйте ещё раз через минуту.',
    SiteException(:final statusCode) => 'Ошибка ${site.title}: $statusCode.',
    _ => 'Не удалось подключиться к ${site.title}. Проверьте интернет.',
  };

  // Kirish sahifasi

  @override
  String get addProfile => 'Добавить профиль';
  @override
  String get slogan => 'От любителя до гроссмейстера';
  @override
  String get homeTitle => 'Поймите, что пошло не так в вашей партии';
  @override
  String get homeText =>
      'Ваши партии с Lichess и Chess.com анализируются бесплатно. Каждая '
      'ошибка объясняется простыми словами, а верный ход показан на доске.';
  @override
  String usernameLabel(ChessSite site) => 'Имя на ${site.title} или ссылка';
  @override
  String get usernameInvalid =>
      'Введите имя пользователя или ссылку на профиль.';
  @override
  String get loading => 'Загрузка...';
  @override
  String get showMyGames => 'Показать мои партии';
  @override
  String get noPasswordNeeded =>
      'Пароль не нужен: читаются только открытые партии.';
  @override
  String get homeExample =>
      'Пример: теперь соперник может поставить мат в 1 ход.';

  // O'yinlar ro'yxati va profillar

  @override
  String get profileMenu => 'Меню профиля';
  @override
  String get openProfile => 'Открытый профиль';
  @override
  String get logOut => 'Выйти из профиля';
  @override
  String get logOutAction => 'Выйти и очистить';
  @override
  String logOutTitle(String username) => 'Выйти из профиля $username?';
  @override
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
      '${analysing ? 'Текущий анализ остановится. ' : ''}'
      'Все данные этого профиля на устройстве будут удалены: '
      '${_analyses(analyses)}, ${_exercises(exercises)}, '
      '${ruCount(favorites, 'избранная партия', 'избранные партии', 'избранных партий')}. '
      '${imported == 0 ? '' : 'Партии, добавленные из PGN ($imported), тоже удалятся. '}'
      '${coach ? 'Партии с наставником тоже удалятся. ' : ''}'
      '${friends ? 'Соперники в стиле друзей тоже удалятся. ' : ''}'
      'Ваши партии на ${site.title} останутся на месте.';

  @override
  String profileInfo(ChessSite site, int? games) =>
      [site.title, if (games != null) _games(games)].join(' · ');
  @override
  String get refreshGames => 'Обновить партии';
  @override
  String newGames(int count) => count == 0
      ? 'Новых партий нет.'
      : 'Добавлено: ${ruCount(count, 'новая партия', 'новые партии', 'новых партий')}.';
  @override
  String get noGames => 'Партий нет.';
  @override
  String get allGamesLoaded => 'Все партии загружены.';

  @override
  String get pgnGames => 'Партии из PGN';
  @override
  String get noPgnGamesTitle => 'Есть партии с других площадок?';
  @override
  String get noPgnGamesText =>
      'Добавьте партию с турнира или другого сайта в формате PGN: она тоже '
      'будет разобрана и превратится в упражнения.';
  @override
  String get addPgn => 'Добавить PGN';
  @override
  String get addPgnHint =>
      'PGN — это текст с записью партии. Его можно скачать на многих сайтах и '
      'в программах. В одном файле может быть несколько партий.';
  @override
  String get choosePgnFile => 'Выбрать файл';
  @override
  String get pastePgn => 'Или вставьте текст PGN сюда';
  @override
  String get pgnTooBig => 'Слишком много данных: можно не больше 5 МБ.';
  @override
  String get pgnFileError => 'Не удалось прочитать файл.';
  @override
  String pgnFound(int games) => games == 0
      ? 'Подходящих партий не найдено.'
      : 'Найдено: ${_games(games)}.';
  @override
  String pgnUnreadable(int games) => 'Не удалось прочитать: ${_games(games)}.';
  @override
  String pgnUnfinished(int games) =>
      'Без результата: ${_games(games)}. Добавляются только законченные '
      'партии.';
  @override
  String get whoAreYou => 'Кто из них вы?';
  @override
  String get whoAreYouHint =>
      'Добавятся только партии этого игрока, и ошибки будут считаться за него.';
  @override
  String allPlayers(int count) => 'Все игроки ($count)';
  @override
  String gameCount(int games) => _games(games);
  @override
  String addGames(int games) => games == 0
      ? 'Выберите игрока'
      : 'Добавить ${ruCount(games, 'партию', 'партии', 'партий')}';
  @override
  String pgnAdded(int games) => games == 0
      ? 'Новых партий нет: эти уже добавлены.'
      : 'Добавлено: ${_games(games)}.';
  @override
  String selectedCount(int games) => 'Выбрано: $games';
  @override
  String removeGamesTitle(int games) =>
      'Удалить ${ruCount(games, 'партию', 'партии', 'партий')}?';
  @override
  String get removeGamesText =>
      'Их анализ и упражнения тоже удалятся. Чтобы вернуть партии, PGN '
      'придётся добавить заново.';
  @override
  String get favoriteGames => 'Избранные партии';
  @override
  String favorites(int count) =>
      count == 0 ? 'Избранное' : 'Избранное ($count)';
  @override
  String get addFavorite => 'Добавить в избранное';
  @override
  String get removeFavorite => 'Убрать из избранного';
  @override
  String get noFavoritesTitle => 'Избранных партий пока нет';
  @override
  String get noFavoritesText =>
      'Нажмите звёздочку рядом с партией. Она останется здесь, и её анализ '
      'не удалится при очистке старых.';

  // Qidirish va saralash

  @override
  String get searchHint => 'Соперник или дебют';
  @override
  String get clearSearch => 'Очистить поиск';
  @override
  String get filterTooltip => 'Сортировка и фильтр';
  @override
  String get removeFilter => 'Убрать';
  @override
  String get sortTitle => 'Порядок';
  @override
  String gameSort(GameSort sort) => switch (sort) {
    GameSort.newest => 'Сначала новые',
    GameSort.strongestOpponent => 'Сначала сильные соперники',
    GameSort.lowestAccuracy => 'Сначала низкая точность',
  };
  @override
  String get resultTitle => 'Результат';
  @override
  String gameResult(GameResult result) => switch (result) {
    GameResult.win => won,
    GameResult.draw => drawn,
    GameResult.loss => lost,
  };
  @override
  String get sideTitle => 'Мой цвет';
  @override
  String playedSide(Side side) => side == Side.white ? white : black;
  @override
  String get speedTitle => 'Вид игры';
  @override
  String get analysisTitle => 'Анализ';
  @override
  String analysedState(bool analysed) =>
      analysed ? 'С анализом' : 'Без анализа';
  @override
  String get clearFilter => 'Сбросить';
  @override
  String get applyFilter => 'Показать';
  @override
  String foundGames(int found, int total) =>
      'Просмотрено партий: $total, подходит: $found.';
  @override
  String get searchFurther => 'Искать среди старых';
  @override
  String get noMatches => 'Подходящих партий нет.';
  @override
  String get noMatchesYet => 'Подходящих партий пока нет.';
  @override
  String get clearAll => 'Сбросить поиск и фильтр';

  // O'yin kartasi

  @override
  String playerName(ChessPlayer player) => switch (player.aiLevel) {
    final level? => 'Компьютер (уровень $level)',
    null => player.name ?? 'Аноним',
  };
  @override
  String get won => 'Победа';
  @override
  String get lost => 'Поражение';
  @override
  String get drawn => 'Ничья';
  @override
  String get notPlayed => 'Не сыграна';
  @override
  String get unrated => 'без рейтинга';
  @override
  String moveCount(int count) => ruCount(count, 'ход', 'хода', 'ходов');
  @override
  String get notAnalysed => 'Ещё без анализа';
  @override
  String get analyse => 'Анализировать';
  @override
  String get gameMenu => 'Меню партии';
  @override
  String get yourAccuracy => 'Точность вашей игры';

  @override
  String speed(String speed) => switch (speed) {
    'ultraBullet' => 'Ультрапуля',
    'bullet' => 'Пуля',
    'blitz' => 'Блиц',
    'rapid' => 'Рапид',
    'classical' => 'Классика',
    'correspondence' => 'По переписке',
    _ => speed,
  };

  @override
  String gameStatus(String status) => switch (status) {
    'mate' => 'мат',
    'resign' => 'сдача',
    'outoftime' => 'время вышло',
    'timeout' => 'соперник вышел',
    'stalemate' => 'пат',
    'draw' => 'ничья',
    'aborted' => 'отменена',
    'noStart' => 'не началась',
    _ => status,
  };

  // O'yin sahifasi

  @override
  String get game => 'Партия';
  @override
  String get legendTooltip => 'Что означают знаки?';
  @override
  String get more => 'Ещё';
  @override
  String get flipBoard => 'Перевернуть доску';
  @override
  String get clearAnalysis => 'Удалить анализ';
  @override
  String get clearAnalysisTitle => 'Удалить анализ?';
  @override
  String get clearAnalysisText =>
      'Сама партия останется, её можно проанализировать снова в любое время.';
  @override
  String get unreadableGame => 'Не удалось прочитать ходы этой партии.';
  @override
  String startAnalysis(Duration time) => 'Начать анализ (${aboutTime(time)})';
  @override
  String deeperAnalysis(Duration time) =>
      'Глубокий анализ (${aboutTime(time)})';
  @override
  String get analyseWithStrongEngine => 'Анализ сильным движком';
  @override
  String analysisLeft(
    Duration time, {
    required bool strong,
    required bool deep,
  }) {
    final name = strong
        ? strongEngine
        : deep
        ? 'Глубокий анализ'
        : 'Анализ';
    return '$name: осталось ${aboutTime(time)}';
  }

  @override
  String get stopping => 'Останавливается...';
  @override
  String get deepResultTitle => 'Итог глубокого анализа';
  @override
  String get deepResultSame =>
      'Ничего не изменилось: выводы обычного анализа подтвердились.';
  @override
  String deepResultSummary({
    required int cancelled,
    required int found,
    required int changed,
  }) {
    final parts = [
      if (cancelled > 0) 'отменено ошибок: $cancelled',
      if (found > 0) 'найдено новых: $found',
      if (changed > 0) 'уточнено: $changed',
    ];
    final text = parts.join(', ');
    return '${text[0].toUpperCase()}${text.substring(1)}.';
  }

  @override
  String get reviewCancelled => 'это не ошибка';
  @override
  String get reviewFound => 'это ошибка';
  @override
  String get reviewRegraded => 'оценка изменилась';
  @override
  String get reviewNewBest => 'лучший ход оказался другим';
  @override
  String showMore(int count) => 'Ещё $count';
  @override
  String get previousMove => 'Предыдущий ход';
  @override
  String get nextMove => 'Следующий ход';
  @override
  String keyMoments(int count) =>
      count == 0 ? 'Важные моменты' : 'Важные моменты ($count)';
  @override
  String nextMoment(int number, int count) => 'Дальше ($number/$count)';
  @override
  String get gameUnfinished => 'Анализ будет доступен после конца партии.';
  @override
  String get variantUnsupported => 'Для этого вида шахмат анализа пока нет.';
  @override
  String get engineMissing => 'На этом устройстве Stockfish пока недоступен.';
  @override
  String get engineFailed =>
      'Анализ остановлен: Stockfish не ответил. Откройте партию заново.';

  @override
  String get calculating => 'Вычисляется';
  @override
  String whiteWinChance(int percent) => 'Шансы белых на победу: $percent%';
  @override
  String get chartTitle => 'Ход партии (вверху: выигрываете вы)';
  @override
  String get gameStart => 'Начало';
  @override
  String get accuracy => 'Точность';
  @override
  String get white => 'Белые';
  @override
  String get black => 'Чёрные';

  // Video

  @override
  String get videoTitle => 'Создать видео';
  @override
  String get makeVideo => 'Видео';
  @override
  String get videoMoment => 'Один ход';
  @override
  String get videoRange => 'Отрывок';
  @override
  String get videoFull => 'Вся партия';
  @override
  String get videoOwnLine => 'Составить свой вариант';
  @override
  String get videoEditLine => 'Изменить вариант';
  @override
  String get lineTitle => 'Свой вариант';
  @override
  String get lineHint =>
      'Делайте ходы за обе стороны: из них и получится видео. Место начала '
      'выберите кнопками внизу.';
  @override
  String get lineFromStart => 'С начала партии';
  @override
  String lineFrom(String move) => 'После хода $move';
  @override
  String get lineClear => 'Стереть ходы';
  @override
  String get lineDone => 'Готово';
  @override
  String get videoVertical => 'Вертикальное';
  @override
  String get videoSquare => 'Квадратное';
  @override
  String get videoNames => 'Показывать имена игроков';
  @override
  String get videoWithSound => 'Со звуком';
  @override
  String get videoSoundHint => 'Слышен в готовом видео';
  @override
  String videoFromTo(String from, String to) => 'От $from до $to';
  @override
  String videoLength(int seconds) =>
      '${ruCount(seconds, 'секунда', 'секунды', 'секунд')}, MP4';
  @override
  String get videoCreate => 'Создать видео';
  @override
  String videoCreating(int percent) => 'Видео готовится: $percent%';
  @override
  String get videoShare => 'Поделиться';
  @override
  String get videoSave => 'Сохранить';
  @override
  String get videoSaved => 'Сохранено в галерею.';
  @override
  String get videoSaveUnsupported =>
      'На этом Android нельзя сохранить в галерею. Нажмите «Поделиться».';
  @override
  String get videoSaveDenied =>
      'Нет доступа к Фото. Разрешите его в Настройках iPhone или нажмите '
      '«Поделиться».';
  @override
  String get videoInDownloads => 'Видео в папке «Загрузки».';
  @override
  String get videoReveal => 'Показать в папке';
  @override
  String get videoFailed => 'Не удалось создать видео. Попробуйте ещё раз.';
  @override
  String get videoMate => 'Мат!';
  @override
  String get videoSacrifice => 'Фигура пожертвована, но это сильнейший ход.';

  // Tahlildan oldingi ogohlantirishlar

  @override
  String lowBatteryTitle(int percent) => 'Низкий заряд: $percent%';
  @override
  String get lowBatteryText =>
      'Анализ быстро расходует батарею. Лучше подключить зарядку и продолжить.';
  @override
  String get continueAnyway => 'Всё равно продолжить';
  @override
  String lowStorageTitle(int freeBytes) =>
      'Мало места: осталось ${bytes(freeBytes)}';
  @override
  String get lowStorageText =>
      'Анализ может не сохраниться. Освободите место, удалив ненужные файлы.';
  @override
  String lowStorageClean({
    required int count,
    required int bytes,
    required int kept,
  }) =>
      'Можно удалить ${ruCount(count, 'старый анализ', 'старых анализа', 'старых анализов')} '
      'и освободить ${this.bytes(bytes)}. ${recentKept(kept)}';
  @override
  String get cleanAndStart => 'Удалить старые и начать';
  @override
  String get startAnyway => 'Всё равно начать';
  @override
  String get strongOfferTitle => 'Нужен движок посильнее?';
  @override
  String strongOfferText(int bytes) =>
      'Он точнее находит тонкие ошибки. Загрузка один раз, '
      '${this.bytes(bytes)}, лучше по Wi-Fi.';
  @override
  String get continueWithCurrent => 'Продолжить с текущим';

  // Sozlamalar

  @override
  String get settings => 'Настройки';
  @override
  String get languageTitle => 'Язык';
  @override
  String get themeTitle => 'Тема';
  @override
  String themeMode(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Как на устройстве',
    ThemeMode.light => 'Светлая',
    ThemeMode.dark => 'Тёмная',
  };
  @override
  String get boardTitle => 'Цвет доски';
  @override
  String boardTheme(BoardTheme board) => switch (board) {
    BoardTheme.pine => 'Зелёная',
    BoardTheme.brown => 'Коричневая',
    BoardTheme.blue => 'Синяя',
    BoardTheme.purple => 'Фиолетовая',
    BoardTheme.grey => 'Серая',
  };
  @override
  String get analysisSettings => 'Анализ';
  @override
  String analysisLevel(AnalysisLevel level) => switch (level) {
    AnalysisLevel.fast => 'Быстрый',
    AnalysisLevel.normal => 'Средний',
    AnalysisLevel.thorough => 'Тщательный',
  };
  @override
  String analysisLevelHint(Duration time) =>
      'Партия в 40 ходов: ${aboutTime(time)}. Действует на новые анализы.';
  @override
  String get autoAnalyse => 'Начинать анализ при открытии партии';
  @override
  String get enginePowerTitle => 'Мощность движка';
  @override
  String enginePower(EnginePower power) => switch (power) {
    EnginePower.saver => 'Экономная',
    EnginePower.normal => 'Средняя',
    EnginePower.strong => 'Высокая',
  };
  @override
  String enginePowerHint(EnginePower power) => switch (power) {
    EnginePower.saver =>
      'Компьютер остаётся тихим и холодным, но анализ менее глубокий.',
    EnginePower.normal => 'Анализ не замедляет другие программы.',
    EnginePower.strong =>
      'Самый глубокий анализ. Компьютер в это время может работать медленнее.',
  };
  @override
  String get storageHint => 'Сохранённые анализы и занятое место';
  @override
  String get privacyPolicy => 'Политика конфиденциальности';
  @override
  String get privacyPolicyHint => 'Что происходит с вашими данными';
  @override
  String get sourceCode => 'Исходный код';
  @override
  String get sourceCodeHint => 'Код приложения открыт по лицензии GPL-3.0';
  @override
  String get licenses => 'Лицензии';
  @override
  String get licensesHint => 'Stockfish и другие открытые программы';
  @override
  String get independentApp =>
      'Patzer2GM — независимое приложение. Оно официально не связано с Lichess '
      'и Chess.com.';
  @override
  String linkNotOpened(String link) => 'Не удалось открыть ссылку: $link';

  // Xotira va kuchli dvijok

  @override
  String get storage => 'Память';
  @override
  String savedAnalyses(String username) => '$username: сохранённые анализы';
  @override
  String get noSavedAnalyses => 'Сохранённых анализов пока нет.';
  @override
  String analysesSize(int count, int bytes) =>
      '${_analyses(count)}, ${this.bytes(bytes)}';
  @override
  String freeSpace(int bytes) =>
      'Свободно на устройстве: ${this.bytes(bytes)}.';
  @override
  String get cleanOldTitle => 'Удалить старые анализы?';
  @override
  String cleanOld(int count) => 'Удалить старые ($count)';
  @override
  String recentKept(int count) =>
      '${ruPlural(count, 'Останется последний', 'Останутся последние', 'Останутся последние')} '
      '$count и избранные.';
  @override
  String get cleanAllTitle => 'Удалить все анализы?';
  @override
  String get cleanAll => 'Удалить все';
  @override
  String cleanText(int count, int bytes) =>
      'Будет удалено: ${_analyses(count)}, освободится ${this.bytes(bytes)}. '
      'Партии, избранное и упражнения останутся, партии можно '
      'проанализировать снова.';
  @override
  String get clean => 'Удалить';
  @override
  String get strongEngine => 'Сильный движок';
  @override
  String strongEngineText(int bytes) =>
      'Точнее находит тонкие ошибки в глубоком анализе. Занимает '
      '${this.bytes(bytes)}.';
  @override
  String get download => 'Скачать';
  @override
  String resumeDownload(String percent) => 'Продолжить ($percent)';
  @override
  String downloadNoSpace({required int needed, required int free}) =>
      'Не хватает места: нужно ${bytes(needed)}, свободно ${bytes(free)}.';
  @override
  String get downloadNotSaved =>
      'Не удалось сохранить файл. Проверьте свободное место.';
  @override
  String get downloadFailed =>
      'Не удалось скачать. Проверьте интернет и продолжите.';

  // Yurish izohi kartasi

  @override
  String get moveComputing => 'Этот ход ещё вычисляется...';
  @override
  String get overviewRunning =>
      'Stockfish просматривает вашу партию. Можно не ждать и уже смотреть ходы.';
  @override
  String get overviewIdle => 'Смотрите ходы с помощью кнопок внизу.';
  @override
  String gameSummary({
    required int blunders,
    required int mistakes,
    required int good,
  }) {
    final errors = [
      if (blunders > 0)
        ruCount(blunders, 'грубая ошибка', 'грубые ошибки', 'грубых ошибок'),
      if (mistakes > 0) _mistakes(mistakes),
    ].join(' и ');
    final found = ruCount(good, 'точный ход', 'точных хода', 'точных ходов');
    if (errors.isEmpty) {
      return 'Отличная партия! Больших ошибок нет'
          '${good > 0 ? ', и вы нашли $found' : ''}.';
    }
    return good > 0
        ? 'Вы нашли $found. Есть и $errors, разберём вместе.'
        : 'В этой партии $errors, разберём вместе.';
  }

  @override
  String practiceMistakes(int count) => 'Разобрать ошибки ($count)';

  @override
  String movedBy(String move, {required bool mine}) =>
      '${mine ? 'Вы' : 'Соперник'}: $move';
  @override
  String get opponentIdea => 'Замысел соперника';
  @override
  String get showOnBoard => 'Показать на доске';
  @override
  String get hide => 'Скрыть';
  @override
  String get playedBest => 'Именно так вы и сыграли';

  @override
  String betterMove({required bool mine}) =>
      mine ? 'Лучший ход для вас' : 'Лучший ход для соперника';
  @override
  String bestReply({required bool mine}) =>
      mine ? 'Ваш сильнейший ответ' : 'Сильнейший ответ соперника';
  @override
  String reviewPage(ReviewPage page) => switch (page) {
    ReviewPage.what => 'Итог',
    ReviewPage.why => 'Почему',
    ReviewPage.better => 'Лучше',
    ReviewPage.reply => 'Ответ',
    ReviewPage.tip => 'Совет',
  };
  @override
  String get whyTitle => 'Почему так вышло?';
  @override
  String get differenceTitle => 'В чём разница?';
  @override
  String get benefitTitle => 'Чем он хорош?';
  @override
  String get alternativeTitle => 'А если иначе?';
  @override
  String get rememberTitle => 'Запомните';
  @override
  String get winChance => 'Ваши шансы на победу';
  @override
  String get turningPoint => 'Здесь партия повернулась';
  @override
  String moveNumber(int number) => 'Ход $number';
  @override
  String get playLine => 'Проиграть на доске';
  @override
  String get previewText =>
      'Смотрите на доску: это примерный вариант, а не сама партия.';
  @override
  String get backToGame => 'Вернуться к партии';
  @override
  String bestContinuation({required bool mine}) =>
      mine ? "Затем ваш сильнейший ход" : "Затем сильнейший ход соперника";
  @override
  String get noClearIdea => 'Это самый полезный ход в этой позиции.';

  // Belgilar izohi

  @override
  String get drawingTitle => 'Правая кнопка мыши';
  @override
  String get drawingText =>
      'Нажмите и тяните: стрелка. Нажмите на поле: круг. Shift рисует '
      'красным, Alt синим, вместе жёлтым. Левая кнопка всё стирает.';
  @override
  String get legendTitle => 'Что это означает?';
  @override
  String get goldLine => 'Золотая стрелка';
  @override
  String get goldLineText => 'Идея хода: на что нападает или что защищает';
  @override
  String get greenLine => 'Зелёная стрелка';
  @override
  String get greenLineText => 'Ход, который был бы для вас лучше';
  @override
  String get blueLine => 'Синяя стрелка';
  @override
  String get blueLineText =>
      'Сильнейший ответ: после вашего хода ответ соперника, после хода '
      'соперника ваш';
  @override
  String get redLine => 'Красная стрелка и круг';
  @override
  String get redLineText =>
      'Причина ошибки: какая фигура под угрозой и кто на неё нападает';
  @override
  String get orangeLine => 'Оранжевая стрелка';
  @override
  String get orangeLineText => 'Ход, который вы сделали в партии';

  // Bo'limlar va asosiy sahifa

  @override
  String tab(MainTab tab) => switch (tab) {
    MainTab.home => 'Главная',
    MainTab.training => 'Задачи',
    MainTab.play => 'Играть',
    MainTab.stats => 'Статистика',
    MainTab.settings => settings,
  };
  @override
  String get playTitle => 'С кем играть?';
  @override
  String get playWithCoach => 'Играть с наставником';
  @override
  String get chooseFriend => 'Выбрать друга';
  @override
  String get myMistakes => 'Мои ошибки';
  @override
  String get previousMistake => 'Предыдущая ошибка';
  @override
  String get nextMistake => 'Следующая ошибка';
  @override
  String get findRightMove => 'Найти ход';
  @override
  String get unknownPlayer => 'Аноним';
  @override
  String against(String name) => 'Партия с $name';

  // Mashq

  @override
  String get training => 'Работа над ошибками';
  @override
  String get trainingCardEmpty =>
      'Проанализируйте партию, и ваши ошибки станут здесь упражнениями.';
  @override
  String get trainingCardDone => 'На сегодня всё сделано.';
  @override
  String trainingCardDue(int count) =>
      '${ruPlural(count, 'Готово', 'Готовы', 'Готово')} ${_exercises(count)}';
  @override
  String dueParts({required int repeats, required int fresh}) => [
    if (repeats > 0) 'повторить: $repeats',
    if (fresh > 0) 'новых: $fresh',
  ].join(' · ');
  @override
  String get startTraining => 'Начать';
  @override
  String learnedHint(int times) =>
      'Упражнение усвоено, если решить его без подсказки '
      '${ruCount(times, 'раз', 'раза', 'раз')}.';
  @override
  String get scheduleTitle => 'Следующие дни';
  @override
  String get scheduleHint =>
      'Решённое упражнение возвращается всё позже: так оно запоминается.';
  @override
  String dayAhead(DateTime date, int days) =>
      days == 1 ? 'Завтра' : '${date.day} ${_monthsOfDay[date.month - 1]}';
  @override
  String get laterDays => 'Позже';
  @override
  String get topicsTitle => 'По виду ошибки';
  @override
  String get topicsHint =>
      'Каждая ошибка относится только к одному виду. В разделах ниже те же ошибки, просто отсортированы иначе.';
  @override
  String get byTime => 'По времени';
  @override
  String get allMistakesDone =>
      'Пока всё решено. Здесь появятся новые ошибки и те, которые пора повторить.';
  @override
  String get timeTrouble => 'Ошибки в цейтноте';
  @override
  String get noExercisesTitle => 'Упражнений пока нет';
  @override
  String get noExercisesText =>
      'Проанализируйте одну из своих партий. Если в ней найдётся серьёзная '
      'ошибка, здесь появится упражнение: вы найдёте верный ход там, где '
      'ошиблись.';
  @override
  String get trainingDoneTitle => 'На сегодня всё сделано';
  @override
  String learned(int count, int total) => 'Усвоено: $count / $total.';
  @override
  String get analyseForMore =>
      'Чтобы получить новые упражнения, проанализируйте ещё партии.';
  @override
  String nextTraining(int days) =>
      'Следующее ${days <= 1 ? 'завтра' : 'через ${ruCount(days, 'день', 'дня', 'дней')}'}.';
  @override
  String get backToGames => 'Вернуться к партиям';
  @override
  String get practiceAnyway => 'Всё равно заниматься';
  @override
  String restoreRemoved(int count) => 'Вернуть убранные ($count)';
  @override
  String get allFoundTitle => 'Отлично! Вы нашли всё';
  @override
  String get sessionOverTitle => 'Занятие окончено';
  @override
  String get removedNotShown => 'Убранные упражнения больше не появятся.';
  @override
  String sessionResult({required int found, required int total}) =>
      'С первой попытки решено: $found из $total. Эти упражнения '
      'появятся завтра и в следующие дни: так они запомнятся.';
  @override
  String continueTraining(int count) => 'Продолжить (ещё $count)';
  @override
  String get finish => 'Закончить';

  @override
  String get findBetter => 'Найдите ход получше';
  @override
  String get findAgain => 'Попробуйте ещё раз';
  @override
  String get findNext => 'Верно! Теперь найдите продолжение';
  @override
  String opponentReplied(String move) => 'Ответ соперника: $move.';
  @override
  String youPlayed(String move) => 'Вы в партии: $move';
  @override
  String playedInGame(String move) => 'В партии: $move';
  @override
  String repeatedMistake(int games) =>
      'В этой позиции вы ошиблись в '
      '${ruCount(games, 'партии', 'партиях', 'партиях')}.';
  @override
  String get checking => 'Проверяется...';
  @override
  String get uncheckedTitle => 'Не удалось проверить ход';
  @override
  String get uncheckedText =>
      'Движок не ответил. Это не считается ошибкой: попробуйте ещё раз или '
      'откройте ответ.';
  @override
  String get correct => 'Верно!';
  @override
  String get opponentThinking => 'Соперник отвечает...';
  @override
  String get sameMistake => 'Это та же ошибка, что и в партии';
  @override
  String get notGoodMove => 'Этот ход не лучший';
  @override
  String get strongerExists => 'Есть ход сильнее.';
  @override
  String get rightAnswer => 'Верный ответ';
  @override
  String get alsoGood => 'Тоже хороший ход!';
  @override
  String get foundMate => 'Мат! Браво!';
  @override
  String get foundBest => 'Браво, вы нашли!';
  @override
  String strongest(String move) => 'Сильнейший ход: $move.';
  @override
  String get youWhite => 'Вы играете белыми';
  @override
  String get youBlack => 'Вы играете чёрными';
  @override
  String opponent(String name) => 'соперник $name';
  @override
  String get hint => 'Подсказка';
  @override
  String get mateHere => 'Здесь есть мат!';
  @override
  String get showAnswer => 'Показать ответ';
  @override
  String get showContinuation => 'Показать продолжение';
  @override
  String get next => 'Дальше';
  @override
  String get finishSession => 'Завершить';
  @override
  String get removeExercise => 'Это упражнение не нужно';
  @override
  String get removeExerciseTitle => 'Убрать упражнение?';
  @override
  String get removeExerciseText =>
      'Оно больше не появится. Вернуть его можно на странице, которая '
      'открывается в конце занятия.';
  @override
  String get remove => 'Убрать';

  // Bir nechta o'yin tahlili

  @override
  String batchTile(int count) => 'Анализ $count партий';
  @override
  String get batchTileText => 'Все сразу';
  @override
  String get choosingGames => 'Поиск партий...';
  @override
  String get batchTitle => 'Какие партии анализировать?';
  @override
  String latestGames(int count) =>
      '${ruPlural(count, 'Последняя', 'Последние', 'Последние')} ${_games(count)}';
  @override
  String get latestGamesText =>
      'Рекомендуется: статистика покажет вашу настоящую игру.';
  @override
  String latestLosses(int count) =>
      '${ruPlural(count, 'Последнее', 'Последние', 'Последние')} '
      '${ruCount(count, 'поражение', 'поражения', 'поражений')}';
  @override
  String get latestLossesText =>
      'Покажет, почему вы проигрываете. Статистика выйдет хуже обычной.';
  @override
  String get chooseManually => 'Выберу сам';
  @override
  String chooseManuallyText(int count) => 'Отметьте в списке до $count партий.';
  @override
  String batchNote({required bool continues}) => continues
      ? 'Готовые анализы не пересчитываются. Анализ продолжится, даже если '
            'выйти из приложения.'
      : 'Готовые анализы не пересчитываются. Во время анализа не закрывайте '
            'приложение.';
  @override
  String get workChannel => 'Ход анализа';
  @override
  String get workGame => 'Анализ партии';
  @override
  String workBatch(int number, int total) => 'Анализ: $number / $total';
  @override
  String workLeft(Duration time) => 'Осталось ${aboutTime(time)}';
  @override
  String get workGameDone => 'Партия проанализирована';
  @override
  String get workGameDoneText => 'Нажмите, чтобы увидеть результат.';
  @override
  String get workPaused => 'Анализ остановлен';
  @override
  String get workPausedText => 'Откройте приложение, чтобы продолжить.';
  @override
  String get nothingToAnalyse => 'Подходящих партий без анализа нет.';
  @override
  String selectionHint(int count) =>
      'Отметьте до $count партий для анализа. Уже готовые показаны бледно.';
  @override
  String selected(int count, int max) => 'Выбрано: $count / $max';
  @override
  String batchProgress(int done, int total) => 'Анализ: готово $done / $total';
  @override
  String batchLeft(Duration time) =>
      'Осталось ${aboutTime(time)}. Пока можно смотреть партии.';
  @override
  String get batchWaiting => 'На паузе: Stockfish занят на другой странице.';
  @override
  String batchPaused(int done, int total) =>
      'Анализ остановлен: готово $done / $total';
  @override
  String get batchPausedText => 'Готовые партии сохранены.';
  @override
  String continueBatch(int left) => 'Продолжить (осталось $left)';
  @override
  String leaveBatchTitle(int done, int total) =>
      'Идёт анализ: готово $done / $total';
  @override
  String get leaveBatchText =>
      'При переходе в другой профиль анализ остановится. Вернувшись, вы '
      'сможете его продолжить.';
  @override
  String get leaveBatch => 'Остановить и перейти';
  @override
  String batchDone(int count) => 'Анализ готов: ${_games(count)}';
  @override
  String get batchDoneText =>
      'Посмотрите, какую ошибку вы делаете чаще всего, и потренируйтесь.';
  @override
  String get showStats => 'Открыть статистику';
  @override
  String get batchFailed => 'Анализ остановлен';
  @override
  String batchFailedText(int done, int total) =>
      'Stockfish не ответил. Готово $done из $total, остальное можно '
      'продолжить.';

  // Xatolar statistikasi

  static String _decimal(double value) =>
      value.toStringAsFixed(1).replaceFirst('.', ',').replaceFirst(',0', '');

  // Do'st uslubidagi raqib

  @override
  String get friendsTitle => 'Соперник в стиле друга';
  @override
  String get friendsIntro =>
      'По открытым партиям друга приложение изучит дебюты и силу игры. Затем '
      'вы сможете тренироваться с соперником, который играет в стиле друга.';
  @override
  String get friendsPrivacy =>
      'Берутся только открытые партии, и они остаются на этом устройстве.';
  @override
  String get addFriend => 'Добавить друга';
  @override
  String get add => 'Добавить';
  @override
  String get frequentOpponents => 'С кем вы часто играете';
  @override
  String friendsFull(int max) =>
      'Можно хранить не больше $max друзей. Чтобы добавить нового, удалите '
      'кого-нибудь.';
  @override
  String get noFriendGames =>
      'У этого игрока нет открытых партий в обычные шахматы.';
  @override
  String friendStyle(String name) => 'В стиле $name';
  @override
  String friendBasis(int games, int mutual) =>
      'Изучено по открытым партиям: $games'
      '${mutual > 0 ? ', из них с вами: $mutual' : ''}.';
  @override
  String studying(int percent) => 'Изучаем силу игры: $percent%';
  @override
  String get studyingNote =>
      'Играть можно уже сейчас: дебюты готовы, а сила пока как у среднего '
      'любителя.';
  @override
  String get studyWaiting => 'Изучение силы игры ждёт очереди';
  @override
  String get studyLowBattery =>
      'Мало заряда: изучение силы игры приостановлено.';
  @override
  String get studyFailed => 'Не удалось изучить силу игры.';
  @override
  String get continueStudy => 'Продолжить';
  @override
  String get likenessTitle => 'В чём сходство?';
  @override
  String get likenessOpening =>
      'Дебют: в позициях из партий друга повторяются те же самые ходы.';
  @override
  String get likenessStrength =>
      'Сила: ошибки такие же частые и такие же крупные.';
  @override
  String get likenessRest =>
      'Остальное приблизительно: в незнакомой позиции соперник играет просто '
      'как человек такой же силы.';
  @override
  String get coachWarns => 'Наставник предупреждает';
  @override
  String get coachWarnsText =>
      'Если вы ошибётесь, наставник остановит и скажет об этом. А соперник '
      'может вашу ошибку и не заметить.';
  @override
  String get weakOpenings => 'Трудные дебюты';
  @override
  String get weakOpeningsHint =>
      'Очков набрано меньше обычного. Попробуйте начать отсюда.';
  @override
  String get noWeakOpenings =>
      'Явно слабых дебютов не нашлось: результаты почти одинаковые.';
  @override
  String weakOpening(Side side, int games, int percent) =>
      '${side == Side.white ? 'Белыми' : 'Чёрными'} · ${_games(games)} · '
      '$percent% очков';
  @override
  String get play => 'Играть';
  @override
  String get friendPhasesHint => 'Серьёзных ошибок на 100 ходов';
  @override
  String get friendMistakes => 'Какие бывают ошибки';
  @override
  String friendMistakesBasis(int moves) =>
      'По выборке из партий, ходов: $moves';
  @override
  String get removeFriend => 'Удалить друга';
  @override
  String removeFriendTitle(String name) => 'Удалить $name?';
  @override
  String get removeFriendText =>
      'С этого устройства удалится всё изученное и ваши партии с соперником '
      'в этом стиле.';
  @override
  String friendMoved(String name, String move) => 'Ход $name: $move.';
  @override
  String friendHistory(int same, int all) => all == 1
      ? 'Эта позиция встретилась в партиях друга один раз, и ход был именно такой.'
      : same == all
      ? 'В этой позиции в партиях друга всегда так '
            '(${ruCount(all, 'раз', 'раза', 'раз')}).'
      : 'В этой позиции в партиях друга так было '
            '${ruCount(same, 'раз', 'раза', 'раз')} из $all.';
  @override
  String get friendImprovised =>
      'Такой позиции в партиях друга не было, поэтому ход приблизительный.';
  @override
  String friendThinking(String name) => '$name думает...';
  @override
  String friendBeaten(String name) =>
      'Отлично! Вы победили соперника в стиле $name.';
  @override
  String strongestReply(String move) => 'Самый опасный ответ: $move.';

  // Ustoz bilan o'yin

  @override
  String get coachGame => 'Игра с наставником';
  @override
  String get coachIntro =>
      'Компьютер играет в полную силу, но если вы ошибётесь, он сначала '
      'скажет, что собирается сделать. Ход можно вернуть и подумать ещё раз. '
      'Верный ход он покажет, только если вы сами попросите.';
  @override
  String get coachSide => 'За кого будете играть?';
  @override
  String get whiteSide => 'Белые';
  @override
  String get blackSide => 'Чёрные';
  @override
  String get randomSide => 'Всё равно';
  @override
  String get startGame => 'Начать игру';
  @override
  String get yourMove => 'Ваш ход';
  @override
  String get coachThinking => 'Думаю...';
  @override
  String get coachFirstMove => 'Вы ходите первым.';
  @override
  String coachMoved(String move) => 'Мой ход: $move.';
  @override
  String warningTitle({required bool chance}) =>
      chance ? 'Не спешите!' : 'Подождите!';
  @override
  String get rethink => 'Подумаю ещё';
  @override
  String get insist => 'Всё равно хожу';
  @override
  String get findAnother => 'Найдите другой ход';
  @override
  String get help => 'Помощь';
  @override
  String get showMove => 'Покажите ход';
  @override
  String coachAdvice(String move) => 'Сильный ход: $move.';
  @override
  String get whyWrong => 'Почему ошибка?';
  @override
  String get seeWhy => 'Почему? Показать на доске';
  @override
  String lineStart(String move) =>
      'Ваш ход: $move. Посмотрим шаг за шагом, к чему это ведёт.';
  @override
  String yourBestReply(String move) => 'Ваш лучший ответ: $move.';
  @override
  String get piecesLost => 'Вы потеряли';
  @override
  String get piecesTaken => 'Вы взяли';
  @override
  String chanceChange(int before, int after) =>
      'Ваши шансы на победу: $before% → $after%';
  @override
  String get nextStep => 'Следующий шаг';
  @override
  String get stepBack => 'Назад';
  @override
  String get understood => 'Понятно';
  @override
  String standing(Advantage advantage) => switch (advantage) {
    Advantage.winning => 'Вы выигрываете',
    Advantage.better => 'Перевес у вас',
    Advantage.equal => 'Силы равны',
    Advantage.worse => 'Перевес у меня',
    Advantage.losing => 'Я выигрываю',
  };
  @override
  String get territoryMap => 'Территория';
  @override
  String get yourSquares => 'Ваши';
  @override
  String get mySquares => 'Мои';
  @override
  String get lostSquares => 'Отданные';
  @override
  String get changeSinceTurn =>
      'Число справа: что изменилось с вашего прошлого хода';
  @override
  String get changeSinceMistake =>
      'Число справа: что изменилось после ошибочного хода';
  @override
  String factor(Factor factor) => switch (factor) {
    Factor.material => 'Фигуры',
    Factor.territory => 'Территория',
    Factor.center => 'Центр',
    Factor.activity => 'Активность',
    Factor.kingDanger => 'Угроза королю',
  };
  @override
  String factorMeaning(Factor factor) => switch (factor) {
    Factor.material =>
      'Ценность фигур: пешка 1, конь и слон 3, ладья 5, ферзь 9. Это самый '
          'важный перевес: у кого фигур больше, тот выигрывает даже простыми '
          'разменами.',
    Factor.territory =>
      'Сколько полей вы контролируете. У кого территории больше, тому '
          'просторнее, а фигурам соперника тесно.',
    Factor.center =>
      'Сколько из четырёх полей в центре (d4, e4, d5, e5) ваши. Из центра '
          'фигуры быстро попадают в любую часть доски.',
    Factor.activity =>
      'На сколько безопасных полей могут пойти ваши фигуры. Запертая в углу '
          'фигура хоть и есть, но в бою не участвует.',
    Factor.kingDanger =>
      'Сколько полей вокруг короля контролирует соперник. Чем меньше, тем '
          'лучше: когда их много, растёт опасность мата.',
  };
  @override
  String get aboutAdvantage => 'Что такое перевес?';
  @override
  String get advantageIntro =>
      'Перевес в шахматах это не только число фигур. Он складывается из '
      'нескольких вещей: можно отдать одно и выиграть другое.';
  @override
  String get barTitle => 'Полоса рядом с доской';
  @override
  String get barText =>
      'Чем выше белая часть, тем больше перевес белых. Это самая надёжная '
      'общая оценка: компьютер считает на много ходов вперёд. Числа ниже '
      'помогают понять её причину, поэтому иногда они с полосой не совпадают.';
  @override
  String get territoryMapText =>
      'Синие поля на доске ваши, красные мои. Поле принадлежит тому, кто бьёт '
      'его более дешёвой фигурой, а при равенстве тому, у кого таких фигур '
      'больше. Незакрашенное поле спорное. Красные поля со штриховкой вы '
      'отдали ошибочным ходом.';
  @override
  String get youTitle => 'Вы';
  @override
  String get meTitle => 'Я';
  @override
  String get opponentTitle => 'Соперник';
  @override
  String get slipNote => 'Ваш последний ход неточный, был вариант получше.';
  @override
  String get costlyNote => 'Здесь вы потеряли больше всего.';
  @override
  String get takeBack => 'Вернуть ход';
  @override
  String get youWon => 'Вы выиграли!';
  @override
  String get youLost => 'Мат';
  @override
  String get gameDrawn => 'Ничья';
  @override
  String get youWonText => 'Браво! Вы победили компьютер в полную силу.';
  @override
  String get youLostText => 'Можно вернуть ход и поискать другой путь.';
  @override
  String drawText(CoachEnd end) => switch (end) {
    CoachEnd.stalemate => 'Пат: ходов нет, но король не под шахом.',
    CoachEnd.repetition => 'Позиция повторилась три раза.',
    CoachEnd.fiftyMoves => '50 ходов без взятий и ходов пешками.',
    _ => 'Для мата не хватает фигур.',
  };
  @override
  String warningCount(int count) =>
      count == 0 ? 'Вы сыграли без предупреждений.' : 'Предупреждений: $count.';
  @override
  String get whyThisMove => 'Почему вы так пошли?';
  @override
  String get noSpecialReason =>
      'Прямого удара нет: я понемногу ставлю фигуры на лучшие места.';
  @override
  String get declinedTitle => 'Положение понемногу ухудшилось';
  @override
  String declinedText(int move) =>
      'Больших ошибок не было, но накопились мелкие неточности. Больше '
      'всего из последних ходов стоил $move-й. Вернёмся и поищем ход получше?';
  @override
  String get goBackThere => 'Вернуться туда';
  @override
  String get playOn => 'Играю дальше';
  @override
  String get coachContinues => 'Продолжаем с этого места.';
  @override
  String get unfinishedGame => 'Есть незаконченная партия';
  @override
  String resumeGame(int move) => 'Продолжить (ход $move)';
  @override
  String get newGameTitle => 'Начать новую партию?';
  @override
  String get newGameText =>
      'Незаконченная партия удалится. Упражнения из её ошибок останутся.';
  @override
  String pastCoachGames(int count) => 'Прошлые партии ($count)';
  @override
  String get playFromHere => 'Играть отсюда с наставником';
  @override
  String get newGame => 'Новая партия';
  @override
  String get coachFailed => 'Движок не ответил. Попробуйте ещё раз.';
  @override
  String get playAgain => 'Сыграть ещё';
  @override
  String get statsTileTitle => 'Статистика';
  @override
  String statsTile(int games) => games == 0
      ? 'Пока пусто'
      : 'По ${ruCount(games, 'партии', 'партиям', 'партиям')}';
  @override
  String get noStatsTitle => 'Статистики пока нет';
  @override
  String get noStatsText =>
      'Проанализируйте несколько партий, и здесь появится, какую ошибку вы '
      'делаете чаще всего.';
  @override
  String get chooseGames => 'Выбрать партии';
  @override
  String statsBasis(int games, int mistakes) =>
      '${_games(games)} с анализом, '
      '${ruCount(mistakes, 'серьёзная ошибка', 'серьёзные ошибки', 'серьёзных ошибок')}';
  @override
  String fewGames(int needed) =>
      'Партий пока мало. Для надёжного вывода нужно хотя бы $needed с '
      'анализом.';
  @override
  String mostlyLosses(int losses, int games) =>
      'Поражений: $losses из $games, поэтому результат хуже вашего обычного '
      'уровня.';
  @override
  String get mainWeakness => 'Начните с этой ошибки';
  @override
  String mistakesOfTotal(int count, int total) => '$count из $total ошибок';
  @override
  String practiceKind(int count) => 'Тренировать ($count)';
  @override
  String get noMistakes => 'Отлично! В этих партиях нет серьёзных ошибок.';
  @override
  String lastGames(int games) =>
      'За ${ruPlural(games, 'последнюю', 'последние', 'последние')} '
      '${ruCount(games, 'партию', 'партии', 'партий')}';
  @override
  String get averageAccuracy => 'Средняя точность';
  @override
  String get mistakesPerGame => 'Ошибок за партию';
  @override
  String perGame(double value) => _decimal(value);
  @override
  String percent(double value) => '${value.round()}%';
  @override
  String before(String value, int games) =>
      'За предыдущие ${ruCount(games, 'партию', 'партии', 'партий')}: $value';
  @override
  String progressLater(int games) =>
      'Ваш рост будет виден, когда наберётся '
      '${ruCount(games, 'партия', 'партии', 'партий')} с анализом.';
  @override
  String get mistakeKinds => 'Виды ошибок';
  @override
  String get mistakeKindsHint => 'Нажмите на вид, чтобы потренироваться.';
  @override
  String get phases => 'В какой части партии';
  @override
  String get phasesHint => 'Серьёзных ошибок на 100 ваших ходов';
  @override
  String phase(GamePhase phase) => switch (phase) {
    GamePhase.opening => 'Начало',
    GamePhase.middlegame => 'Середина',
    GamePhase.endgame => 'Окончание',
  };
  @override
  String get mistakesTab => 'Ошибки';
  @override
  String get openingsTab => 'Дебюты';
  @override
  String openingsAs(Side side) => side == Side.white ? 'Белыми' : 'Чёрными';
  @override
  String openingsBasis(int games, {bool imported = false}) =>
      '${imported ? 'Дебюты в ваших партиях ($games), включая добавленные из PGN.' : 'Дебюты в ваших последних партиях ($games).'} Нажмите, чтобы увидеть '
      'партии.';
  @override
  String get noOpeningsTitle => 'Дебюты не найдены';
  @override
  String openingResults({
    required int wins,
    required int draws,
    required int losses,
  }) => [
    if (wins > 0) ruCount(wins, 'победа', 'победы', 'побед'),
    if (draws > 0) ruCount(draws, 'ничья', 'ничьи', 'ничьих'),
    if (losses > 0) ruCount(losses, 'поражение', 'поражения', 'поражений'),
  ].join(' · ');
  @override
  String openingDetails(double? accuracy, int? firstMistake) => [
    if (accuracy != null) 'точность ${percent(accuracy)}',
    if (firstMistake != null) 'первая ошибка обычно на $firstMistake-м ходу',
  ].join(' · ');
  @override
  String get littleData => 'мало данных';
  @override
  String get mistakesByGame => 'Ошибки по партиям';
  @override
  String gameStats(DateTime date, int mistakes, double? accuracy) => [
    day(date),
    _mistakes(mistakes),
    if (accuracy != null) 'точность ${percent(accuracy)}',
  ].join(' · ');
  @override
  String get older => 'Старые';
  @override
  String get newer => 'Новые';

  // Yangiliklar

  @override
  String get news => 'Новости';
  @override
  String get newsHint => 'Изменения в приложении и объявления';
  @override
  String get noNews => 'Новостей пока нет';
  @override
  String get noNewsText => 'Здесь мы расскажем о новых возможностях.';
  @override
  String get newsFailed => 'Новости не загрузились';
  @override
  String get newsFailedText => 'Проверьте интернет и попробуйте ещё раз.';

  // Masofaviy sozlamalar

  @override
  String get updateTitle => "Есть новая версия";
  @override
  String get updateAction => "Обновить";
  @override
  String get updateRequiredTitle => "Нужно обновление";
  @override
  String get updateRequiredText =>
      "Эта версия приложения больше не работает. Установите новую: ваши разборы и упражнения останутся на месте.";
  @override
  String get featureOffTitle => "Временно недоступно";
  @override
  String get featureOffText => "Мы чиним этот раздел. Скоро он вернётся.";

  // Statistika va fikrlar

  @override
  String get consentTitle => "Поможете улучшить приложение?";
  @override
  String get consentText =>
      "Если вы согласны, приложение будет сообщать, какие разделы открывают, завершены ли разборы и уроки, какие новости просмотрены и какие ошибки произошли. Так мы поймём, что нужно исправить и сколько людей видят новости.";
  @override
  String get consentNever =>
      "Имя пользователя, ваши партии и сведения о том, кто вы, никогда не отправляются.";
  @override
  String get consentLater =>
      "Это можно изменить в настройках в любой момент. Если отключить, уже отправленное будет удалено.";
  @override
  String get consentAccept => "Согласен";
  @override
  String get consentDecline => "Нет";
  @override
  String get statisticsSwitch => "Отправлять статистику и ошибки";
  @override
  String get statisticsSwitchHint =>
      "Без имени пользователя и партий. Если отключить, данные на сервере тоже удалятся";
  @override
  String get feedback => "Обратная связь";
  @override
  String get feedbackHint => "Напишите нам о проблеме или идее";
  @override
  String get feedbackText => "Сообщение";
  @override
  String get feedbackContact => "Контакт (необязательно)";
  @override
  String get feedbackContactHint =>
      "Если ждёте ответа, укажите email или Telegram";
  @override
  String get feedbackSend => "Отправить";
  @override
  String get feedbackSent => "Спасибо, сообщение получено";
  @override
  String get feedbackFailed =>
      "Не отправлено. Проверьте интернет и попробуйте ещё раз.";
  @override
  String feedbackKind(FeedbackKind kind) => switch (kind) {
    FeedbackKind.problem => "Проблема",
    FeedbackKind.idea => "Идея",
    FeedbackKind.other => "Другое",
  };
  @override
  String feedbackIncludes(String system, int build) =>
      "Вместе с сообщением отправятся язык и версия приложения и название системы: $system, версия $build.";

  // Boshqotirmalar

  @override
  String get puzzles => 'Задачи';
  @override
  String get puzzlesHint => 'Вилка, мат, связка: по теме и по вашему уровню.';
  @override
  String get puzzleTopics => 'Темы';
  @override
  String get dailyPuzzle => 'Задача дня';
  @override
  String get dailyPuzzleDone => 'На сегодня всё. Завтра будет новая.';
  @override
  String get findWinning => 'Найдите сильнейший ход';
  @override
  String get puzzleWrong => 'Не этот ход';
  @override
  String get puzzleWrongText =>
      'Подумайте, как ответит соперник, и поищите другой ход.';
  @override
  String puzzlesSolved(int solved, int total) => 'Решено: $solved из $total';
  @override
  String puzzleRating(int rating) => 'Рейтинг: $rating';
  @override
  String sideToMove(Side side) =>
      side == Side.white ? 'Ход белых' : 'Ход чёрных';
  @override
  String puzzleLevel(PuzzleLevel level) => switch (level) {
    PuzzleLevel.easy => 'Лёгкие',
    PuzzleLevel.medium => 'Средние',
    PuzzleLevel.hard => 'Трудные',
  };
  @override
  (String, String) puzzleTheme(PuzzleTheme theme) => switch (theme) {
    PuzzleTheme.mateIn1 => ('Мат в один ход', 'Поставьте мат сразу.'),
    PuzzleTheme.mateIn2 => (
      'Мат в два хода',
      'Что бы соперник ни ответил на первый ход, вторым вы ставите мат.',
    ),
    PuzzleTheme.mateIn3 => (
      'Мат в три хода',
      'Мат будет на третьем ходу, спастись соперник не может.',
    ),
    PuzzleTheme.backRankMate => (
      'Мат по последней горизонтали',
      'Короля заперли собственные пешки, и мат приходит по последней горизонтали.',
    ),
    PuzzleTheme.hangingPiece => (
      'Незащищённая фигура',
      'Заберите фигуру соперника, которую никто не защищает.',
    ),
    PuzzleTheme.fork => (
      'Вилка',
      'Одна фигура нападает сразу на две или больше.',
    ),
    PuzzleTheme.pin => (
      'Связка',
      'Если фигура уйдёт, откроется более ценная за ней.',
    ),
    PuzzleTheme.skewer => (
      'Сквозной удар',
      'Ценная фигура впереди уходит, и вы берёте ту, что за ней.',
    ),
    PuzzleTheme.discoveredAttack => (
      'Вскрытое нападение',
      'Одна фигура отходит и открывает линию атаки другой.',
    ),
    PuzzleTheme.deflection => (
      'Отвлечение',
      'Защитника заставляют уйти со своего места.',
    ),
    PuzzleTheme.trappedPiece => (
      'Пойманная фигура',
      'Фигуре некуда отступить: все поля под боем.',
    ),
    PuzzleTheme.promotion => (
      'Превращение пешки',
      'Доведите пешку до последней горизонтали.',
    ),
    PuzzleTheme.sacrifice => (
      'Жертва',
      'Отдайте фигуру, чтобы получить больше.',
    ),
  };

  // O'yinni boshlash

  @override
  String get startOfGame => 'Начало партии';
  @override
  String get startOfGameHint =>
      'Главные правила и известные дебюты: зачем делается каждый ход.';
  @override
  String startOfGameProgress(int learned, int total) =>
      'Изучено: $learned из $total';
  @override
  String get openingRulesTitle => 'Главные правила';
  @override
  String get openingRulesHint =>
      'Они работают в любом дебюте, даже если не заучивать ходы.';
  @override
  String get openingRulesOpen => 'Смотреть правила';
  @override
  String get withWhite => 'Белыми';
  @override
  String get withBlack => 'Чёрными';
  @override
  String get openingLearned => 'Изучено';
  @override
  String get whyThisWay => 'Почему так начинают?';
  @override
  String get openingPlan => 'Что делать дальше';
  @override
  String get openingCareful => 'Будьте осторожны';
  @override
  String get startLesson => 'Начать урок';
  @override
  String get previous => 'Назад';
  @override
  String get tryYourself => 'Сыграть самому';
  @override
  String get backToLesson => 'К уроку';
  @override
  String get yourLessonMove => 'Ваш ход';
  @override
  String get opponentReplies => 'Соперник отвечает';
  @override
  String get repeatLesson =>
      'Повторите ходы урока. За соперника ходит приложение.';
  @override
  String get notLessonMove => 'В уроке другой ход';
  @override
  String get notLessonMoveText =>
      'Возможно, он тоже неплох, но сейчас мы учим этот дебют. Попробуйте ещё раз или возьмите подсказку.';
  @override
  String get openingDone => 'Дебют изучен!';
  @override
  String get openingDoneText =>
      'Вы нашли все ходы до конца. Если соперник сыграет иначе, опирайтесь на главные правила.';

  // Endshpil darslari

  @override
  String get endgames => 'Окончание партии';
  @override
  String get endgamesHint =>
      'Как довести выигрыш до конца и спасти трудную позицию. В конце каждого урока вы играете против Stockfish.';
  @override
  String get endgamesCardHint =>
      'Поставить мат, провести пешку и удержать ничью.';
  @override
  String get mainIdea => 'Главная идея';
  @override
  String endgameGoal(EndgameGoal goal) => switch (goal) {
    EndgameGoal.mate => 'Поставьте мат',
    EndgameGoal.win => 'Выиграйте',
    EndgameGoal.draw => 'Удержите ничью',
  };
  @override
  String get playEngine => 'Сыграть со Stockfish';
  @override
  String get endgameFreeMoves =>
      'Повторять ходы урока необязательно: подходит любой ход, который сохраняет результат.';
  @override
  String endgameHold(int played, int total) =>
      'Продержитесь ещё ${ruCount(total - played, 'ход', 'хода', 'ходов')}.';
  @override
  String get checkingMove => 'Движок думает';
  @override
  String endgameReplied(String move) => 'Ответ соперника: $move.';
  @override
  String get stalemateSlip =>
      'Пат! У соперника нет ходов, а шаха нет, это ничья. Ход отменён, найдите другой.';
  @override
  String get winSlip =>
      'После этого хода соперник спасается на ничью. Ход отменён, найдите другой.';
  @override
  String get drawSlip =>
      'После этого хода соперник выигрывает. Ход отменён, найдите другой.';
  @override
  String get endgameDrawn => 'Получилась ничья';
  @override
  String get endgameDrawnText =>
      'Позиция повторилась трижды или 50 ходов прошли без результата. Вспомните план и начните заново.';
  @override
  String endgameDone(EndgameGoal goal) => goal == EndgameGoal.draw
      ? 'Ничья удержана!'
      : goal == EndgameGoal.mate
      ? 'Мат!'
      : 'Выигрыш обеспечен!';
  @override
  String endgameDoneText(int moves) =>
      'Вы справились против Stockfish за ${ruCount(moves, 'ход', 'хода', 'ходов')}. Повторите через несколько дней, чтобы запомнить.';

  // Vaqt sarfi

  @override
  String get timeUse => 'Как вы тратите время';
  @override
  String get timeUseHint =>
      'Серьёзных ошибок на 100 ваших ходов после 10-го. Нажмите, чтобы потренироваться.';
  @override
  String pace(Pace pace) => switch (pace) {
    Pace.rushed => 'В спешке',
    Pace.normal => 'В обычном темпе',
    Pace.long => 'После долгих раздумий',
    Pace.low => 'Когда время на исходе',
  };
  @override
  String rushedMistakes(int count, int total) =>
      'В спешке, хотя время было: $count из ${ruCount(total, 'ошибки', 'ошибок', 'ошибок')}.';
  @override
  String paceAdvice(Pace? worst) => switch (worst) {
    Pace.rushed => 'В спешке вы ошибаетесь чаще. Перед ходом проверьте, на что нападает соперник.',
    Pace.long => 'Долгие раздумья тоже часто кончаются ошибкой. Выберите 2-3 хода и сравнивайте только их.',
    Pace.low => 'Ошибок больше, когда время на исходе. Решайте быстрее в середине партии и берегите время на конец.',
    _ => 'Пока темп заметно не влияет на число ошибок.',
  };
  @override
  String get longThinks => 'Самые долгие ходы';
  @override
  String get longThinksHint => 'Нажмите, чтобы открыть партию.';
  @override
  String longThink(DateTime date, int number, String san) =>
      'Ход $number, $san · ${day(date)}';
  @override
  String thinkTime(Duration time) => time.inSeconds < 60
      ? '${time.inSeconds} с'
      : '${time.inMinutes} мин ${time.inSeconds % 60} с';
  @override
  String longThinkNote({
    required double share,
    required bool isMistake,
    required bool ranLow,
  }) => [
    '${percent(100 * share)} времени',
    if (isMistake) 'и всё равно ошибка',
    if (ranLow) 'потом не хватило времени',
  ].join(' · ');
  @override
  String get gameNotLoaded =>
      'Не удалось загрузить партию. Проверьте интернет.';
}
