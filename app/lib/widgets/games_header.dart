import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../batch_analysis.dart';
import '../l10n/strings.dart';
import 'batch_card.dart';
import 'daily_card.dart';
import 'mistake_slider.dart';

/// Ro'yxat tepasi: xatolar slaydi, kun boshqotirmasi va bir nechta o'yin tahlili.
class GamesHeader extends StatelessWidget {
  const GamesHeader({
    super.key,
    required this.services,
    required this.batch,
    required this.choosing,
    required this.onBatch,
    required this.onStats,
  });

  final AppServices services;
  final BatchAnalysis batch;

  /// Tahlil uchun o'yinlar qidirilmoqda.
  final bool choosing;
  final VoidCallback onBatch;
  final VoidCallback onStats;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      MistakeSlider(services: services),
      DailyCard(services: services),
      ListenableBuilder(
        listenable: batch,
        builder: (context, _) => batch.state != BatchState.idle
            ? BatchCard(batch: batch, onShowStats: onStats)
            : _Tile(
                icon: Icons.playlist_play_rounded,
                title: context.strings.batchTile(BatchAnalysis.maxGames),
                text: choosing
                    ? context.strings.choosingGames
                    : context.strings.batchTileText,
                onTap: choosing ? null : onBatch,
              ),
      ),
    ],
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
