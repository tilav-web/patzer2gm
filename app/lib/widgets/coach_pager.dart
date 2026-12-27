import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game_controller.dart';
import '../l10n/coach_strings.dart';
import '../l10n/strings.dart';
import 'coach_avatar.dart';
import 'coach_card.dart';
import 'glyph_badge.dart';
import 'idea_text.dart';

/// Yurish izohining telefondagi ko'rinishi: [CoachCard] dagi gaplar bir
/// ustunda emas, sahifalarda. Doska ham faqat ochiq sahifani chizadi.
class CoachPager extends StatefulWidget {
  const CoachPager({
    super.key,
    required this.controller,
    this.onVideo,
    this.onPlay,
  });

  final GameController controller;
  final VoidCallback? onVideo;
  final VoidCallback? onPlay;

  @override
  State<CoachPager> createState() => _CoachPagerState();
}

class _CoachPagerState extends State<CoachPager> {
  /// Variantni ko'rib qaytganda o'sha sahifa ochiq turadi.
  late final _pages = PageController(
    initialPage: math.max(
      0,
      widget.controller.pages.indexOf(widget.controller.page),
    ),
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final review = c.review!;
    final strings = context.strings;
    final theme = Theme.of(context);
    final mine = c.isMine(c.ply);
    final pages = c.pages;
    final selected = pages.indexOf(c.page).clamp(0, pages.length - 1);
    final before = c.analysis?.scoreAt(c.ply - 1);
    final after = c.analysis?.scoreAt(c.ply);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          children: [
            Row(
              children: [
                CoachAvatar(
                  CoachMood.of(review.glyph, mine: mine),
                  side: c.userSide,
                  moment: c.ply,
                  size: 44,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          GlyphBadge(review.glyph, size: 20),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              strings.coach.glyphTitle(review.glyph),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (after != null)
                        WinChance(
                          before: before == null
                              ? null
                              : winChance(before, c.userSide),
                          after: winChance(after, c.userSide),
                          compact: true,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => c.showPage(pages[i]),
                children: [
                  for (final page in pages)
                    // Katta shriftda matn sig'masa, sahifaning o'zi suriladi.
                    SingleChildScrollView(
                      child: _PageBody(
                        controller: c,
                        page: page,
                        onVideo: widget.onVideo,
                        onPlay: widget.onPlay,
                      ),
                    ),
                ],
              ),
            ),
            if (pages.length > 1) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  for (final (i, page) in pages.indexed)
                    Expanded(
                      child: _PageTab(
                        label: strings.reviewPage(page),
                        selected: i == selected,
                        onTap: () => _pages.animateToPage(
                          i,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PageTab extends StatelessWidget {
  const _PageTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 36,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? scheme.primaryContainer : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PageBody extends StatelessWidget {
  const _PageBody({
    required this.controller,
    required this.page,
    required this.onVideo,
    required this.onPlay,
  });

  final GameController controller;
  final ReviewPage page;
  final VoidCallback? onVideo;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final review = c.review!;
    final story = c.story;
    final strings = context.strings;
    final coach = strings.coach;
    final mine = c.isMine(c.ply);
    final before = c.steps[c.ply - 1].position;
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontSize: 15, height: 1.32);

    Widget text(String value) => Text(value, style: style);
    Widget ideas(Iterable<MoveIdea> ideas, bool byMe, Color color) => IdeaTexts(
      ideas.toList(),
      mine: byMe,
      color: onSurface(context, color),
      style: style,
    );

    switch (page) {
      case ReviewPage.what:
        final praised =
            review.glyph == MoveGlyph.brilliant ||
            review.glyph == MoveGlyph.great;
        return _WithAction(
          icon: Icons.movie_creation_outlined,
          tooltip: strings.makeVideo,
          color: null,
          onPressed: praised ? onVideo : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Yozuvni o'qiy olmaydiganlarga yurish so'z bilan; kichik
              // ekranda uni belgili dona ko'rsatib turibdi.
              if (MediaQuery.heightOf(context) >= 740)
                Text(
                  strings.movedBy(describePly(context, c, c.ply), mine: mine),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              text(
                coach.explanation(
                  review,
                  c.step,
                  mine: mine,
                  cause: story.cause,
                ),
              ),
              ideas(c.ideas.take(1), mine, ideaColor),
            ],
          ),
        );
      case ReviewPage.why:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (story.cause case final cause?)
              text(coach.cause(cause, mine: mine)),
            if (story.missed case final gap?)
              text(coach.missedFactor(gap, mine: mine)),
            if (story.alternative case final alternative?)
              text(
                coach.alternative(
                  alternative,
                  MoveFacts.of(before, alternative.move),
                  mine: mine,
                ),
              )
            else if (story.gained case final gap?)
              text(coach.gainedFactor(gap, mine: mine)),
            ideas(c.ideas.skip(1), mine, ideaColor),
          ],
        );
      case ReviewPage.better:
        return _line(
          context,
          label: strings.betterMove(mine: mine),
          move: coach.suggestMove(before, review.bestMove!),
          color: betterMoveColor,
          onPressed: () => c.showLine(betterMove: true),
          steps: lineSteps(context, story.chance, mine: mine),
          ideas: ideas(c.betterIdeas, mine, betterMoveColor),
          hasIdeas: c.betterIdeas.isNotEmpty,
          style: style,
        );
      case ReviewPage.reply:
        final played = c.playedPly;
        return _line(
          context,
          label: strings.bestReply(mine: !mine),
          move: coach.suggestMove(c.step.position, review.replyMove!),
          color: replyMoveColor,
          onPressed: () => c.showLine(betterMove: false),
          steps: lineSteps(context, story.consequence, mine: !mine),
          ideas: ideas(c.replyIdeas, !mine, replyMoveColor),
          hasIdeas: c.replyIdeas.isNotEmpty,
          style: style,
          note: c.playedBestReply
              ? strings.playedBest
              : played != null && !mine
              ? strings.youPlayed(describePly(context, c, played))
              : null,
        );
      case ReviewPage.tip:
        return _WithAction(
          icon: Icons.school_rounded,
          tooltip: strings.playFromHere,
          color: null,
          onPressed: onPlay,
          child: text(coach.mistakeAdvice(review.reason!.kind)),
        );
    }
  }

  Widget _line(
    BuildContext context, {
    required String label,
    required String move,
    required Color color,
    required VoidCallback onPressed,
    required List<String> steps,
    required Widget ideas,
    required bool hasIdeas,
    required TextStyle? style,
    String? note,
  }) {
    final text = Theme.of(context).textTheme;
    return _WithAction(
      icon: Icons.play_arrow,
      tooltip: context.strings.playLine,
      color: color,
      onPressed: onPressed,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: text.labelMedium?.copyWith(color: onSurface(context, color)),
          ),
          Text(
            move,
            style: text.titleSmall?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          // Joy kam: maqsad aytilgan bo'lsa, davomini doskada ko'radi.
          if (hasIdeas)
            ideas
          else
            for (final step in steps) Text('→ $step', style: style),
          if (note != null) Text(note, style: style),
        ],
      ),
    );
  }
}

/// Matn va o'ng tomonida bitta amal tugmasi.
class _WithAction extends StatelessWidget {
  const _WithAction({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
    required this.child,
  });

  final IconData icon;
  final String tooltip;
  final Color? color;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: child),
      if (onPressed != null) ...[
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: tooltip,
          style: IconButton.styleFrom(
            minimumSize: const Size.square(48),
            backgroundColor: color ?? Theme.of(context).colorScheme.tertiary,
            foregroundColor: color == null
                ? Theme.of(context).colorScheme.onTertiary
                : Colors.white,
          ),
          onPressed: onPressed,
          icon: Icon(icon),
        ),
      ],
    ],
  );
}
