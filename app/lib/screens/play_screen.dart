import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../remote/remote_config.dart';
import '../theme.dart';
import '../widgets/empty_page.dart';
import 'coach_screen.dart';
import 'friends_screen.dart';

/// Kim bilan o'ynash: ustoz yoki do'st uslubidagi raqib.
class PlayScreen extends StatelessWidget {
  const PlayScreen({
    super.key,
    required this.services,
    required this.recentGames,
  });

  final AppServices services;

  /// Do'st tavsiyasi uchun oxirgi o'yinlar.
  final List<ChessGame> Function() recentGames;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.playTitle)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([services.store, services.config]),
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 700;
            final cards = _buildCards(context);
            if (cards.isEmpty) {
              return EmptyPage(
                icon: Icons.sports_esports,
                title: context.strings.featureOffTitle,
                text: context.strings.featureOffText,
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
                  child: wide
                      ? IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 12,
                            children: [
                              for (final card in cards) Expanded(child: card),
                            ],
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: cards,
                        ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );

  List<Widget> _buildCards(BuildContext context) {
    final strings = context.strings;
    final unfinished = services.store.coachGame;
    final config = services.config;
    return [
      if (config.isOn(Feature.coach))
        _OpponentCard(
          icon: Icons.school_rounded,
          title: strings.coachGame,
          text: strings.coachIntro,
          note: unfinished == null ? null : strings.unfinishedGame,
          action: strings.playWithCoach,
          onTap: () => openCoach(context, services: services),
        ),
      if (config.isOn(Feature.friends))
        _OpponentCard(
          icon: Icons.people_alt_rounded,
          title: strings.friendsTitle,
          text: strings.friendsIntro,
          action: strings.chooseFriend,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  FriendsScreen(services: services, recent: [...recentGames()]),
            ),
          ),
        ),
    ];
  }
}

class _OpponentCard extends StatelessWidget {
  const _OpponentCard({
    required this.icon,
    required this.title,
    required this.text,
    required this.action,
    required this.onTap,
    this.note,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? note;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: pine,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(icon, size: 32, color: gold),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: theme.textTheme.titleLarge),
                        if (note case final note?)
                          Text(
                            note,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.secondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(text, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              FilledButton(onPressed: onTap, child: Text(action)),
            ],
          ),
        ),
      ),
    );
  }
}
