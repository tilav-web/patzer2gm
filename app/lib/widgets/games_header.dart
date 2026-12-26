import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../batch_analysis.dart';
import '../l10n/strings.dart';
import '../screens/coach_screen.dart';
import 'batch_card.dart';
import 'training_card.dart';

/// Ro'yxat tepasi: mashq, ustoz yoki do'st uslubidagi raqib
/// bilan o'yin, statistika va bir nechta o'yin tahlili.
class GamesHeader extends StatelessWidget {
  const GamesHeader({
    super.key,
    required this.services,
    required this.batch,
    required this.choosing,
    required this.onBatch,
    required this.onStats,
    required this.onFriends,
  });

  static const _wide = 760.0;

  /// Ikki karta yonma-yon sig'adigan kenglik, matn kattalashtirilmaganda.
  static const _pair = 300.0;

  final AppServices services;
  final BatchAnalysis batch;

  /// Tahlil uchun o'yinlar qidirilmoqda.
  final bool choosing;
  final VoidCallback onBatch;
  final VoidCallback onStats;
  final VoidCallback onFriends;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([batch, services.store]),
    builder: (context, _) {
      final strings = context.strings;
      final games = services.store.stats.games.length;
      final tiles = [
        _Tile(
          icon: Icons.bar_chart_rounded,
          title: strings.statsTileTitle,
          text: strings.statsTile(games),
          onTap: onStats,
        ),
        if (batch.state == BatchState.idle)
          _Tile(
            icon: Icons.playlist_play_rounded,
            title: strings.batchTile(BatchAnalysis.maxGames),
            text: choosing ? strings.choosingGames : strings.batchTileText,
            onTap: choosing ? null : onBatch,
          ),
      ];
      final training = TrainingCard(services: services);
      final coach = _Tile(
        icon: Icons.school_rounded,
        title: strings.coachGame,
        text: services.store.coachGame == null
            ? strings.coachTileText
            : strings.unfinishedGame,
        onTap: () => openCoach(context, services: services),
      );
      final friends = _Tile(
        icon: Icons.people_alt_rounded,
        title: strings.friendsTitle,
        text: strings.friendsTileText,
        onTap: onFriends,
      );
      return LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (box.maxWidth >= _wide) ...[
              _row([(training, 1), (coach, 1)]),
              const SizedBox(height: 12),
              _row([
                for (final tile in [friends, ...tiles]) (tile, 1),
              ]),
            ] else ...[
              training,
              const SizedBox(height: 12),
              if (box.maxWidth >=
                  MediaQuery.textScalerOf(context).scale(_pair)) ...[
                _row([(coach, 1), (friends, 1)]),
                const SizedBox(height: 12),
                _row([for (final tile in tiles) (tile, 1)]),
              ] else
                Column(spacing: 12, children: [coach, friends, ...tiles]),
            ],
            if (batch.state != BatchState.idle) ...[
              const SizedBox(height: 12),
              BatchCard(batch: batch, onShowStats: onStats),
            ],
          ],
        ),
      );
    },
  );

  /// Bir xil balandlikdagi ustunlar.
  static Widget _row(List<(Widget, int)> children) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (child, flex)) in children.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(flex: flex, child: child),
        ],
      ],
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.text,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: theme.colorScheme.secondary, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    Text(
                      text,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
