import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../app_services.dart';
import '../widgets/empty_page.dart';
import '../widgets/game_list.dart';

/// Yulduzcha bilan belgilangan o'yinlar.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({
    super.key,
    required this.services,
    required this.user,
  });

  final AppServices services;
  final ChessProfile user;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    final store = widget.services.store;
    store.loadSummaries(store.favorites.map((g) => g.id));
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.services.store;
    return Scaffold(
      appBar: AppBar(title: Text(context.strings.favoriteGames)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => store.favorites.isEmpty
              ? EmptyPage(
                  icon: Icons.star_rounded,
                  title: context.strings.noFavoritesTitle,
                  text: context.strings.noFavoritesText,
                  action: context.strings.chooseGame,
                  onAction: () => Navigator.of(context).pop(),
                )
              : GameList(
                  games: [...store.favorites]
                    ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
                  user: widget.user,
                  services: widget.services,
                ),
        ),
      ),
    );
  }
}
