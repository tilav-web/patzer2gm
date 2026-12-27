import 'dart:async';

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../app_services.dart';
import '../batch_analysis.dart';
import '../theme.dart';
import '../training_controller.dart';
import '../widgets/batch_sheet.dart';
import '../widgets/brand_mark.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/filter_bar.dart';
import '../widgets/game_list.dart';
import '../widgets/games_header.dart';
import '../widgets/selection_bar.dart';
import 'favorites_screen.dart';
import 'friends_screen.dart';
import 'home_screen.dart';
import 'imported_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

/// Foydalanuvchining barcha o'yinlari. Davomi pastga aylantirilganda yuklanadi.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key, required this.services, required this.user});

  final AppServices services;
  final ChessProfile user;

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  static const _pageSize = 50;

  /// Mos o'yin uchramasa, so'ramasdan ko'pi bilan shuncha sahifa ko'riladi.
  static const _searchPages = 5;

  /// Debyut statistikasi shuncha o'yindan yasaladi.
  static const _statsGames = 100;

  final _games = <ChessGame>[];
  final _ids = <String>{};
  late final _batch = BatchAnalysis(
    services: widget.services,
    user: widget.user,
  );

  /// Tahlil uchun belgilanganlar. Belgilash rejimida bo'lmasa `null`.
  Set<ChessGame>? _selected;
  bool _choosing = false;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _refresher = GlobalKey<RefreshIndicatorState>();
  Timer? _searchDelay;
  GameFilter _filter = const GameFilter();

  /// Ketma-ket yuklangan, birorta ham mos o'yini yo'q sahifalar.
  int _emptyPages = 0;
  Future<void>? _loadingPage;
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  late int? _gameCount = widget.user.gameCount;

  @override
  void initState() {
    super.initState();
    _loadMore();
    if (_gameCount == null && widget.user.site == ChessSite.lichess) {
      _refreshGameCount();
    }
    prepareTraining(widget.services);
    widget.services.friends.load();
    _batch.restore();
    widget.services.store.addListener(_onStoreChanged);
  }

  @override
  void dispose() {
    widget.services.store.removeListener(_onStoreChanged);
    _searchDelay?.cancel();
    _search.dispose();
    _scroll.dispose();
    _batch.dispose();
    super.dispose();
  }

  /// Yangi tahlil filtr natijasini o'zgartirishi mumkin.
  void _onStoreChanged() {
    if (_filter.analysed != null || _filter.sort == GameSort.lowestAccuracy) {
      setState(() {});
    }
  }

  GameEntry _entry(ChessGame game) {
    final side = game.sideOf(widget.user.username);
    return (
      game: game,
      side: side,
      opponent: context.strings.playerName(
        side == Side.white ? game.black : game.white,
      ),
      summary: widget.services.store.summary(game.id),
    );
  }

  List<ChessGame> get _shown =>
      _filter.isActive ? _filter.apply(_games.map(_entry)) : _games;

  void _setFilter(GameFilter filter) {
    // Natijalar boshidan ko'rinsin.
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _filter = filter;
      _emptyPages = 0;
    });
  }

  void _clearFilter() {
    _searchDelay?.cancel();
    _search.clear();
    _setFilter(const GameFilter());
  }

  /// Har harfda emas, yozish to'xtaganda qidiriladi.
  void _onQuery(String query) {
    _searchDelay?.cancel();
    _searchDelay = Timer(
      Duration(milliseconds: query.isEmpty ? 0 : 300),
      () => _setFilter(_filter.copyWith(query: query)),
    );
  }

  Future<void> _chooseFilter() async {
    final filter = await showFilterSheet(
      context,
      filter: _filter,
      site: widget.user.site,
    );
    // Oyna ochiq paytda qidiruv matni qo'llangan bo'lishi mumkin.
    if (filter != null && mounted) {
      _setFilter(filter.copyWith(query: _search.text));
    }
  }

  /// Saqlangan profil bilan ochilganda o'yinlar soni hali noma'lum.
  Future<void> _refreshGameCount() async {
    try {
      final user = await widget.services
          .clientOf(widget.user.site)
          .user(widget.user.username);
      if (mounted) setState(() => _gameCount = user.gameCount);
    } on Exception {
      // Ro'yxatning o'zi xatoni ko'rsatadi.
    }
  }

  Future<void> _logOut() async {
    final store = widget.services.store;
    final analyses = (await store.analyses()).length;
    if (!mounted) return;
    final accepted = await confirm(
      context,
      title: context.strings.logOutTitle(widget.user.username),
      text: context.strings.logOutText(
        site: widget.user.site,
        analyses: analyses,
        exercises: store.exercises.length,
        favorites: store.favorites.length,
        imported: store.imported.length,
        coach: store.coachGames().isNotEmpty || store.coachGame != null,
        friends: store.friends.isNotEmpty,
        analysing: _batch.isRunning,
      ),
      action: context.strings.logOutAction,
    );
    if (!accepted) return;
    // Tahlil o'chirilayotgan papkaga yozib qolmasin.
    await _batch.stop();
    await store.logOut();
    _showCurrentProfile();
  }

  /// Ketayotgan tahlilni so'rab to'xtatadi. Rad etilsa `false`.
  Future<bool> _leaveBatch() async {
    if (!_batch.isRunning) return true;
    final accepted = await confirm(
      context,
      title: context.strings.leaveBatchTitle(_batch.done, _batch.total),
      text: context.strings.leaveBatchText,
      action: context.strings.leaveBatch,
    );
    if (accepted) await _batch.stop();
    return accepted;
  }

  Future<void> _addProfile() async {
    if (!await _leaveBatch() || !mounted) return;
    _open(HomeScreen(services: widget.services, adding: true));
  }

  Future<void> _switchTo(ChessProfile user) async {
    if (user.id == widget.user.id || !await _leaveBatch()) return;
    await widget.services.store.logIn(user);
    _showCurrentProfile();
  }

  void _showCurrentProfile() {
    if (!mounted) return;
    final services = widget.services;
    final user = services.store.user;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => user == null
            ? HomeScreen(services: services)
            : GamesScreen(services: services, user: user),
      ),
    );
  }

  void _open(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  /// Statistikadan "tahlil qilish" tanlansa, shu yerda davom etadi.
  Future<void> _openStats() async {
    final analyse = await Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => StatsScreen(
          services: widget.services,
          user: widget.user,
          recentGames: _recentGames,
        ),
      ),
    );
    if (analyse == true && mounted && _batch.state == BatchState.idle) {
      await _startBatch();
    }
  }

  /// Oxirgi o'yinlar, yetmasa keyingi sahifalar yuklanadi. PGN'dan
  /// qo'shilganlari har doim kiradi.
  Future<List<ChessGame>> _recentGames() async {
    while (mounted && _games.length < _statsGames && _hasMore) {
      await _loadMore();
      if (_error != null) break;
    }
    return [..._games.take(_statsGames), ...widget.services.store.imported];
  }

  /// Tavsiya uchun raqiblar oxirgi o'yinlardan olinadi, kutib o'tirilmaydi.
  void _openFriends() =>
      _open(FriendsScreen(services: widget.services, recent: [..._games]));

  Future<void> _startBatch() async {
    final choice = await showBatchSheet(
      context,
      continuesInBackground: widget.services.background.continues,
    );
    if (choice == null || !mounted) return;
    if (choice == BatchChoice.manual) {
      setState(() => _selected = {});
      return;
    }
    setState(() => _choosing = true);
    final games = await _findGames(lossesOnly: choice == BatchChoice.losses);
    if (!mounted) return;
    setState(() => _choosing = false);
    if (games.isNotEmpty) return _batch.start(games);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(_error ?? context.strings.nothingToAnalyse)),
    );
  }

  bool _canAnalyse(ChessGame game) =>
      BatchAnalysis.accepts(game) &&
      widget.services.store.summary(game.id) == null;

  /// Hali tahlil qilinmagan eng yangi o'yinlar. Yetmasa, eskiroqlari
  /// yuklanadi. PGN'dan qo'shilganlari ham kiradi.
  Future<List<ChessGame>> _findGames({required bool lossesOnly}) async {
    final store = widget.services.store;
    await store.loadSummaries(store.imported.map((g) => g.id));
    if (!mounted) return const [];
    for (var pages = 0; ; pages++) {
      final all = [..._games, ...store.imported]
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final found = all
          .where(
            (g) =>
                _canAnalyse(g) &&
                (!lossesOnly ||
                    g.resultFor(g.sideOf(widget.user.username)) ==
                        GameResult.loss),
          )
          .take(BatchAnalysis.maxGames)
          .toList();
      if (found.length == BatchAnalysis.maxGames ||
          !_hasMore ||
          pages == _searchPages) {
        return found;
      }
      await _loadMore();
      if (!mounted || _error != null) return found;
    }
  }

  VoidCallback? _toggleFor(ChessGame game) {
    final selected = _selected!;
    final isSelected = selected.contains(game);
    final isFull = selected.length == BatchAnalysis.maxGames;
    if (!isSelected && (isFull || !_canAnalyse(game))) return null;
    return () =>
        setState(() => isSelected ? selected.remove(game) : selected.add(game));
  }

  void _analyseSelected() {
    final games = [..._selected!]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    setState(() => _selected = null);
    _batch.start(games);
  }

  /// Sahifa allaqachon yuklanayotgan bo'lsa, o'shani kutadi.
  Future<void> _loadMore() =>
      _loadingPage ??= _loadPage().whenComplete(() => _loadingPage = null);

  Future<void> _loadPage() async {
    if (!_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.services
          .clientOf(widget.user.site)
          .userGames(
            widget.user.username,
            max: _pageSize,
            until: _games.isEmpty
                ? null
                : _games.last.createdAt.subtract(
                    const Duration(milliseconds: 1),
                  ),
          );
      if (!mounted) return;
      setState(() {
        _games.addAll(page.where((g) => _ids.add(g.id)));
        _hasMore = page.length >= _pageSize;
      });
      await widget.services.store.loadSummaries(page.map((g) => g.id));
      if (!mounted) return;
      setState(() {
        _loading = false;
        _emptyPages = page.map(_entry).any(_filter.matches)
            ? 0
            : _emptyPages + 1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = context.strings.networkError(e, widget.user.site);
        _loading = false;
      });
    }
  }

  /// Tugma yoki F5 bosilganda, pastga tortilgandagidek.
  void _startRefresh() {
    if (_selected != null) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _refresher.currentState?.show();
  }

  Future<void> _refresh() async {
    // Sahifa yuklanayotgan bo'lsa, ro'yxatni ikkalasi birdan o'zgartirmasin.
    while (_loadingPage != null) {
      await _loadingPage;
    }
    if (!mounted) return;
    await (_loadingPage = _loadNewest().whenComplete(
      () => _loadingPage = null,
    ));
  }

  Future<void> _loadNewest() async {
    String message;
    try {
      final page = await widget.services
          .clientOf(widget.user.site)
          .userGames(widget.user.username, max: _pageSize);
      if (!mounted) return;
      await widget.services.store.loadSummaries(page.map((g) => g.id));
      if (!mounted) return;
      final fresh = page.where((g) => !_ids.contains(g.id)).toList();
      final isFull = page.length >= _pageSize;
      setState(() {
        _error = null;
        // Umumiy o'yin yo'q: orada yuklanmaganlari qolgan bo'lishi mumkin,
        // shuning uchun ro'yxat boshidan yig'iladi.
        if (fresh.length == page.length && (isFull || _games.isEmpty)) {
          _games.clear();
          _ids.clear();
          _hasMore = isFull;
          _emptyPages = 0;
        }
        _games
          ..addAll(fresh)
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _ids.addAll(fresh.map((g) => g.id));
      });
      if (fresh.isNotEmpty && widget.user.site == ChessSite.lichess) {
        unawaited(_refreshGameCount());
      }
      message = context.strings.newGames(fresh.length);
    } catch (e) {
      if (!mounted) return;
      message = context.strings.networkError(e, widget.user.site);
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Belgilash yoki qidiruv paytida "orqaga" ilovadan chiqarmaydi.
    canPop: _selected == null && !_filter.isActive,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      _selected != null ? setState(() => _selected = null) : _clearFilter();
    },
    child: CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.f5): _startRefresh},
      child: Focus(autofocus: true, child: _buildPage(_shown)),
    ),
  );

  Widget _buildPage(List<ChessGame> shown) => Scaffold(
    bottomNavigationBar: switch (_selected) {
      null => null,
      final selected => SelectionBar(
        title: context.strings.selected(
          selected.length,
          BatchAnalysis.maxGames,
        ),
        subtitle: selected.isEmpty
            ? null
            : context.strings.aboutTime(
                BatchAnalysis.timeFor(
                  selected,
                  widget.services.settings.analysisLevel,
                ),
              ),
        action: context.strings.analyse,
        onCancel: () => setState(() => _selected = null),
        onAction: selected.isEmpty ? null : _analyseSelected,
      ),
    },
    body: Column(
      children: [
        _buildHeader(),
        Expanded(
          child: SafeArea(
            top: false,
            child: RefreshIndicator(
              key: _refresher,
              onRefresh: _refresh,
              // Belgilash paytida ro'yxat almashib qolmasin.
              notificationPredicate: (n) => _selected == null && n.depth == 0,
              child: GameList(
                games: shown,
                controller: _scroll,
                byMonth: _filter.sort == GameSort.newest,
                user: widget.user,
                services: widget.services,
                selected: _selected,
                onToggle: _toggleFor,
                header: _games.isEmpty
                    ? null
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 14,
                        children: [
                          if (_selected != null)
                            Text(
                              context.strings.selectionHint(
                                BatchAnalysis.maxGames,
                              ),
                            )
                          // Qidiruvda natijalar tepada tursin.
                          else if (!_filter.isActive)
                            GamesHeader(
                              services: widget.services,
                              batch: _batch,
                              choosing: _choosing,
                              onBatch: _startBatch,
                              onStats: _openStats,
                              onFriends: _openFriends,
                            ),
                          FilterBar(
                            key: const ValueKey('filter'),
                            controller: _search,
                            filter: _filter,
                            found: shown.length,
                            total: _games.length,
                            onQuery: _onQuery,
                            onChanged: _setFilter,
                            onOptions: _chooseFilter,
                          ),
                        ],
                      ),
                // Faqat ekranga yaqinlashganda quriladi. Chegara ikki karta
                // orasiga tushsa ham, shu oraliqcha joy qolgandek ko'rinadi.
                footer: SliverLayoutBuilder(
                  builder: (_, constraints) => SliverToBoxAdapter(
                    child: constraints.remainingCacheExtent > GameList.spacing
                        ? _buildFooter(found: shown.isNotEmpty)
                        : const SizedBox(height: 1),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );

  /// Logo rangidagi tepa qism: profil va sevimlilarga o'tish.
  Widget _buildHeader() {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: pine,
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, box) {
              final wide = box.maxWidth >= 700;
              return Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: GameList.sidePadding(box.maxWidth),
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    if (wide) ...[
                      const BrandMark(size: 52),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _buildProfileMenu(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    if (wide) ...[
                      IconButton(
                        tooltip: context.strings.refreshGames,
                        color: cream,
                        onPressed: _selected == null ? _startRefresh : null,
                        icon: const Icon(Icons.refresh),
                      ),
                      const SizedBox(width: 8),
                    ],
                    _buildFavoritesButton(wide: wide),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFavoritesButton({required bool wide}) => ListenableBuilder(
    listenable: widget.services.store,
    builder: (context, _) {
      final count = widget.services.store.favorites.length;
      final label = wide
          ? context.strings.favorites(count)
          : count == 0
          ? ''
          : '$count';
      return Tooltip(
        message: context.strings.favoriteGames,
        child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF1C4C3A),
            foregroundColor: cream,
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
          onPressed: () => _open(
            FavoritesScreen(services: widget.services, user: widget.user),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.star_rounded, color: gold, size: 26),
              if (label.isNotEmpty) ...[
                const SizedBox(width: 6),
                Text(label, style: const TextStyle(fontSize: 16)),
              ],
            ],
          ),
        ),
      );
    },
  );

  Widget _buildProfileMenu() {
    return PopupMenuButton<VoidCallback>(
      tooltip: context.strings.profileMenu,
      position: PopupMenuPosition.under,
      borderRadius: BorderRadius.circular(14),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
        for (final user in widget.services.store.users)
          PopupMenuItem(
            value: () => _switchTo(user),
            child: _MenuRow(
              _Avatar(user.username, radius: 16),
              user.username,
              subtitle: user.site.title,
              selected: user.id == widget.user.id,
            ),
          ),
        PopupMenuItem(
          value: _addProfile,
          child: _MenuRow(
            const Icon(Icons.person_add_alt),
            context.strings.addProfile,
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: () => _open(
            ImportedScreen(services: widget.services, user: widget.user),
          ),
          child: _MenuRow(
            const Icon(Icons.note_add_outlined),
            context.strings.pgnGames,
          ),
        ),
        PopupMenuItem(
          value: _startRefresh,
          child: _MenuRow(
            const Icon(Icons.refresh),
            context.strings.refreshGames,
          ),
        ),
        PopupMenuItem(
          value: () => _open(SettingsScreen(services: widget.services)),
          child: _MenuRow(const Icon(Icons.settings), context.strings.settings),
        ),
        PopupMenuItem(
          value: _logOut,
          child: _MenuRow(const Icon(Icons.logout), context.strings.logOut),
        ),
      ],
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Avatar(widget.user.username, radius: 21),
            const SizedBox(width: 12),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          widget.user.username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: cream,
                            fontSize: 19,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const Icon(Icons.expand_more, color: cream),
                    ],
                  ),
                  Text(
                    context.strings.profileInfo(widget.user.site, _gameCount),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: creamMuted, fontSize: 14),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter({required bool found}) {
    final Widget child;
    if (_error case final error?) {
      child = Column(
        children: [
          Text(error, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _loadMore,
            child: Text(context.strings.tryAgain),
          ),
        ],
      );
    } else if (_hasMore &&
        !_loading &&
        (_emptyPages >= _searchPages && _filter.isActive ||
            // Yangi sahifa bunday tartibni aralashtirib yuboradi.
            found && _filter.sort != GameSort.newest)) {
      child = Column(
        spacing: 8,
        children: [
          if (!found) Text(context.strings.noMatchesYet),
          OutlinedButton(
            onPressed: () {
              _emptyPages = 0;
              _loadMore();
            },
            child: Text(context.strings.searchFurther),
          ),
        ],
      );
    } else if (_hasMore) {
      // Ro'yxat oxiri ko'rindi: keyingi sahifani so'raymiz.
      if (!_loading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadMore();
        });
      }
      child = const CircularProgressIndicator();
    } else if (_filter.isActive && !found && _games.isNotEmpty) {
      child = Column(
        spacing: 8,
        children: [
          Text(context.strings.noMatches),
          OutlinedButton(
            onPressed: _clearFilter,
            child: Text(context.strings.clearAll),
          ),
        ],
      );
    } else {
      child = Text(
        _games.isEmpty
            ? context.strings.noGames
            : context.strings.allGamesLoaded,
      );
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(child: child),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(
    this.leading,
    this.text, {
    this.subtitle,
    this.selected = false,
  });

  final Widget leading;
  final String text;
  final String? subtitle;
  final bool selected;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 32, child: Center(child: leading)),
      const SizedBox(width: 12),
      Flexible(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text, overflow: TextOverflow.ellipsis),
            if (subtitle case final subtitle?)
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      if (selected) ...[
        const SizedBox(width: 8),
        Icon(Icons.check, size: 20, semanticLabel: context.strings.openProfile),
      ],
    ],
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.username, {required this.radius});

  final String username;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: gold,
    foregroundColor: pine,
    child: ExcludeSemantics(
      child: Text(
        username[0].toUpperCase(),
        style: TextStyle(fontSize: radius, fontWeight: FontWeight.w800),
      ),
    ),
  );
}
