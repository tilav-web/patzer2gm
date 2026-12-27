import 'package:analysis_core/analysis_core.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../game_controller.dart';
import '../l10n/coach_strings.dart';
import '../l10n/strings.dart';
import 'coach_avatar.dart';
import 'coach_card.dart';
import 'glyph_badge.dart';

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
  PageController? _slides;

  /// Slaydlar soni o'lchamga bog'liq: ekran aylansa, qayta bo'linadi.
  List<int> _counts = const [];

  @override
  void dispose() {
    _slides?.dispose();
    super.dispose();
  }

  /// Variantni ko'rib qaytganda yoki ekran o'zgarganda o'sha bo'lim ochiq
  /// turadi.
  PageController _controllerFor(List<List<List<_Block>>> pages, int selected) {
    final counts = [for (final page in pages) page.length];
    if (_slides == null || !listEquals(counts, _counts)) {
      final old = _slides;
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
      _counts = counts;
      _slides = PageController(initialPage: _firstSlide(selected));
    }
    return _slides!;
  }

  int _firstSlide(int page) =>
      _counts.take(page).fold(0, (sum, count) => sum + count);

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
              child: LayoutBuilder(
                builder: (context, box) {
                  final contents = [
                    for (final page in pages)
                      _contentOf(
                        context,
                        c,
                        page,
                        onVideo: widget.onVideo,
                        onPlay: widget.onPlay,
                      ),
                  ];
                  final slides = [
                    for (final content in contents)
                      _paginate(context, content, box.biggest),
                  ];
                  final controller = _controllerFor(slides, selected);
                  return PageView(
                    key: ObjectKey(controller),
                    controller: controller,
                    onPageChanged: (i) {
                      var page = 0;
                      while (i >= _firstSlide(page + 1)) {
                        page++;
                      }
                      c.showPage(pages[page]);
                    },
                    children: [
                      for (final (page, content) in contents.indexed)
                        for (final (i, blocks) in slides[page].indexed)
                          _Slide(
                            blocks: blocks,
                            action: content.action,
                            index: i,
                            count: slides[page].length,
                          ),
                    ],
                  );
                },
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
                        onTap: () => _slides?.animateToPage(
                          _firstSlide(i),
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

/// Bitta gap yoki sarlavha. Sig'masa, gaplari keyingi slaydga o'tadi.
class _Block {
  const _Block(this.text, this.style, {this.icon, this.color});

  final String text;
  final TextStyle? style;
  final IconData? icon;
  final Color? color;

  static const iconSpace = 26.0;
  static const gap = 4.0;

  _Block withText(String text) => _Block(text, style, icon: icon, color: color);
}

typedef _Action = ({
  IconData icon,
  String tooltip,
  Color? color,
  VoidCallback onPressed,
});

typedef _Content = ({List<_Block> blocks, _Action? action});

/// Bo'limda aytiladigan hamma gap.
_Content _contentOf(
  BuildContext context,
  GameController c,
  ReviewPage page, {
  required VoidCallback? onVideo,
  required VoidCallback? onPlay,
}) {
  final review = c.review!;
  final story = c.story;
  final strings = context.strings;
  final coach = strings.coach;
  final theme = Theme.of(context).textTheme;
  final mine = c.isMine(c.ply);
  final before = c.steps[c.ply - 1].position;
  final style = theme.bodyMedium?.copyWith(fontSize: 15, height: 1.32);

  _Block text(String value) => _Block(value, style);
  Iterable<_Block> ideas(Iterable<MoveIdea> ideas, bool byMe, Color color) =>
      ideas.map(
        (idea) => _Block(
          coach.idea(idea, mine: byMe),
          style,
          icon: Icons.lightbulb,
          color: onSurface(context, color),
        ),
      );
  _Content line({
    required String label,
    required String move,
    required Color color,
    required bool betterMove,
    required List<String> steps,
    required Iterable<_Block> ideas,
    String? note,
  }) => (
    blocks: [
      _Block(
        label,
        theme.labelMedium?.copyWith(color: onSurface(context, color)),
      ),
      _Block(
        move,
        theme.titleSmall?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
      ),
      ...ideas,
      for (final step in steps) text('→ $step'),
      if (note != null) text(note),
    ],
    action: (
      icon: Icons.play_arrow,
      tooltip: strings.playLine,
      color: color,
      onPressed: () => c.showLine(betterMove: betterMove),
    ),
  );

  switch (page) {
    case ReviewPage.what:
      final praised =
          review.glyph == MoveGlyph.brilliant ||
          review.glyph == MoveGlyph.great;
      return (
        blocks: [
          // Yozuvni o'qiy olmaydiganlarga yurish so'z bilan; kichik ekranda
          // uni belgili dona ko'rsatib turibdi.
          if (MediaQuery.heightOf(context) >= 740)
            _Block(
              strings.movedBy(describePly(context, c, c.ply), mine: mine),
              theme.bodySmall,
            ),
          text(
            coach.explanation(
              review,
              c.step,
              mine: mine,
              cause: story.cause,
              insight: c.mainInsight,
              chain: c.chain,
            ),
          ),
          ...ideas(c.ideas.take(1), mine, ideaColor),
        ],
        action: praised && onVideo != null
            ? (
                icon: Icons.movie_creation_outlined,
                tooltip: strings.makeVideo,
                color: null,
                onPressed: onVideo,
              )
            : null,
      );
    case ReviewPage.why:
      return (
        blocks: [
          if (story.cause case final cause?)
            text(coach.cause(cause, mine: mine)),
          for (final insight in c.whyInsights)
            text(coach.insight(insight, mine: mine)),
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
          ...ideas(c.ideas.skip(1), mine, ideaColor),
        ],
        action: null,
      );
    case ReviewPage.better:
      return line(
        label: strings.betterMove(mine: mine),
        move: coach.suggestMove(before, review.bestMove!),
        color: betterMoveColor,
        betterMove: true,
        steps: lineSteps(context, story.chance, mine: mine),
        ideas: ideas(c.betterIdeas, mine, betterMoveColor),
      );
    case ReviewPage.reply:
      final played = c.playedPly;
      return line(
        label: strings.bestReply(mine: !mine),
        move: coach.suggestMove(c.step.position, review.replyMove!),
        color: replyMoveColor,
        betterMove: false,
        steps: lineSteps(context, story.consequence, mine: !mine),
        ideas: ideas(c.replyIdeas, !mine, replyMoveColor),
        note: c.playedBestReply
            ? strings.playedBest
            : played != null && !mine
            ? strings.youPlayed(describePly(context, c, played))
            : null,
      );
    case ReviewPage.tip:
      return (
        blocks: [text(coach.mistakeAdvice(review.reason!.kind))],
        action: onPlay == null
            ? null
            : (
                icon: Icons.school_rounded,
                tooltip: strings.playFromHere,
                color: null,
                onPressed: onPlay,
              ),
      );
  }
}

const _actionSpace = 56.0;
const _dotsHeight = 12.0;

/// Gaplarni slaydlarga bo'ladi: har slayd surilmasdan to'liq ko'rinadi.
List<List<_Block>> _paginate(BuildContext context, _Content content, Size box) {
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  final base = DefaultTextStyle.of(context).style;
  final width = box.width - (content.action == null ? 0 : _actionSpace);
  double heightOf(_Block block) {
    final painter = TextPainter(
      text: TextSpan(text: block.text, style: base.merge(block.style)),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: width - (block.icon == null ? 0 : _Block.iconSpace));
    final height = painter.height;
    painter.dispose();
    return block.icon == null ? height : height + _Block.gap;
  }

  List<List<_Block>> split(double height) {
    final slides = <List<_Block>>[[]];
    var used = 0.0;
    for (final block in content.blocks) {
      bool fits(String text) => heightOf(block.withText(text)) <= height;
      var pending = '';
      void flush() {
        if (pending.isEmpty) return;
        final part = block.withText(pending);
        slides.last.add(part);
        used += heightOf(part);
        pending = '';
      }

      for (final part in _parts(block.text, fits)) {
        final longer = pending.isEmpty ? part : '$pending $part';
        if (used + heightOf(block.withText(longer)) <= height) {
          pending = longer;
          continue;
        }
        flush();
        if (slides.last.isNotEmpty) {
          slides.add([]);
          used = 0;
        }
        pending = part;
      }
      flush();
    }
    return slides;
  }

  final whole = split(box.height);
  return whole.length == 1 ? whole : split(box.height - _dotsHeight);
}

/// Avval gaplar, bitta gap ham sig'masa uning bo'laklari, keyin so'zlar.
List<String> _parts(String text, bool Function(String) fits) {
  var parts = text.split(RegExp(r'(?<=[.!?]) (?=\S)'));
  for (final separator in [RegExp('(?<=[,:;]) '), RegExp(' ')]) {
    parts = [
      for (final part in parts)
        if (fits(part)) part else ...part.split(separator),
    ];
  }
  return parts;
}

class _Slide extends StatelessWidget {
  const _Slide({
    required this.blocks,
    required this.action,
    required this.index,
    required this.count,
  });

  final List<_Block> blocks;
  final _Action? action;
  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final action = this.action;
    return Column(
      children: [
        Expanded(
          // Juda katta shriftda bitta so'z ham sig'masa, slayd suriladi.
          child: SingleChildScrollView(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final block in blocks) _buildBlock(block)],
                  ),
                ),
                if (action != null) ...[
                  const SizedBox(width: _actionSpace - 48),
                  IconButton.filled(
                    tooltip: action.tooltip,
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(48),
                      backgroundColor: action.color ?? scheme.tertiary,
                      foregroundColor: action.color == null
                          ? scheme.onTertiary
                          : Colors.white,
                    ),
                    onPressed: action.onPressed,
                    icon: Icon(action.icon),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (count > 1)
          Semantics(
            label: '${index + 1}/$count',
            child: SizedBox(
              height: _dotsHeight,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < count; i++)
                    Container(
                      width: i == index ? 16 : 6,
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: i == index
                            ? scheme.primary
                            : scheme.outlineVariant,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBlock(_Block block) {
    final text = Text(block.text, style: block.style);
    if (block.icon == null) return text;
    return Padding(
      padding: const EdgeInsets.only(top: _Block.gap),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(block.icon, size: 18, color: block.color),
          const SizedBox(width: _Block.iconSpace - 18),
          Expanded(child: text),
        ],
      ),
    );
  }
}
