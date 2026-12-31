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
import 'coach_strings_en.dart';
import 'strings.dart';

/// `1 game`, `5 games`.
String enCount(int count, String one, [String? many]) =>
    '$count ${count == 1 ? one : many ?? '${one}s'}';

/// Ekranlardagi barcha matnlar, inglizcha.
class EnStrings implements Strings {
  const EnStrings();

  @override
  AppLanguage get language => AppLanguage.en;

  @override
  CoachStrings get coach => const EnCoachStrings();

  // Umumiy

  @override
  String get cancel => 'Cancel';
  @override
  String get close => 'Close';
  @override
  String get delete => 'Delete';
  @override
  String get stop => 'Stop';
  @override
  String get tryAgain => 'Try again';
  @override
  String get toTop => 'Back to top';
  @override
  String get chooseGame => 'Choose a game';
  @override
  String get computing => 'Calculating...';
  @override
  String get you => 'you';

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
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
      0 => 'Today',
      1 => 'Yesterday',
      _ => '${d.day} ${_months[d.month - 1]}${withYear ? ' ${d.year}' : ''}',
    };
    return hasTime(d) ? '$day ${formatTime(d)}' : day;
  }

  @override
  String aboutTime(Duration time) {
    final seconds = time.inMilliseconds / 1000;
    return seconds <= 55
        ? '~${(seconds / 10).ceil().clamp(1, 6) * 10} seconds'
        : '~${enCount((seconds / 60).ceil(), 'minute')}';
  }

  @override
  String bytes(int bytes) => formatBytes(bytes);

  @override
  String networkError(Object error, ChessSite site) => switch (error) {
    SiteException(isNotFound: true) => 'No such user on ${site.title}.',
    SiteException(isRateLimited: true) =>
      'Too many requests. Try again in a minute.',
    SiteException(:final statusCode) => '${site.title} error: $statusCode.',
    _ => 'Could not reach ${site.title}. Check your internet connection.',
  };

  // Kirish sahifasi

  @override
  String get addProfile => 'Add profile';
  @override
  String get slogan => 'From patzer to grandmaster';
  @override
  String get homeTitle => 'See what went wrong in your game';
  @override
  String get homeText =>
      'Your Lichess and Chess.com games are analysed for free. Every mistake '
      'is explained in plain words and the right move is shown on the board.';
  @override
  String usernameLabel(ChessSite site) => '${site.title} username or link';
  @override
  String get usernameInvalid => 'Enter a username or a profile link.';
  @override
  String get loading => 'Loading...';
  @override
  String get showMyGames => 'Show my games';
  @override
  String get noPasswordNeeded =>
      'No password needed: only public games are read.';
  @override
  String get homeExample => 'Example: now your opponent has mate in 1.';

  // O'yinlar ro'yxati va profillar

  @override
  String get profileMenu => 'Profile menu';
  @override
  String get openProfile => 'Open profile';
  @override
  String get logOut => 'Log out';
  @override
  String get logOutAction => 'Log out and clear';
  @override
  String logOutTitle(String username) => 'Log out of $username?';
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
      '${analysing ? 'The running analysis will stop. ' : ''}'
      'Everything this profile keeps on the device will be deleted: '
      '${enCount(analyses, 'analysis', 'analyses')}, '
      '${enCount(exercises, 'exercise')} and '
      '${enCount(favorites, 'favourite game')}. '
      '${imported == 0 ? '' : '${enCount(imported, 'game')} added from PGN will go too. '}'
      '${coach ? 'Your games with the coach will go too. ' : ''}'
      "${friends ? "Opponents in your friends' style will go too. " : ''}"
      'Your games on ${site.title} '
      'stay where they are.';

  @override
  String profileInfo(ChessSite site, int? games) =>
      [site.title, if (games != null) enCount(games, 'game')].join(' · ');
  @override
  String get refreshGames => 'Refresh games';
  @override
  String newGames(int count) =>
      count == 0 ? 'No new games.' : '${enCount(count, 'new game')} added.';
  @override
  String get noGames => 'No games.';
  @override
  String get allGamesLoaded => 'All games loaded.';

  @override
  String get pgnGames => 'PGN games';
  @override
  String get noPgnGamesTitle => 'Played somewhere else?';
  @override
  String get noPgnGamesText =>
      'Add a game from a tournament or another site as PGN: it will be '
      'analysed and turned into exercises too.';
  @override
  String get addPgn => 'Add PGN';
  @override
  String get addPgnHint =>
      'PGN is a text record of a chess game. Many sites and programs can save '
      'it as a file. One file may hold several games.';
  @override
  String get choosePgnFile => 'Choose a file';
  @override
  String get pastePgn => 'Or paste the PGN text here';
  @override
  String get pgnTooBig => 'Too big: 5 MB at most.';
  @override
  String get pgnFileError => 'The file could not be read.';
  @override
  String pgnFound(int games) => games == 0
      ? 'No games to add were found.'
      : '${enCount(games, 'game')} found.';
  @override
  String pgnUnreadable(int games) =>
      '${enCount(games, 'game')} could not be read.';
  @override
  String pgnUnfinished(int games) =>
      '${enCount(games, 'game')} without a result. Only finished games are '
      'added.';
  @override
  String get whoAreYou => 'Which one is you?';
  @override
  String get whoAreYouHint =>
      "Only this player's games are added, and mistakes are counted for them.";
  @override
  String allPlayers(int count) => 'All players ($count)';
  @override
  String gameCount(int games) => enCount(games, 'game');
  @override
  String addGames(int games) =>
      games == 0 ? 'Choose a player' : 'Add ${enCount(games, 'game')}';
  @override
  String pgnAdded(int games) => games == 0
      ? 'No new games: these were added before.'
      : '${enCount(games, 'game')} added.';
  @override
  String selectedCount(int games) => '$games selected';
  @override
  String removeGamesTitle(int games) => 'Delete ${enCount(games, 'game')}?';
  @override
  String get removeGamesText =>
      'Their analysis and exercises will be deleted too. To get the games '
      'back you will have to add the PGN again.';
  @override
  String get favoriteGames => 'Favourite games';
  @override
  String favorites(int count) =>
      count == 0 ? 'Favourites' : 'Favourites ($count)';
  @override
  String get addFavorite => 'Add to favourites';
  @override
  String get removeFavorite => 'Remove from favourites';
  @override
  String get noFavoritesTitle => 'No favourite games yet';
  @override
  String get noFavoritesText =>
      'Tap the star next to a game. It stays here, and its analysis is kept '
      'when old ones are cleared.';

  // Qidirish va saralash

  @override
  String get searchHint => 'Opponent or opening';
  @override
  String get clearSearch => 'Clear search';
  @override
  String get filterTooltip => 'Sort and filter';
  @override
  String get removeFilter => 'Remove';
  @override
  String get sortTitle => 'Order';
  @override
  String gameSort(GameSort sort) => switch (sort) {
    GameSort.newest => 'Newest first',
    GameSort.strongestOpponent => 'Strongest opponents first',
    GameSort.lowestAccuracy => 'Lowest accuracy first',
  };
  @override
  String get resultTitle => 'Result';
  @override
  String gameResult(GameResult result) => switch (result) {
    GameResult.win => won,
    GameResult.draw => drawn,
    GameResult.loss => lost,
  };
  @override
  String get sideTitle => 'My colour';
  @override
  String playedSide(Side side) => side == Side.white ? white : black;
  @override
  String get speedTitle => 'Time control';
  @override
  String get analysisTitle => 'Analysis';
  @override
  String analysedState(bool analysed) => analysed ? 'Analysed' : 'Not analysed';
  @override
  String get clearFilter => 'Clear';
  @override
  String get applyFilter => 'Show';
  @override
  String foundGames(int found, int total) =>
      '${enCount(total, 'game')} checked, $found matching.';
  @override
  String get searchFurther => 'Look through older games';
  @override
  String get noMatches => 'No matching games.';
  @override
  String get noMatchesYet => 'No matching games so far.';
  @override
  String get clearAll => 'Clear search and filter';

  // O'yin kartasi

  @override
  String playerName(ChessPlayer player) => switch (player.aiLevel) {
    final level? => 'Computer (level $level)',
    null => player.name ?? 'Anonymous',
  };
  @override
  String get won => 'Win';
  @override
  String get lost => 'Loss';
  @override
  String get drawn => 'Draw';
  @override
  String get notPlayed => 'Not played';
  @override
  String get unrated => 'unrated';
  @override
  String moveCount(int count) => enCount(count, 'move');
  @override
  String get notAnalysed => 'Not analysed yet';
  @override
  String get analyse => 'Analyse';
  @override
  String get gameMenu => 'Game menu';
  @override
  String get yourAccuracy => 'Your accuracy';

  @override
  String speed(String speed) => switch (speed) {
    'ultraBullet' => 'UltraBullet',
    'bullet' => 'Bullet',
    'blitz' => 'Blitz',
    'rapid' => 'Rapid',
    'classical' => 'Classical',
    'correspondence' => 'Correspondence',
    _ => speed,
  };

  @override
  String gameStatus(String status) => switch (status) {
    'mate' => 'checkmate',
    'resign' => 'resignation',
    'outoftime' => 'out of time',
    'timeout' => 'opponent left',
    'stalemate' => 'stalemate',
    'draw' => 'draw',
    'aborted' => 'aborted',
    'noStart' => 'not started',
    _ => status,
  };

  // O'yin sahifasi

  @override
  String get game => 'Game';
  @override
  String get legendTooltip => 'What do the symbols mean?';
  @override
  String get more => 'More';
  @override
  String get flipBoard => 'Flip the board';
  @override
  String get clearAnalysis => 'Delete analysis';
  @override
  String get clearAnalysisTitle => 'Delete the analysis?';
  @override
  String get clearAnalysisText =>
      'The game itself stays, and you can analyse it again at any time.';
  @override
  String get unreadableGame => 'The moves of this game could not be read.';
  @override
  String startAnalysis(Duration time) => 'Start analysis (${aboutTime(time)})';
  @override
  String deeperAnalysis(Duration time) =>
      'Deeper analysis (${aboutTime(time)})';
  @override
  String get analyseWithStrongEngine => 'Analyse with the strong engine';
  @override
  String analysisLeft(
    Duration time, {
    required bool strong,
    required bool deep,
  }) {
    final name = strong
        ? strongEngine
        : deep
        ? 'Deep analysis'
        : 'Analysis';
    return '$name: ${aboutTime(time)} left';
  }

  @override
  String get stopping => 'Stopping...';
  @override
  String get deepResultTitle => 'Deep analysis result';
  @override
  String get deepResultSame =>
      'Nothing changed: the normal analysis was confirmed.';
  @override
  String deepResultSummary({
    required int cancelled,
    required int found,
    required int changed,
  }) {
    final parts = [
      if (cancelled > 0) '${enCount(cancelled, 'mistake')} cancelled',
      if (found > 0) '${enCount(found, 'new mistake')} found',
      if (changed > 0) '${enCount(changed, 'mistake')} refined',
    ];
    return '${parts.join(', ')}.';
  }

  @override
  String get reviewCancelled => 'not a mistake after all';
  @override
  String get reviewFound => 'a mistake after all';
  @override
  String get reviewRegraded => 'graded differently';
  @override
  String get reviewNewBest => 'a different move was better';
  @override
  String showMore(int count) => '$count more';
  @override
  String get previousMove => 'Previous move';
  @override
  String get nextMove => 'Next move';
  @override
  String keyMoments(int count) =>
      count == 0 ? 'Key moments' : 'Key moments ($count)';
  @override
  String nextMoment(int number, int count) => 'Next moment ($number/$count)';
  @override
  String get gameUnfinished => 'The game can be analysed once it is over.';
  @override
  String get variantUnsupported =>
      'Analysis is not available for this variant yet.';
  @override
  String get engineMissing => 'Stockfish is not available on this device yet.';
  @override
  String get engineFailed =>
      'The analysis stopped: Stockfish did not respond. Reopen the game.';

  @override
  String get calculating => 'Calculating';
  @override
  String whiteWinChance(int percent) => "White's winning chances: $percent%";
  @override
  String get chartTitle => 'How the game went (top: you are winning)';
  @override
  String get gameStart => 'Start';
  @override
  String get accuracy => 'Accuracy';
  @override
  String get white => 'White';
  @override
  String get black => 'Black';

  // Video

  @override
  String get videoTitle => 'Make a video';
  @override
  String get makeVideo => 'Video';
  @override
  String get videoMoment => 'One move';
  @override
  String get videoRange => 'A part';
  @override
  String get videoFull => 'Whole game';
  @override
  String get videoOwnLine => 'Build my own line';
  @override
  String get videoEditLine => 'Edit the line';
  @override
  String get lineTitle => 'My own line';
  @override
  String get lineHint =>
      'Play moves for both sides: the video is made from them. Choose where '
      'to start with the buttons below.';
  @override
  String get lineFromStart => 'From the start of the game';
  @override
  String lineFrom(String move) => 'After $move';
  @override
  String get lineClear => 'Clear the moves';
  @override
  String get lineDone => 'Done';
  @override
  String get videoVertical => 'Vertical';
  @override
  String get videoSquare => 'Square';
  @override
  String get videoNames => 'Show player names';
  @override
  String get videoWithSound => 'With sound';
  @override
  String get videoSoundHint => 'You will hear it in the finished video';
  @override
  String videoFromTo(String from, String to) => 'From $from to $to';
  @override
  String videoLength(int seconds) => '${enCount(seconds, 'second')}, MP4';
  @override
  String get videoCreate => 'Create the video';
  @override
  String videoCreating(int percent) => 'Creating the video: $percent%';
  @override
  String get videoShare => 'Share';
  @override
  String get videoSave => 'Save';
  @override
  String get videoSaved => 'Saved to the gallery.';
  @override
  String get videoSaveUnsupported =>
      'This Android version cannot save to the gallery. Use "Share".';
  @override
  String get videoSaveDenied =>
      'No access to Photos. Allow it in iPhone Settings or use "Share".';
  @override
  String get videoInDownloads => 'The video is in your Downloads folder.';
  @override
  String get videoReveal => 'Show in folder';
  @override
  String get videoFailed => 'The video could not be created. Try again.';
  @override
  String get videoMate => 'Checkmate!';
  @override
  String get videoSacrifice => 'A sacrifice, and still the strongest move.';

  // Tahlildan oldingi ogohlantirishlar

  @override
  String lowBatteryTitle(int percent) => 'Low battery: $percent%';
  @override
  String get lowBatteryText =>
      'Analysis drains the battery quickly. Better plug in and then continue.';
  @override
  String get continueAnyway => 'Continue anyway';
  @override
  String lowStorageTitle(int freeBytes) =>
      'Low on space: ${bytes(freeBytes)} left';
  @override
  String get lowStorageText =>
      'The analysis might not be saved. Free up space by removing files you '
      'do not need.';
  @override
  String lowStorageClean({
    required int count,
    required int bytes,
    required int kept,
  }) =>
      'You can clear ${enCount(count, 'old analysis', 'old analyses')} and '
      'free ${this.bytes(bytes)}. ${recentKept(kept)}';
  @override
  String get cleanAndStart => 'Clear old ones and start';
  @override
  String get startAnyway => 'Start anyway';
  @override
  String get strongOfferTitle => 'Want a stronger engine?';
  @override
  String strongOfferText(int bytes) =>
      'It finds subtle mistakes more reliably. A one-time download of '
      '${this.bytes(bytes)}, Wi-Fi recommended.';
  @override
  String get continueWithCurrent => 'Continue with the current one';

  // Sozlamalar

  @override
  String get settings => 'Settings';
  @override
  String get languageTitle => 'Language';
  @override
  String get themeTitle => 'Theme';
  @override
  String themeMode(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Same as device',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };
  @override
  String get boardTitle => 'Board colour';
  @override
  String boardTheme(BoardTheme board) => switch (board) {
    BoardTheme.pine => 'Green',
    BoardTheme.brown => 'Brown',
    BoardTheme.blue => 'Blue',
    BoardTheme.purple => 'Purple',
    BoardTheme.grey => 'Grey',
  };
  @override
  String get analysisSettings => 'Analysis';
  @override
  String analysisLevel(AnalysisLevel level) => switch (level) {
    AnalysisLevel.fast => 'Fast',
    AnalysisLevel.normal => 'Normal',
    AnalysisLevel.thorough => 'Thorough',
  };
  @override
  String analysisLevelHint(Duration time) =>
      'A 40-move game takes ${aboutTime(time)}. Applies to new analyses.';
  @override
  String get autoAnalyse => 'Start analysis when a game is opened';
  @override
  String get enginePowerTitle => 'Engine power';
  @override
  String enginePower(EnginePower power) => switch (power) {
    EnginePower.saver => 'Saver',
    EnginePower.normal => 'Normal',
    EnginePower.strong => 'Strong',
  };
  @override
  String enginePowerHint(EnginePower power) => switch (power) {
    EnginePower.saver =>
      'The computer stays quiet and cool, but the analysis is shallower.',
    EnginePower.normal => 'Analysis does not slow down your other work.',
    EnginePower.strong =>
      'The deepest analysis. The computer may be slower while it runs.',
  };
  @override
  String get storageHint => 'Saved analyses and used space';
  @override
  String get privacyPolicy => 'Privacy policy';
  @override
  String get privacyPolicyHint => 'What happens to your data';
  @override
  String get sourceCode => 'Source code';
  @override
  String get sourceCodeHint => 'The app is open source under GPL-3.0';
  @override
  String get licenses => 'Licences';
  @override
  String get licensesHint => 'Stockfish and other open-source software';
  @override
  String get independentApp =>
      'Patzer2GM is an independent app. It is not affiliated with or endorsed '
      'by Lichess or Chess.com.';
  @override
  String linkNotOpened(String link) => 'Could not open the link: $link';

  // Xotira va kuchli dvijok

  @override
  String get storage => 'Storage';
  @override
  String savedAnalyses(String username) => '$username: saved analyses';
  @override
  String get noSavedAnalyses => 'No saved analyses yet.';
  @override
  String analysesSize(int count, int bytes) =>
      '${enCount(count, 'analysis', 'analyses')}, ${this.bytes(bytes)}';
  @override
  String freeSpace(int bytes) => '${this.bytes(bytes)} free on this device.';
  @override
  String get cleanOldTitle => 'Clear old analyses?';
  @override
  String cleanOld(int count) => 'Clear old ones ($count)';
  @override
  String recentKept(int count) => 'The latest $count and favourites are kept.';
  @override
  String get cleanAllTitle => 'Clear all analyses?';
  @override
  String get cleanAll => 'Clear all';
  @override
  String cleanText(int count, int bytes) =>
      '${enCount(count, 'analysis', 'analyses')} will be deleted, freeing '
      '${this.bytes(bytes)}. Your games, favourites and exercises stay, and '
      'games can be analysed again.';
  @override
  String get clean => 'Clear';
  @override
  String get strongEngine => 'Strong engine';
  @override
  String strongEngineText(int bytes) =>
      'Finds subtle mistakes more reliably in deep analysis. Takes '
      '${this.bytes(bytes)}.';
  @override
  String get download => 'Download';
  @override
  String resumeDownload(String percent) => 'Resume ($percent)';
  @override
  String downloadNoSpace({required int needed, required int free}) =>
      'Not enough space: ${bytes(needed)} needed, ${bytes(free)} free.';
  @override
  String get downloadNotSaved =>
      'The file could not be saved. Check the free space.';
  @override
  String get downloadFailed =>
      'The download failed. Check your internet connection and resume.';

  // Yurish izohi kartasi

  @override
  String get moveComputing => 'This move is still being calculated...';
  @override
  String get overviewRunning =>
      'Stockfish is going through your game. You can start looking at the '
      'moves right away.';
  @override
  String get overviewIdle => 'Go through the moves with the buttons below.';
  @override
  String gameSummary({
    required int blunders,
    required int mistakes,
    required int good,
  }) {
    final errors = [
      if (blunders > 0) enCount(blunders, 'blunder'),
      if (mistakes > 0) enCount(mistakes, 'mistake'),
    ].join(' and ');
    final found = enCount(good, 'precise move');
    if (errors.isEmpty) {
      return 'Great game! No big mistakes'
          '${good > 0 ? ', and you found $found' : ''}.';
    }
    final them = blunders + mistakes == 1 ? 'it' : 'them';
    return good > 0
        ? "You found $found. You also made $errors: let's look at $them "
              'together.'
        : "You made $errors in this game: let's look at $them together.";
  }

  @override
  String practiceMistakes(int count) => 'Practise the mistakes ($count)';

  @override
  String movedBy(String move, {required bool mine}) =>
      '${mine ? 'You' : 'Opponent'}: $move';
  @override
  String get opponentIdea => "Opponent's idea";
  @override
  String get showOnBoard => 'Show on board';
  @override
  String get hide => 'Hide';
  @override
  String get playedBest => 'This is exactly what you played';

  @override
  String betterMove({required bool mine}) =>
      mine ? 'A better move for you' : 'A better move for your opponent';
  @override
  String bestReply({required bool mine}) =>
      mine ? 'Your strongest reply' : "Opponent's strongest reply";
  @override
  String reviewPage(ReviewPage page) => switch (page) {
    ReviewPage.what => 'What',
    ReviewPage.why => 'Why',
    ReviewPage.better => 'Better',
    ReviewPage.reply => 'Reply',
    ReviewPage.tip => 'Tip',
  };
  @override
  String get whyTitle => 'Why did this happen?';
  @override
  String get differenceTitle => 'What is the difference?';
  @override
  String get benefitTitle => 'What is good about it?';
  @override
  String get alternativeTitle => 'What if you play another move?';
  @override
  String get rememberTitle => 'Remember';
  @override
  String get winChance => 'Your winning chances';
  @override
  String get turningPoint => 'The game turned here';
  @override
  String moveNumber(int number) => 'Move $number';
  @override
  String get playLine => 'Play it on the board';
  @override
  String get previewText =>
      'Look at the board: this is a sample line, not the actual game.';
  @override
  String get backToGame => 'Back to the game';
  @override
  String bestContinuation({required bool mine}) =>
      mine ? "Then your strongest move" : "Then your opponent's strongest move";
  @override
  String get noClearIdea => 'This is the most useful move here.';

  // Belgilar izohi

  @override
  String get drawingTitle => 'Right mouse button';
  @override
  String get drawingText =>
      'Press and drag: an arrow. Click a square: a circle. Shift draws red, '
      'Alt blue, both together yellow. The left button clears everything.';
  @override
  String get legendTitle => 'What does this mean?';
  @override
  String get goldLine => 'Gold arrow';
  @override
  String get goldLineText => 'The idea of the move: what it attacks or defends';
  @override
  String get greenLine => 'Green arrow';
  @override
  String get greenLineText => 'The move that would have been better for you';
  @override
  String get blueLine => 'Blue arrow';
  @override
  String get blueLineText =>
      "The strongest reply: your opponent's after your move, yours after "
      'theirs';
  @override
  String get redLine => 'Red arrow and circle';
  @override
  String get redLineText =>
      'The cause of the mistake: which piece is in danger and what attacks it';
  @override
  String get orangeLine => 'Orange arrow';
  @override
  String get orangeLineText => 'The move you actually played';

  // Bo'limlar va asosiy sahifa

  @override
  String tab(MainTab tab) => switch (tab) {
    MainTab.home => 'Home',
    MainTab.training => 'Practice',
    MainTab.play => 'Play',
    MainTab.stats => 'Stats',
    MainTab.settings => settings,
  };
  @override
  String get playTitle => 'Who do you want to play?';
  @override
  String get playWithCoach => 'Play with the coach';
  @override
  String get chooseFriend => 'Choose a friend';
  @override
  String get myMistakes => 'My mistakes';
  @override
  String get previousMistake => 'Previous mistake';
  @override
  String get nextMistake => 'Next mistake';
  @override
  String get findRightMove => 'Find the right move';
  @override
  String get unknownPlayer => 'Anonymous';
  @override
  String against(String name) => 'Game with $name';

  // Mashq

  @override
  String get training => 'Practise my mistakes';
  @override
  String get trainingCardEmpty =>
      'Analyse a game and your mistakes turn into exercises here.';
  @override
  String get trainingCardDone => "Today's exercises are done.";
  @override
  String trainingCardDue(int count) => '${enCount(count, 'exercise')} ready';
  @override
  String dueParts({required int repeats, required int fresh}) => [
    if (repeats > 0) '$repeats to repeat',
    if (fresh > 0) '$fresh new',
  ].join(' · ');
  @override
  String get startTraining => 'Start';
  @override
  String learnedHint(int times) =>
      'An exercise is learned once you solve it $times times without help.';
  @override
  String get scheduleTitle => 'Next days';
  @override
  String get scheduleHint =>
      'A solved exercise comes back later and later: that is how it sticks.';
  @override
  String dayAhead(DateTime date, int days) =>
      days == 1 ? 'Tomorrow' : '${date.day} ${_months[date.month - 1]}';
  @override
  String get laterDays => 'Later';
  @override
  String get topicsTitle => 'By kind of mistake';
  @override
  String get topicsHint =>
      'Each mistake belongs to one kind only. The sections below list the same mistakes, sorted another way.';
  @override
  String get byTime => 'By time';
  @override
  String get allMistakesDone =>
      'All done for now. New mistakes and those due for review will appear here.';
  @override
  String get timeTrouble => 'Mistakes in time trouble';
  @override
  String get noExercisesTitle => 'No exercises yet';
  @override
  String get noExercisesText =>
      'Analyse one of your games. If it has a serious mistake, an exercise '
      'appears here: you find the right move where you went wrong.';
  @override
  String get trainingDoneTitle => "Today's exercises are done";
  @override
  String learned(int count, int total) => 'Learned: $count / $total.';
  @override
  String get analyseForMore => 'Analyse more games to get new exercises.';
  @override
  String nextTraining(int days) =>
      'Next one ${days <= 1 ? 'tomorrow' : 'in $days days'}.';
  @override
  String get backToGames => 'Back to games';
  @override
  String get practiceAnyway => 'Practise anyway';
  @override
  String restoreRemoved(int count) => 'Bring back removed ones ($count)';
  @override
  String get allFoundTitle => 'Great! You found them all';
  @override
  String get sessionOverTitle => 'Session finished';
  @override
  String get removedNotShown => 'Removed exercises will not appear again.';
  @override
  String sessionResult({required int found, required int total}) =>
      'You solved $found of $total on the first try. They come back '
      'tomorrow and on later days: that is how they stick.';
  @override
  String continueTraining(int count) => 'Continue ($count more)';
  @override
  String get finish => 'Finish';

  @override
  String get findBetter => 'Find a better move';
  @override
  String get findAgain => 'Try once more';
  @override
  String get findNext => 'Correct! Now find the next move';
  @override
  String opponentReplied(String move) => 'Opponent replied: $move.';
  @override
  String youPlayed(String move) => 'You played: $move';
  @override
  String playedInGame(String move) => 'In the game: $move';
  @override
  String repeatedMistake(int games) =>
      'You went wrong in this position in ${enCount(games, 'game')}.';
  @override
  String get checking => 'Checking...';
  @override
  String get uncheckedTitle => 'The move could not be checked';
  @override
  String get uncheckedText =>
      'The engine did not respond. This does not count as a mistake: try '
      'again or show the answer.';
  @override
  String get correct => 'Correct!';
  @override
  String get opponentThinking => 'Opponent is replying...';
  @override
  String get sameMistake => 'The same mistake as in the game';
  @override
  String get notGoodMove => 'Not a good move';
  @override
  String get strongerExists => 'There is a stronger move.';
  @override
  String get rightAnswer => 'The right answer';
  @override
  String get alsoGood => 'Also a good move!';
  @override
  String get foundMate => 'Checkmate! Well done!';
  @override
  String get foundBest => 'Well done, you found it!';
  @override
  String strongest(String move) => 'The strongest: $move.';
  @override
  String get youWhite => 'You play White';
  @override
  String get youBlack => 'You play Black';
  @override
  String opponent(String name) => 'against $name';
  @override
  String get hint => 'Hint';
  @override
  String get mateHere => 'There is a mate here!';
  @override
  String get showAnswer => 'Show the answer';
  @override
  String get showContinuation => 'Show the rest';
  @override
  String get next => 'Next';
  @override
  String get finishSession => 'Finish';
  @override
  String get removeExercise => 'I do not need this exercise';
  @override
  String get removeExerciseTitle => 'Remove this exercise?';
  @override
  String get removeExerciseText =>
      'It will not appear again. You can bring it back from the page shown '
      'when the exercises are finished.';
  @override
  String get remove => 'Remove';

  // Bir nechta o'yin tahlili

  @override
  String batchTile(int count) => 'Analyse $count games';
  @override
  String get batchTileText => 'All at once';
  @override
  String get choosingGames => 'Looking for games...';
  @override
  String get batchTitle => 'Which games should be analysed?';
  @override
  String latestGames(int count) =>
      count == 1 ? 'Latest game' : 'Latest $count games';
  @override
  String get latestGamesText =>
      'Recommended: the statistics will show how you really play.';
  @override
  String latestLosses(int count) =>
      count == 1 ? 'Latest loss' : 'Latest $count losses';
  @override
  String get latestLossesText =>
      'Shows why you are losing. The statistics will look worse than usual.';
  @override
  String get chooseManually => 'Let me choose';
  @override
  String chooseManuallyText(int count) =>
      'Pick up to $count games from the list.';
  @override
  String batchNote({required bool continues}) => continues
      ? 'Analysed games are not calculated again. The analysis continues '
            'even if you leave the app.'
      : 'Analysed games are not calculated again. Keep the app open while '
            'the analysis runs.';
  @override
  String get workChannel => 'Analysis progress';
  @override
  String get workGame => 'Game analysis';
  @override
  String workBatch(int number, int total) => 'Analysis: $number / $total';
  @override
  String workLeft(Duration time) => '${aboutTime(time)} left';
  @override
  String get workGameDone => 'The game is analysed';
  @override
  String get workGameDoneText => 'Tap to see the result.';
  @override
  String get workPaused => 'The analysis stopped';
  @override
  String get workPausedText => 'Open the app to continue.';
  @override
  String get nothingToAnalyse => 'No matching games without analysis.';
  @override
  String selectionHint(int count) =>
      'Pick up to $count games to analyse. Analysed ones are faded.';
  @override
  String selected(int count, int max) => '$count / $max selected';
  @override
  String batchProgress(int done, int total) =>
      'Analysis: $done / $total games ready';
  @override
  String batchLeft(Duration time) =>
      '${aboutTime(time)} left. You can browse games meanwhile.';
  @override
  String get batchWaiting => 'Paused: Stockfish is busy on another page.';
  @override
  String batchPaused(int done, int total) =>
      'Analysis stopped: $done / $total ready';
  @override
  String get batchPausedText => 'Finished games are saved.';
  @override
  String continueBatch(int left) => 'Continue with the remaining $left';
  @override
  String leaveBatchTitle(int done, int total) =>
      'Analysis running: $done / $total ready';
  @override
  String get leaveBatchText =>
      'Switching profiles stops the analysis. You can continue it when you '
      'come back to this profile.';
  @override
  String get leaveBatch => 'Stop and switch';
  @override
  String batchDone(int count) => '${enCount(count, 'game')} analysed';
  @override
  String get batchDoneText =>
      'See which mistake you make most often and practise it.';
  @override
  String get showStats => 'Show statistics';
  @override
  String get batchFailed => 'The analysis stopped';
  @override
  String batchFailedText(int done, int total) =>
      'Stockfish did not respond. $done of $total are ready, and you can '
      'continue with the rest.';

  // Xatolar statistikasi

  static String _decimal(double value) =>
      value.toStringAsFixed(1).replaceFirst('.0', '');

  // Do'st uslubidagi raqib

  @override
  String get friendsTitle => "Opponent in a friend's style";
  @override
  String get friendsIntro =>
      "The app learns your friend's openings and strength from their public "
      'games. Then you can practise against an opponent who plays in their '
      'style.';
  @override
  String get friendsPrivacy =>
      'Only public games are used, and they stay on this device.';
  @override
  String get addFriend => 'Add a friend';
  @override
  String get add => 'Add';
  @override
  String get frequentOpponents => 'People you often play';
  @override
  String friendsFull(int max) =>
      'You can keep up to $max friends. Remove one to add another.';
  @override
  String get noFriendGames =>
      'This player has no public games of standard chess.';
  @override
  String friendStyle(String name) => 'In the style of $name';
  @override
  String friendBasis(int games, int mutual) =>
      'Learned from ${enCount(games, 'public game')}'
      '${mutual > 0 ? ', $mutual of them with you' : ''}.';
  @override
  String studying(int percent) => 'Learning their strength: $percent%';
  @override
  String get studyingNote =>
      'You can already play: the openings are ready, and the strength is that '
      'of an average amateur for now.';
  @override
  String get studyWaiting => 'Learning their strength is waiting its turn';
  @override
  String get studyLowBattery =>
      'Low battery: learning their strength is paused.';
  @override
  String get studyFailed => 'Could not learn their strength.';
  @override
  String get continueStudy => 'Continue';
  @override
  String get likenessTitle => 'What is alike?';
  @override
  String get likenessOpening =>
      'Openings: in positions from their games, the moves are their own.';
  @override
  String get likenessStrength =>
      'Strength: mistakes are as frequent and as big as theirs.';
  @override
  String get likenessRest =>
      'The rest is approximate: in a new position it plays like an ordinary '
      'person of their strength, not like them.';
  @override
  String get coachWarns => 'Let the coach warn me';
  @override
  String get coachWarnsText =>
      'If you make a mistake, the coach stops you and says so. The opponent '
      'may well miss it.';
  @override
  String get weakOpenings => 'Openings they struggle with';
  @override
  String get weakOpeningsHint =>
      'They score less than usual here. Try starting from this position.';
  @override
  String get noWeakOpenings =>
      'No clearly weak opening found: the results are all about the same.';
  @override
  String weakOpening(Side side, int games, int percent) =>
      '${side == Side.white ? 'As White' : 'As Black'} · '
      '${enCount(games, 'game')} · $percent% of points';
  @override
  String get play => 'Play';
  @override
  String get friendPhasesHint => 'Serious mistakes per 100 of their moves';
  @override
  String get friendMistakes => 'What mistakes they make';
  @override
  String friendMistakesBasis(int moves) =>
      'Based on ${enCount(moves, 'move')} sampled from their games';
  @override
  String get removeFriend => 'Remove friend';
  @override
  String removeFriendTitle(String name) => 'Remove $name?';
  @override
  String get removeFriendText =>
      'Everything learned about them and your games against an opponent in '
      'their style will be deleted from this device.';
  @override
  String friendMoved(String name, String move) => "$name's move: $move.";
  @override
  String friendHistory(int same, int all) => all == 1
      ? 'They had this position once in their games and played exactly this.'
      : same == all
      ? 'In their games they always play this here (${enCount(all, 'time')}).'
      : 'In their games they played this here $same out of $all times.';
  @override
  String get friendImprovised =>
      'This position never came up in their games, so the move is a guess.';
  @override
  String friendThinking(String name) => '$name is thinking...';
  @override
  String friendBeaten(String name) =>
      'Well done! You beat an opponent in the style of $name.';
  @override
  String strongestReply(String move) => 'The most dangerous reply: $move.';

  // Ustoz bilan o'yin

  @override
  String get coachGame => 'Play with a coach';
  @override
  String get coachIntro =>
      'The computer plays at full strength, but when you make a mistake it '
      'first tells you what it is about to do. You can take the move back and '
      'think again. It shows the right move only when you ask.';
  @override
  String get coachSide => 'Which side will you play?';
  @override
  String get whiteSide => 'White';
  @override
  String get blackSide => 'Black';
  @override
  String get randomSide => 'Either';
  @override
  String get startGame => 'Start the game';
  @override
  String get yourMove => 'Your move';
  @override
  String get coachThinking => 'Thinking...';
  @override
  String get coachFirstMove => 'You move first.';
  @override
  String coachMoved(String move) => 'My move: $move.';
  @override
  String warningTitle({required bool chance}) =>
      chance ? "Don't rush!" : 'Wait!';
  @override
  String get rethink => 'Think again';
  @override
  String get insist => 'Play it anyway';
  @override
  String get findAnother => 'Find another move';
  @override
  String get help => 'Help';
  @override
  String get showMove => 'Show the move';
  @override
  String coachAdvice(String move) => 'A strong move: $move.';
  @override
  String get whyWrong => 'Why is it a mistake?';
  @override
  String get seeWhy => 'Why? Show me on the board';
  @override
  String lineStart(String move) =>
      "Your move: $move. Let's see step by step where it leads.";
  @override
  String yourBestReply(String move) => 'Your best answer: $move.';
  @override
  String get piecesLost => 'You lost';
  @override
  String get piecesTaken => 'You took';
  @override
  String chanceChange(int before, int after) =>
      'Your winning chances: $before% → $after%';
  @override
  String get nextStep => 'Next step';
  @override
  String get stepBack => 'Back';
  @override
  String get understood => 'Got it';
  @override
  String standing(Advantage advantage) => switch (advantage) {
    Advantage.winning => 'You are winning',
    Advantage.better => 'You are better',
    Advantage.equal => 'The game is even',
    Advantage.worse => 'I am better',
    Advantage.losing => 'I am winning',
  };
  @override
  String get territoryMap => 'Territory';
  @override
  String get yourSquares => 'Yours';
  @override
  String get mySquares => 'Mine';
  @override
  String get lostSquares => 'Given away';
  @override
  String get changeSinceTurn =>
      'Number on the right: change since your last turn';
  @override
  String get changeSinceMistake =>
      'Number on the right: change caused by the mistake';
  @override
  String factor(Factor factor) => switch (factor) {
    Factor.material => 'Pieces',
    Factor.territory => 'Territory',
    Factor.center => 'Center',
    Factor.activity => 'Activity',
    Factor.kingDanger => 'King danger',
  };
  @override
  String factorMeaning(Factor factor) => switch (factor) {
    Factor.material =>
      'The value of the pieces: pawn 1, knight and bishop 3, rook 5, queen 9. '
          'This is the most important advantage: the side with more pieces can '
          'win just by trading.',
    Factor.territory =>
      'How many squares you control. More territory gives your pieces room '
          "and leaves the opponent's pieces cramped.",
    Factor.center =>
      'How many of the four middle squares (d4, e4, d5, e5) are yours. From '
          'the center, pieces quickly reach any part of the board.',
    Factor.activity =>
      'How many safe squares your pieces can go to. A piece locked in the '
          'corner is on the board but not in the fight.',
    Factor.kingDanger =>
      'How many squares around the king the opponent controls. Fewer is '
          'better: the more there are, the greater the danger of mate.',
  };
  @override
  String get aboutAdvantage => 'What is an advantage?';
  @override
  String get advantageIntro =>
      'An advantage in chess is not only the number of pieces. It is made of '
      'several things: you can give up one and win another.';
  @override
  String get barTitle => 'The bar next to the board';
  @override
  String get barText =>
      'The higher the white part, the better White stands. This is the most '
      'reliable overall verdict: the computer looks many moves ahead. The '
      'counts below help you understand the reason, so sometimes they do not '
      'agree with the bar.';
  @override
  String get territoryMapText =>
      'Blue squares on the board are yours, red ones are mine. A square '
      'belongs to the side that attacks it with a cheaper piece, or with more '
      'pieces if that is equal. An unpainted square is disputed. Striped red '
      'squares were given away by the mistake.';
  @override
  String get youTitle => 'You';
  @override
  String get meTitle => 'Me';
  @override
  String get opponentTitle => 'Opponent';
  @override
  String get slipNote =>
      'Your last move was a little loose, there was a better one.';
  @override
  String get costlyNote => 'This is where you lost the most.';
  @override
  String get takeBack => 'Take back';
  @override
  String get youWon => 'You won!';
  @override
  String get youLost => 'Checkmate';
  @override
  String get gameDrawn => 'Draw';
  @override
  String get youWonText => 'Well done! You beat the computer at full strength.';
  @override
  String get youLostText => 'You can take the move back and try another way.';
  @override
  String drawText(CoachEnd end) => switch (end) {
    CoachEnd.stalemate => 'Stalemate: no legal moves, but no check either.',
    CoachEnd.repetition => 'The same position came up three times.',
    CoachEnd.fiftyMoves => '50 moves without a capture or a pawn move.',
    _ => 'There are not enough pieces left to checkmate.',
  };
  @override
  String warningCount(int count) =>
      count == 0 ? 'You played without a warning.' : 'Warnings: $count.';
  @override
  String get whyThisMove => 'Why did you play that?';
  @override
  String get noSpecialReason =>
      'There is no direct blow: I am slowly putting my pieces on better '
      'squares.';
  @override
  String get declinedTitle => 'Things slowly got worse';
  @override
  String declinedText(int move) =>
      'There was no big mistake, but small slips added up. Of your '
      'recent moves, move $move cost the most. Go back and look for a better one?';
  @override
  String get goBackThere => 'Go back there';
  @override
  String get playOn => 'Play on';
  @override
  String get coachContinues => 'We go on from here.';
  @override
  String get unfinishedGame => 'You have an unfinished game';
  @override
  String resumeGame(int move) => 'Continue (move $move)';
  @override
  String get newGameTitle => 'Start a new game?';
  @override
  String get newGameText =>
      'Your unfinished game will be deleted. The exercises made from its '
      'mistakes will stay.';
  @override
  String pastCoachGames(int count) => 'Past games ($count)';
  @override
  String get playFromHere => 'Play from here with the coach';
  @override
  String get newGame => 'New game';
  @override
  String get coachFailed => 'The engine did not answer. Try again.';
  @override
  String get playAgain => 'Play again';
  @override
  String get statsTileTitle => 'Statistics';
  @override
  String statsTile(int games) =>
      games == 0 ? 'Empty so far' : 'Based on ${enCount(games, 'game')}';
  @override
  String get noStatsTitle => 'No statistics yet';
  @override
  String get noStatsText =>
      'Analyse a few games. Then you will see here which mistake you make '
      'most often.';
  @override
  String get chooseGames => 'Choose games';
  @override
  String statsBasis(int games, int mistakes) =>
      '${enCount(games, 'analysed game')}, '
      '${enCount(mistakes, 'serious mistake')}';
  @override
  String fewGames(int needed) =>
      'Not many games yet. Analyse at least $needed for a reliable picture.';
  @override
  String mostlyLosses(int losses, int games) =>
      '$losses of $games games are losses, so this looks worse than your '
      'usual level.';
  @override
  String get mainWeakness => 'Fix this mistake first';
  @override
  String mistakesOfTotal(int count, int total) => '$count of $total mistakes';
  @override
  String practiceKind(int count) => 'Practise ($count)';
  @override
  String get noMistakes => 'Great! No serious mistakes in these games.';
  @override
  String lastGames(int games) =>
      games == 1 ? 'In the last game' : 'In the last $games games';
  @override
  String get averageAccuracy => 'Average accuracy';
  @override
  String get mistakesPerGame => 'Mistakes per game';
  @override
  String perGame(double value) => _decimal(value);
  @override
  String percent(double value) => '${value.round()}%';
  @override
  String before(String value, int games) =>
      'In the ${enCount(games, 'game')} before: $value';
  @override
  String progressLater(int games) =>
      'Your progress will show after ${enCount(games, 'analysed game')}.';
  @override
  String get mistakeKinds => 'Kinds of mistakes';
  @override
  String get mistakeKindsHint => 'Tap a kind to practise it.';
  @override
  String get phases => 'In which part of the game';
  @override
  String get phasesHint => 'Serious mistakes per 100 of your moves';
  @override
  String phase(GamePhase phase) => switch (phase) {
    GamePhase.opening => 'Opening',
    GamePhase.middlegame => 'Middlegame',
    GamePhase.endgame => 'Endgame',
  };
  @override
  String get mistakesTab => 'Mistakes';
  @override
  String get openingsTab => 'Openings';
  @override
  String openingsAs(Side side) =>
      side == Side.white ? 'With White' : 'With Black';
  @override
  String openingsBasis(int games, {bool imported = false}) =>
      '${imported ? 'Openings in ${enCount(games, 'game')}, including those added from PGN.' : 'Openings in your last ${enCount(games, 'game')}.'} Tap one to see its '
      'games.';
  @override
  String get noOpeningsTitle => 'No openings found';
  @override
  String openingResults({
    required int wins,
    required int draws,
    required int losses,
  }) => [
    if (wins > 0) enCount(wins, 'win'),
    if (draws > 0) enCount(draws, 'draw'),
    if (losses > 0) enCount(losses, 'loss', 'losses'),
  ].join(' · ');
  @override
  String openingDetails(double? accuracy, int? firstMistake) => [
    if (accuracy != null) 'accuracy ${percent(accuracy)}',
    if (firstMistake != null) 'first mistake usually on move $firstMistake',
  ].join(' · ');
  @override
  String get littleData => 'little data';
  @override
  String get mistakesByGame => 'Mistakes game by game';
  @override
  String gameStats(DateTime date, int mistakes, double? accuracy) => [
    day(date),
    enCount(mistakes, 'mistake'),
    if (accuracy != null) 'accuracy ${percent(accuracy)}',
  ].join(' · ');
  @override
  String get older => 'Older';
  @override
  String get newer => 'Newer';

  // Yangiliklar

  @override
  String get news => 'News';
  @override
  String get newsHint => 'App updates and announcements';
  @override
  String get noNews => 'No news yet';
  @override
  String get noNewsText => 'We will write about new features here.';
  @override
  String get newsFailed => 'The news did not load';
  @override
  String get newsFailedText => 'Check your internet connection and try again.';

  // Masofaviy sozlamalar

  @override
  String get updateTitle => "New version available";
  @override
  String get updateAction => "Update";
  @override
  String get updateRequiredTitle => "Update required";
  @override
  String get updateRequiredText =>
      "This version of the app no longer works. Install the new one: your analyses and exercises will stay in place.";
  @override
  String get featureOffTitle => "Temporarily unavailable";
  @override
  String get featureOffText =>
      "We are fixing this section. It will be back soon.";

  // Statistika va fikrlar

  @override
  String get consentTitle => "Help improve the app?";
  @override
  String get consentText =>
      "If you agree, the app will report which sections are opened, whether analyses and lessons are finished, which news posts are seen, and errors that happen. This tells us what to fix and how many people the news reaches.";
  @override
  String get consentNever =>
      "Your username, your games and who you are are never sent.";
  @override
  String get consentLater =>
      "You can change this in settings at any time. If you turn it off, what was sent is deleted too.";
  @override
  String get consentAccept => "I agree";
  @override
  String get consentDecline => "No";
  @override
  String get statisticsSwitch => "Send statistics and errors";
  @override
  String get statisticsSwitchHint =>
      "Never your username or games. Turning this off also deletes what is on the server";
  @override
  String get feedback => "Send feedback";
  @override
  String get feedbackHint => "Tell us about a problem or an idea";
  @override
  String get feedbackText => "Your message";
  @override
  String get feedbackContact => "Contact (optional)";
  @override
  String get feedbackContactHint =>
      "If you would like a reply, leave an email or Telegram";
  @override
  String get feedbackSend => "Send";
  @override
  String get feedbackSent => "Thank you, we got your message";
  @override
  String get feedbackFailed =>
      "Not sent. Check your internet connection and try again.";
  @override
  String feedbackKind(FeedbackKind kind) => switch (kind) {
    FeedbackKind.problem => "Problem",
    FeedbackKind.idea => "Idea",
    FeedbackKind.other => "Other",
  };
  @override
  String feedbackIncludes(String system, int build) =>
      "The app language, version and system name are sent with your message: $system, version $build.";

  // Boshqotirmalar

  @override
  String get puzzles => 'Puzzles';
  @override
  String get puzzlesHint => 'Forks, mates, pins: by topic and at your level.';
  @override
  String get puzzleTopics => 'Topics';
  @override
  String get dailyPuzzle => 'Puzzle of the day';
  @override
  String get dailyPuzzleDone => 'Done for today. A new one comes tomorrow.';
  @override
  String get findWinning => 'Find the strongest move';
  @override
  String get puzzleWrong => 'Not this move';
  @override
  String get puzzleWrongText =>
      'Think about how your opponent would reply and look for another move.';
  @override
  String puzzlesSolved(int solved, int total) => '$solved of $total solved';
  @override
  String puzzleRating(int rating) => 'Rating: $rating';
  @override
  String sideToMove(Side side) =>
      side == Side.white ? 'White to move' : 'Black to move';
  @override
  String puzzleLevel(PuzzleLevel level) => switch (level) {
    PuzzleLevel.easy => 'Easy',
    PuzzleLevel.medium => 'Medium',
    PuzzleLevel.hard => 'Hard',
  };
  @override
  (String, String) puzzleTheme(PuzzleTheme theme) => switch (theme) {
    PuzzleTheme.mateIn1 => ('Mate in one', 'Checkmate right away.'),
    PuzzleTheme.mateIn2 => (
      'Mate in two',
      'Whatever the reply to your first move, the second one is checkmate.',
    ),
    PuzzleTheme.mateIn3 => (
      'Mate in three',
      'Checkmate comes on your third move and there is no escape.',
    ),
    PuzzleTheme.backRankMate => (
      'Back-rank mate',
      'The king is shut in by its own pawns and gets mated on the last rank.',
    ),
    PuzzleTheme.hangingPiece => (
      'Hanging piece',
      'Take a piece that nothing protects.',
    ),
    PuzzleTheme.fork => (
      'Fork',
      'One piece attacks two or more at the same time.',
    ),
    PuzzleTheme.pin => (
      'Pin',
      'If the piece moves, a more valuable one behind it is exposed.',
    ),
    PuzzleTheme.skewer => (
      'Skewer',
      'The valuable piece in front moves away and you take the one behind it.',
    ),
    PuzzleTheme.discoveredAttack => (
      'Discovered attack',
      'One piece steps aside and opens the attack of another.',
    ),
    PuzzleTheme.deflection => (
      'Deflection',
      'A defender is forced to leave its post.',
    ),
    PuzzleTheme.trappedPiece => (
      'Trapped piece',
      'The piece has no safe square left.',
    ),
    PuzzleTheme.promotion => ('Promotion', 'Bring your pawn to the last rank.'),
    PuzzleTheme.sacrifice => (
      'Sacrifice',
      'Give up a piece to get more in return.',
    ),
  };

  // O'yinni boshlash

  @override
  String get startOfGame => 'Starting the game';
  @override
  String get startOfGameHint =>
      'The main rules and famous openings, with the reason for every move.';
  @override
  String startOfGameProgress(int learned, int total) =>
      '$learned of $total learned';
  @override
  String get openingRulesTitle => 'The main rules';
  @override
  String get openingRulesHint =>
      'They work in any opening, even if you do not memorise moves.';
  @override
  String get openingRulesOpen => 'See the rules';
  @override
  String get withWhite => 'With White';
  @override
  String get withBlack => 'With Black';
  @override
  String get openingLearned => 'Learned';
  @override
  String get whyThisWay => 'Why start like this?';
  @override
  String get openingPlan => 'The plan from here';
  @override
  String get openingCareful => 'Watch out';
  @override
  String get startLesson => 'Start the lesson';
  @override
  String get previous => 'Previous';
  @override
  String get tryYourself => 'Try it yourself';
  @override
  String get backToLesson => 'Back to the lesson';
  @override
  String get yourLessonMove => 'Your move';
  @override
  String get opponentReplies => 'The opponent replies';
  @override
  String get repeatLesson =>
      'Repeat the moves of the lesson. The app plays for the opponent.';
  @override
  String get notLessonMove => 'Not the lesson move';
  @override
  String get notLessonMoveText =>
      'It may not be a bad move, but we are learning this opening now. Try again or take a hint.';
  @override
  String get openingDone => 'Opening learned!';
  @override
  String get openingDoneText =>
      'You found every move to the end. If an opponent plays differently, rely on the main rules.';

  // Endshpil darslari

  @override
  String get endgames => 'Finishing the game';
  @override
  String get endgamesHint =>
      'How to convert a win and save a difficult position. Every lesson ends with a game against Stockfish.';
  @override
  String get endgamesCardHint =>
      'Giving mate, promoting a pawn and holding a draw.';
  @override
  String get mainIdea => 'The main idea';
  @override
  String endgameGoal(EndgameGoal goal) => switch (goal) {
    EndgameGoal.mate => 'Give mate',
    EndgameGoal.win => 'Win the position',
    EndgameGoal.draw => 'Hold the draw',
  };
  @override
  String get playEngine => 'Play against Stockfish';
  @override
  String get endgameFreeMoves =>
      'You do not have to repeat the lesson: any move that keeps the result is right.';
  @override
  String endgameHold(int played, int total) =>
      'Hold on for ${enCount(total - played, 'more move', 'more moves')}.';
  @override
  String get checkingMove => 'The engine is thinking';
  @override
  String endgameReplied(String move) => 'The opponent played: $move.';
  @override
  String get stalemateSlip =>
      'Stalemate! The opponent has no moves and is not in check, so it is a draw. The move was taken back, find another.';
  @override
  String get winSlip =>
      'After this move the opponent can draw. The move was taken back, find another.';
  @override
  String get drawSlip =>
      'After this move the opponent wins. The move was taken back, find another.';
  @override
  String get endgameDrawn => 'It ended in a draw';
  @override
  String get endgameDrawnText =>
      'The position repeated three times or 50 moves passed without a result. Recall the plan and start again.';
  @override
  String endgameDone(EndgameGoal goal) => goal == EndgameGoal.draw
      ? 'Draw held!'
      : goal == EndgameGoal.mate
      ? 'Checkmate!'
      : 'The win is secured!';
  @override
  String endgameDoneText(int moves) =>
      'You did it against Stockfish in ${enCount(moves, 'move')}. Play it again in a few days to remember it.';

  // Vaqt sarfi

  @override
  String get timeUse => 'How you use your time';
  @override
  String get timeUseHint =>
      'Serious mistakes per 100 of your moves after move 10. Tap to practise.';
  @override
  String pace(Pace pace) => switch (pace) {
    Pace.rushed => 'When rushing',
    Pace.normal => 'At a normal pace',
    Pace.long => 'After a long think',
    Pace.low => 'When nearly out of time',
  };
  @override
  String rushedMistakes(int count, int total) =>
      '$count of ${enCount(total, 'mistake')} came from rushing with time on the clock.';
  @override
  String paceAdvice(Pace? worst) => switch (worst) {
    Pace.rushed => 'You make more mistakes when you rush. Before moving, check what your opponent is attacking.',
    Pace.long => 'Long thinks often end in a mistake too. Pick 2-3 candidate moves and compare only those.',
    Pace.low => 'Mistakes grow when you are nearly out of time. Decide faster in the middlegame and save time for the end.',
    _ => 'So far your pace does not clearly affect your mistakes.',
  };
  @override
  String get longThinks => 'Your longest thinks';
  @override
  String get longThinksHint => 'Tap to open the game.';
  @override
  String longThink(DateTime date, int number, String san) =>
      'Move $number, $san · ${day(date)}';
  @override
  String thinkTime(Duration time) => time.inSeconds < 60
      ? '${time.inSeconds} s'
      : '${time.inMinutes} min ${time.inSeconds % 60} s';
  @override
  String longThinkNote({
    required double share,
    required bool isMistake,
    required bool ranLow,
  }) => [
    '${percent(100 * share)} of your time',
    if (isMistake) 'still a mistake',
    if (ranLow) 'ran short of time later',
  ].join(' · ');
  @override
  String get gameNotLoaded =>
      'Could not load the game. Check your internet connection.';
}
