import 'package:analysis_core/analysis_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../app_services.dart';
import '../theme.dart';
import '../training_controller.dart';
import '../widgets/brand_mark.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/game_list.dart';
import '../widgets/training_card.dart';
import 'favorites_screen.dart';
import 'home_screen.dart';
import 'storage_screen.dart';

/// Foydalanuvchining barcha o'yinlari. Davomi pastga aylantirilganda yuklanadi.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key, required this.services, required this.user});

  final AppServices services;
  final LichessUser user;

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  static const _pageSize = 50;

  final _games = <LichessGame>[];
  final _ids = <String>{};
  bool _loading = false;
  bool _hasMore = true;
  String? _error;
  late int _gameCount = widget.user.gameCount;

  @override
  void initState() {
    super.initState();
    _loadMore();
    if (_gameCount == 0) _refreshGameCount();
    prepareTraining(widget.services);
  }

  /// Saqlangan profil bilan ochilganda o'yinlar soni hali noma'lum.
  Future<void> _refreshGameCount() async {
    try {
      final user = await widget.services.client.user(widget.user.username);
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
        analyses: analyses,
        exercises: store.exercises.length,
        favorites: store.favorites.length,
      ),
      action: context.strings.logOutAction,
    );
    if (!accepted) return;
    await store.logOut();
    _showCurrentProfile();
  }

  Future<void> _switchTo(LichessUser user) async {
    if (user.id == widget.user.id) return;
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

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.services.client.userGames(
        widget.user.id,
        max: _pageSize,
        until: _games.isEmpty
            ? null
            : _games.last.createdAt.subtract(const Duration(milliseconds: 1)),
      );
      if (!mounted) return;
      setState(() {
        _games.addAll(page.where((g) => _ids.add(g.id)));
        _hasMore = page.length == _pageSize;
        _loading = false;
      });
      await widget.services.store.loadSummaries(page.map((g) => g.id));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = context.strings.networkError(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        _buildHeader(),
        Expanded(
          child: SafeArea(
            top: false,
            child: GameList(
              games: _games,
              user: widget.user,
              services: widget.services,
              header: _games.isEmpty
                  ? null
                  : TrainingCard(services: widget.services),
              // Faqat ekranga yaqinlashganda quriladi.
              footer: SliverLayoutBuilder(
                builder: (_, constraints) => SliverToBoxAdapter(
                  child: constraints.remainingCacheExtent > 0
                      ? _buildFooter()
                      : const SizedBox(height: 1),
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
              selected: user.id == widget.user.id,
            ),
          ),
        PopupMenuItem(
          value: () =>
              _open(HomeScreen(services: widget.services, adding: true)),
          child: _MenuRow(
            const Icon(Icons.person_add_alt),
            context.strings.addProfile,
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: () => _open(StorageScreen(services: widget.services)),
          child: _MenuRow(const Icon(Icons.storage), context.strings.storage),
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
                  if (_gameCount > 0)
                    Text(
                      context.strings.totalGames(_gameCount),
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

  Widget _buildFooter() {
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
    } else if (_hasMore) {
      // Ro'yxat oxiri ko'rindi: keyingi sahifani so'raymiz.
      if (!_loading) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _loadMore();
        });
      }
      child = const CircularProgressIndicator();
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
  const _MenuRow(this.leading, this.text, {this.selected = false});

  final Widget leading;
  final String text;
  final bool selected;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 32, child: Center(child: leading)),
      const SizedBox(width: 12),
      Flexible(child: Text(text, overflow: TextOverflow.ellipsis)),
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
