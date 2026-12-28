import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../remote/telemetry.dart';
import '../theme.dart';
import '../widgets/telemetry_consent.dart';
import '../widgets/update_notice.dart';
import 'games_screen.dart';
import 'play_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'training_hub_screen.dart';

enum MainTab { home, training, play, stats, settings }

/// Kirgan foydalanuvchining bo'limlari: telefonda pastda, keng oynada chapda
/// turgan panel orqali almashadi. O'yin va mashq uning ustida to'liq ochiladi.
class MainScreen extends StatefulWidget {
  const MainScreen({super.key, required this.services, required this.user});

  final AppServices services;
  final ChessProfile user;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final _games = GlobalKey<GamesScreenState>();
  MainTab _tab = MainTab.home;

  /// Bo'lim birinchi ochilganda quriladi va keyin holatini saqlab turadi.
  final _visited = {MainTab.home};

  /// O'yinlar belgilanayotganda pastda o'sha ishning tugmalari turadi.
  bool _selecting = false;

  @override
  void initState() {
    super.initState();
    final telemetry = widget.services.telemetry;
    if (!telemetry.shouldAsk) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) askTelemetryConsent(context, telemetry);
    });
  }

  void _show(MainTab tab) {
    if (tab != _tab) {
      widget.services.telemetry.add(TelemetryEvent.section, detail: tab.name);
    }
    setState(() {
      _tab = tab;
      _visited.add(tab);
    });
  }

  void _chooseGames() {
    _show(MainTab.home);
    _games.currentState?.startBatch();
  }

  Widget _buildTab(MainTab tab) => switch (tab) {
    MainTab.home => GamesScreen(
      key: _games,
      services: widget.services,
      user: widget.user,
      active: _tab == MainTab.home,
      onSelecting: (selecting) => setState(() => _selecting = selecting),
      onShowStats: () => _show(MainTab.stats),
    ),
    MainTab.training => TrainingHubScreen(
      services: widget.services,
      onChooseGames: _chooseGames,
    ),
    MainTab.play => PlayScreen(
      services: widget.services,
      recentGames: () => _games.currentState?.loadedGames ?? const [],
    ),
    MainTab.stats => StatsScreen(
      services: widget.services,
      user: widget.user,
      recentGames: () async =>
          await _games.currentState?.recentGames() ?? const [],
      gamesVersion: _games.currentState?.version,
      onChooseGames: _chooseGames,
    ),
    MainTab.settings => SettingsScreen(services: widget.services),
  };

  static (IconData, IconData) _icons(MainTab tab) => switch (tab) {
    MainTab.home => (Icons.home_outlined, Icons.home_rounded),
    MainTab.training => (
      Icons.track_changes_outlined,
      Icons.track_changes_rounded,
    ),
    MainTab.play => (Icons.sports_esports_outlined, Icons.sports_esports),
    MainTab.stats => (Icons.bar_chart_outlined, Icons.bar_chart_rounded),
    MainTab.settings => (Icons.settings_outlined, Icons.settings),
  };

  @override
  Widget build(BuildContext context) => PopScope(
    // "Orqaga" boshqa bo'limdan avval asosiysiga qaytaradi.
    canPop: _tab == MainTab.home,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _tab != MainTab.home) _show(MainTab.home);
    },
    child: LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= wideBreakpoint;
        return Scaffold(
          bottomNavigationBar: wide || _selecting ? null : _buildBar(context),
          body: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    if (wide) _buildRail(context),
                    Expanded(
                      key: const ValueKey('tabs'),
                      child: IndexedStack(
                        index: _tab.index,
                        sizing: StackFit.expand,
                        children: [
                          for (final tab in MainTab.values)
                            TickerMode(
                              enabled: tab == _tab,
                              child: _visited.contains(tab)
                                  ? _buildTab(tab)
                                  : const SizedBox.shrink(),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (!_selecting) UpdateBanner(services: widget.services),
            ],
          ),
        );
      },
    ),
  );

  /// Yangiliklar sozlamalar ichida, o'qilmaganlari shu yerdan bilinadi.
  Widget _buildIcon(MainTab tab, IconData data, Color color) {
    final icon = Icon(data, color: color);
    if (tab != MainTab.settings) return icon;
    final news = widget.services.news;
    return ListenableBuilder(
      listenable: news,
      builder: (_, icon) => Badge.count(
        count: news.unread,
        isLabelVisible: news.unread > 0,
        child: icon,
      ),
      child: icon,
    );
  }

  Widget _buildBar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.outlineVariant)),
      ),
      child: NavigationBar(
        height: 68,
        backgroundColor: colors.surfaceContainer,
        indicatorColor: gold,
        selectedIndex: _tab.index,
        onDestinationSelected: (i) => _show(MainTab.values[i]),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return Theme.of(context).textTheme.labelMedium!.copyWith(
            // Eng kichik telefonda ham beshta yozuv to'liq sig'sin.
            fontSize: MediaQuery.sizeOf(context).width < 350 ? 10.5 : 12,
            letterSpacing: 0,
            overflow: TextOverflow.ellipsis,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.onSurface : colors.onSurfaceVariant,
          );
        }),
        destinations: [
          for (final tab in MainTab.values)
            NavigationDestination(
              icon: _buildIcon(tab, _icons(tab).$1, colors.onSurfaceVariant),
              selectedIcon: _buildIcon(tab, _icons(tab).$2, pine),
              label: context.strings.tab(tab),
            ),
        ],
      ),
    );
  }

  Widget _buildRail(BuildContext context) => NavigationRail(
    backgroundColor: pine,
    indicatorColor: gold,
    minWidth: 92,
    groupAlignment: -0.95,
    labelType: NavigationRailLabelType.all,
    selectedLabelTextStyle: Theme.of(context).textTheme.labelMedium!
        .copyWith(color: cream, fontSize: 13, fontWeight: FontWeight.w700),
    unselectedLabelTextStyle: Theme.of(context).textTheme.labelMedium!
        .copyWith(color: creamMuted, fontSize: 13),
    selectedIndex: _tab.index,
    onDestinationSelected: (i) => _show(MainTab.values[i]),
    destinations: [
      for (final tab in MainTab.values)
        NavigationRailDestination(
          padding: const EdgeInsets.symmetric(vertical: 4),
          icon: _buildIcon(tab, _icons(tab).$1, creamMuted),
          selectedIcon: _buildIcon(tab, _icons(tab).$2, pine),
          label: Text(context.strings.tab(tab)),
        ),
    ],
  );
}
