import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../app_store.dart';
import '../theme.dart';

class FavoriteButton extends StatelessWidget {
  const FavoriteButton({super.key, required this.store, required this.game});

  final AppStore store;
  final LichessGame game;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final favorite = store.isFavorite(game.id);
        return IconButton(
          tooltip: favorite
              ? context.strings.removeFavorite
              : context.strings.addFavorite,
          isSelected: favorite,
          icon: const Icon(Icons.star_border),
          selectedIcon: Icon(
            Icons.star,
            color: gold,
            // Och fonda ham yulduz chegarasi ko'rinadi.
            shadows: Theme.of(context).brightness == Brightness.light
                ? const [Shadow(color: Color(0xFF8A5A00), blurRadius: 1.5)]
                : null,
          ),
          onPressed: () => store.toggleFavorite(game),
        );
      },
    );
  }
}
