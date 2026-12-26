import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../app_services.dart';
import 'game_card.dart';
import 'game_window.dart';
import 'top_button.dart';

/// Oylar bo'yicha guruhlangan o'yin kartalari.
class GameList extends StatelessWidget {
  const GameList({
    super.key,
    required this.games,
    required this.user,
    required this.services,
    this.header,
    this.selected,
    this.onToggle,
    this.footer,
    this.byMonth = true,
    this.controller,
  });

  static const _maxWidth = 1200.0;

  /// Kartalar orasi.
  static const spacing = 12.0;

  /// [byMonth] bo'lsa, yangisidan eskisiga.
  final List<ChessGame> games;

  /// Oylarga bo'lib, sarlavhalar bilan.
  final bool byMonth;
  final ScrollController? controller;
  final ChessProfile user;
  final AppServices services;

  /// Birinchi oydan oldin turadi, ro'yxat bilan birga aylanadi.
  final Widget? header;
  final Widget? footer;

  /// Berilsa, bosilgan o'yin ochilmaydi, belgilanadi.
  final Set<ChessGame>? selected;

  /// O'yinni belgilab bo'lmasa `null` qaytaradi.
  final VoidCallback? Function(ChessGame game)? onToggle;

  /// Keng oynada ro'yxat o'rtada turadi, aylantirish esa hamma joyda ishlaydi.
  static double sidePadding(double width) =>
      math.max(16, (width - _maxWidth) / 2);

  @override
  Widget build(BuildContext context) {
    final months = <String, List<ChessGame>>{};
    for (final game in games) {
      (months[byMonth ? context.strings.month(game.createdAt) : ''] ??= []).add(
        game,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final padding = sidePadding(box.maxWidth);
        return TopButton(
          child: CustomScrollView(
            key: const PageStorageKey('games'),
            controller: controller,
            // O'yin kam bo'lsa ham pastga tortib yangilanadi.
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              if (header case final header?)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(padding, 16, padding, 0),
                  sliver: SliverToBoxAdapter(child: header),
                ),
              for (final MapEntry(key: month, value: games)
                  in months.entries) ...[
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(padding, 18, padding, 10),
                  sliver: SliverToBoxAdapter(
                    child: !byMonth
                        ? null
                        : Text(
                            month,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: padding),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 620,
                      mainAxisExtent: MediaQuery.textScalerOf(context)
                          .scale(GameCard.height),
                      mainAxisSpacing: spacing,
                      crossAxisSpacing: spacing,
                    ),
                    itemCount: games.length,
                    itemBuilder: (context, i) {
                      final game = games[i];
                      final side = game.sideOf(user.username);
                      return GameCard(
                        game: game,
                        side: side,
                        store: services.store,
                        selected: selected?.contains(game),
                        showsYear: !byMonth,
                        onOpen: selected != null
                            ? onToggle!(game)
                            : () => openGame(
                                context,
                                game: game,
                                userSide: side,
                                services: services,
                              ),
                      );
                    },
                  ),
                ),
              ],
              ?footer,
              const SliverToBoxAdapter(
                child: SizedBox(height: TopButton.space),
              ),
            ],
          ),
        );
      },
    );
  }
}
