import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../game_controller.dart';
import '../l10n/coach_strings.dart';
import '../l10n/strings.dart';
import '../screens/training_screen.dart';
import 'analysis_summary.dart';
import 'coach_avatar.dart';
import 'glyph_badge.dart';
import 'idea_text.dart';

/// Joriy yurish izohi yoki o'yin boshida umumiy xulosa.
class CoachCard extends StatelessWidget {
  const CoachCard({
    super.key,
    required this.controller,
    this.onVideo,
    this.onPlay,
  });

  final GameController controller;

  /// Zo'r yurishdan video yasash. `null` bo'lsa, tugma ko'rinmaydi.
  final VoidCallback? onVideo;

  /// O'z xatosidan oldingi joydan ustoz bilan o'ynash.
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (controller.preview case final preview?) {
      child = _PreviewInfo(controller: controller, preview: preview);
    } else if (controller.ply == 0) {
      child = _Overview(controller: controller);
    } else if (controller.review case final review?) {
      child = _Review(
        controller: controller,
        review: review,
        onVideo: onVideo,
        onPlay: onPlay,
      );
    } else {
      child = Row(
        children: [
          CoachAvatar(
            controller.isRunning ? CoachMood.thinking : CoachMood.calm,
            side: controller.userSide,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              controller.isRunning
                  ? context.strings.moveComputing
                  : describePly(context, controller, controller.ply),
            ),
          ),
        ],
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}

/// [ply] yurishi so'z bilan.
String describePly(BuildContext context, GameController c, int ply) => context
    .strings
    .coach
    .describeMove(c.steps[ply - 1].position, c.steps[ply].move!);

class _Overview extends StatelessWidget {
  const _Overview({required this.controller});

  final GameController controller;

  String _summary(Strings strings, SideSummary mine) => strings.gameSummary(
    blunders: mine.count(MoveGlyph.blunder),
    mistakes: mine.count(MoveGlyph.mistake) + mine.count(MoveGlyph.miss),
    good:
        mine.count(MoveGlyph.brilliant) +
        mine.count(MoveGlyph.great) +
        mine.count(MoveGlyph.best) +
        mine.count(MoveGlyph.excellent),
  );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final summary = controller.analysis?.summary;
    final mine = summary?.of(controller.userSide);
    final accuracy = mine?.accuracy;
    if (summary == null || mine == null || accuracy == null) {
      return Row(
        children: [
          CoachAvatar(
            controller.isRunning ? CoachMood.thinking : CoachMood.calm,
            side: controller.userSide,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.strings.game, style: text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  controller.isRunning
                      ? context.strings.overviewRunning
                      : context.strings.overviewIdle,
                ),
              ],
            ),
          ),
        ],
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final blunders = mine.count(MoveGlyph.blunder);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CoachAvatar(
              blunders == 0 ? CoachMood.proud : CoachMood.happy,
              side: controller.userSide,
            ),
            const SizedBox(width: 12),
            Text(
              '${accuracy.round()}%',
              style: text.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                context.strings.yourAccuracy,
                style: text.titleMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        CoachBubble(
          color: scheme.primaryContainer.withValues(alpha: 0.5),
          child: Text(_summary(context.strings, mine), style: text.bodyLarge),
        ),
        if (controller.turningPly case final ply? when !controller.isRunning)
          _TurningPoint(controller: controller, ply: ply),
        const SizedBox(height: 12),
        AnalysisSummary(summary),
        if (!controller.isRunning) _PracticeButton(controller),
      ],
    );
  }
}

/// O'yin taqdirini o'zgartirgan yurish, bosilsa o'sha joyga o'tadi.
class _TurningPoint extends StatelessWidget {
  const _TurningPoint({required this.controller, required this.ply});

  final GameController controller;
  final int ply;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final number = c.steps[ply - 1].position.fullmoves;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => c.goTo(ply),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                GlyphBadge(c.analysis!.reviews[ply]!.glyph, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings.turningPoint, style: text.titleSmall),
                      Text(
                        '${strings.moveNumber(number)} · '
                        '${strings.movedBy(describePly(context, c, ply), mine: c.isMine(ply))}',
                        style: text.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shu o'yindagi xatolar mashqi. Mashqlar tahlil saqlangach paydo bo'ladi.
class _PracticeButton extends StatelessWidget {
  const _PracticeButton(this.controller);

  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final services = controller.services;
    final id = controller.game.id;
    return ListenableBuilder(
      listenable: services.store,
      builder: (context, _) {
        final count = services.store.exercisesOf(id).length;
        if (count == 0) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: OutlinedButton.icon(
            onPressed: () async {
              await controller.releaseEngine();
              if (!context.mounted) return;
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      TrainingScreen(services: services, gameId: id),
                ),
              );
            },
            icon: const Icon(Icons.fitness_center),
            label: Text(context.strings.practiceMistakes(count)),
          ),
        );
      },
    );
  }
}

class _Review extends StatelessWidget {
  const _Review({
    required this.controller,
    required this.review,
    required this.onVideo,
    required this.onPlay,
  });

  final GameController controller;
  final MoveReview review;
  final VoidCallback? onVideo;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final c = controller;
    final ply = c.ply;
    final step = c.step;
    final strings = context.strings;
    final mine = c.isMine(ply);
    final before = c.analysis?.scoreAt(ply - 1);
    final after = c.analysis?.scoreAt(ply);

    final story = c.story;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CoachAvatar(
              CoachMood.of(review.glyph, mine: mine),
              side: c.userSide,
              moment: ply,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GlyphBadge(review.glyph, size: 24),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.coach.glyphTitle(review.glyph),
                          style: text.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.movedBy(describePly(context, c, ply), mine: mine),
                    style: text.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        CoachBubble(
          color: glyphColor(review.glyph).withValues(alpha: 0.13),
          child: Text(
            strings.coach.explanation(
              review,
              step,
              mine: mine,
              cause: story.cause,
              insight: c.mainInsight,
              chain: c.chain,
            ),
            style: text.bodyLarge,
          ),
        ),
        if (after != null)
          WinChance(
            before: before == null ? null : winChance(before, c.userSide),
            after: winChance(after, c.userSide),
          ),
        if (story.cause case final cause?)
          _Fact(
            icon: Icons.search,
            title: strings.whyTitle,
            text: strings.coach.cause(cause, mine: mine),
            shown: c.page == ReviewPage.why,
            onShow: () => c.showPage(
              c.page == ReviewPage.why ? ReviewPage.what : ReviewPage.why,
            ),
          ),
        for (final insight in c.whyInsights)
          _Fact(
            icon: Icons.search,
            title: strings.whyTitle,
            text: strings.coach.insight(insight, mine: mine),
          ),
        if (story.alternative case final alternative?)
          _Fact(
            icon: Icons.alt_route,
            title: strings.alternativeTitle,
            text: strings.coach.alternative(
              alternative,
              MoveFacts.of(c.steps[ply - 1].position, alternative.move),
              mine: mine,
            ),
          )
        else if (story.gained case final gap?)
          _Fact(
            icon: Icons.trending_up,
            title: strings.benefitTitle,
            text: strings.coach.gainedFactor(gap, mine: mine),
          ),
        if (c.ideas case final ideas when ideas.isNotEmpty) ...[
          if (!mine) ...[
            const SizedBox(height: 8),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(strings.opponentIdea, style: text.titleSmall),
                if (c.hasIdeaArrows)
                  TextButton.icon(
                    onPressed: c.toggleIdeas,
                    icon: Icon(
                      c.showsIdeas ? Icons.visibility_off : Icons.visibility,
                    ),
                    label: Text(
                      c.showsIdeas ? strings.hide : strings.showOnBoard,
                    ),
                  ),
              ],
            ),
          ],
          IdeaTexts(ideas, mine: mine),
        ],
        if (c.showsBetterMove)
          _LineTile(
            label: strings.betterMove(mine: mine),
            move: strings.coach.suggestMove(
              c.steps[ply - 1].position,
              review.bestMove!,
            ),
            line: review.bestLine,
            steps: lineSteps(context, story.chance, mine: mine),
            color: betterMoveColor,
            onPressed: () => c.showLine(betterMove: true),
            ideas: IdeaTexts(
              c.betterIdeas,
              mine: mine,
              color: onSurface(context, betterMoveColor),
            ),
          ),
        if (review.replyMove case final reply?)
          _LineTile(
            label: strings.bestReply(mine: !mine),
            move: strings.coach.suggestMove(step.position, reply),
            line: review.replyLine,
            steps: lineSteps(context, story.consequence, mine: !mine),
            color: replyMoveColor,
            note: c.playedBestReply ? strings.playedBest : null,
            onPressed: () => c.showLine(betterMove: false),
            ideas: IdeaTexts(
              c.replyIdeas,
              mine: !mine,
              color: onSurface(context, replyMoveColor),
            ),
          ),
        // O'z yurishi kartaning tepasida yozilgan, tavsiya bilan bir xili esa
        // tavsiyaning o'zida: takrorlanmaydi.
        if (c.playedPly case final played? when !mine && !c.playedBestReply)
          _PlayedText(strings.youPlayed(describePly(context, c, played))),
        if (c.pages.contains(ReviewPage.tip))
          _Tip(strings.coach.mistakeAdvice(review.reason!.kind)),
        if (onPlay != null && mine && review.glyph.isError) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onPlay,
            icon: const Icon(Icons.school_rounded),
            label: Text(strings.playFromHere),
          ),
        ],
        if (onVideo != null &&
            (review.glyph == MoveGlyph.brilliant ||
                review.glyph == MoveGlyph.great)) ...[
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: onVideo,
            icon: const Icon(Icons.movie_creation_outlined),
            label: Text(strings.makeVideo),
          ),
        ],
      ],
    );
  }
}

/// Variantning birinchi yurishdan keyingi qismi so'z bilan: birinchisi
/// sarlavhada yozilgan. [mine] variantni foydalanuvchi boshlashini bildiradi.
List<String> lineSteps(
  BuildContext context,
  List<StoryMove> line, {
  required bool mine,
}) => [
  for (final (i, step) in line.indexed.skip(1))
    context.strings.movedBy(
      context.strings.coach.suggestMove(step.before, step.move),
      mine: i.isEven == mine,
    ),
];

/// Majburiy mat ehtimol emas, aniq natija.
double winChance(Score score, Side side) => score.isMateFor(side)
    ? 100
    : score.isMateFor(side.opposite)
    ? 0
    : winPercent(score, side);

/// Yurishdan oldingi va keyingi yutish ehtimoli, foydalanuvchi uchun.
class WinChance extends StatelessWidget {
  const WinChance({
    super.key,
    required this.before,
    required this.after,
    this.compact = false,
  });

  final double? before;
  final double after;

  /// Bir qatorda, yozuvsiz: joy kam bo'lganda.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final was = before?.round(), now = after.round();
    final change = was == null ? 0 : now - was;
    final dark = theme.brightness == Brightness.dark;
    final color = change <= -5
        ? (dark ? const Color(0xFFFF9E8C) : const Color(0xFFB3261E))
        : change >= 5
        ? (dark ? const Color(0xFF8FD6A8) : const Color(0xFF2E7D32))
        : theme.colorScheme.onSurfaceVariant;
    final value = was == null || was == now ? '$now%' : '$was% → $now%';
    final bar = SizedBox(
      height: 8,
      width: double.infinity,
      child: CustomPaint(
        painter: _ChancePainter(
          before: (before ?? after) / 100,
          after: after / 100,
          track: theme.colorScheme.surfaceContainerHighest,
          fill: theme.colorScheme.primary,
          change: color,
        ),
      ),
    );
    final number = Text(value, style: text.titleSmall?.copyWith(color: color));
    if (compact) {
      return Tooltip(
        message: context.strings.winChance,
        child: Row(
          children: [
            Expanded(child: bar),
            const SizedBox(width: 10),
            number,
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(context.strings.winChance, style: text.labelLarge),
              ),
              const SizedBox(width: 8),
              number,
            ],
          ),
          const SizedBox(height: 6),
          bar,
        ],
      ),
    );
  }
}

/// Qolgan imkoniyat to'q, yo'qotilgan yoki qo'shilgan qismi alohida rangda.
class _ChancePainter extends CustomPainter {
  const _ChancePainter({
    required this.before,
    required this.after,
    required this.track,
    required this.fill,
    required this.change,
  });

  final double before;
  final double after;
  final Color track;
  final Color fill;
  final Color change;

  @override
  void paint(Canvas canvas, Size size) {
    final low = size.width * (before < after ? before : after);
    final high = size.width * (before < after ? after : before);
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
    );
    void bar(double from, double to, Color color) => canvas.drawRect(
      Rect.fromLTRB(from, 0, to, size.height),
      Paint()..color = color,
    );
    bar(0, size.width, track);
    bar(0, low, fill);
    bar(low, high, change.withValues(alpha: before > after ? 0.55 : 1));
  }

  @override
  bool shouldRepaint(_ChancePainter old) =>
      old.before != before ||
      old.after != after ||
      old.fill != fill ||
      old.change != change;
}

/// Bitta dalil: savol va unga doskadan topilgan javob.
class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.title,
    required this.text,
    this.shown = false,
    this.onShow,
  });

  final IconData icon;
  final String title;
  final String text;

  /// Dalil hozir doskada chizilganmi.
  final bool shown;
  final VoidCallback? onShow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(text, style: theme.textTheme.bodyLarge),
              ],
            ),
          ),
          if (onShow != null)
            IconButton(
              tooltip: shown
                  ? context.strings.hide
                  : context.strings.showOnBoard,
              onPressed: onShow,
              icon: Icon(shown ? Icons.visibility_off : Icons.visibility),
            ),
        ],
      ),
    );
  }
}

/// Shu turdagi xatoni takrorlamaslik uchun qoida.
class _Tip extends StatelessWidget {
  const _Tip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.bookmark, size: 22, color: scheme.onSecondaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.strings.rememberTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Chiziq rangi karta ustida ham o'qiladigan qilib, qorong'ida ochroq.
Color onSurface(BuildContext context, Color color) =>
    Theme.of(context).brightness == Brightness.dark
    ? Color.lerp(color, Colors.white, 0.45)!
    : color;

/// Bitta variant: kimning yurishi, nima yurish va davomi. Rangi doskadagi
/// chiziqniki, bosilsa doskada o'ynaladi.
class _LineTile extends StatelessWidget {
  const _LineTile({
    required this.label,
    required this.move,
    required this.line,
    required this.color,
    required this.onPressed,
    required this.ideas,
    this.steps = const [],
    this.note,
  });

  final String label;
  final String move;

  /// Natijagacha bo'lgan keyingi yurishlar so'z bilan.
  final List<String> steps;

  /// Davomi shaxmat yozuvida: natijasi yaqin va aniq bo'lmaganda.
  final String? line;
  final Color color;
  final VoidCallback onPressed;
  final Widget ideas;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = onSurface(context, color);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Tooltip(
        message: context.strings.playLine,
        waitDuration: const Duration(milliseconds: 600),
        child: Material(
          color: color.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: accent.withValues(alpha: 0.5)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: text.labelMedium?.copyWith(color: accent),
                        ),
                        const SizedBox(height: 2),
                        Text(move, style: text.titleMedium),
                        if (steps.isNotEmpty)
                          for (final step in steps)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('→ ', style: text.bodyMedium),
                                  Expanded(
                                    child: Text(step, style: text.bodyMedium),
                                  ),
                                ],
                              ),
                            )
                        else if (line case final line?)
                          Text(line, style: text.bodySmall),
                        if (note case final note?)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(
                              children: [
                                Icon(Icons.check, size: 18, color: accent),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(note, style: text.bodyMedium),
                                ),
                              ],
                            ),
                          ),
                        ideas,
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.play_arrow, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Foydalanuvchi aslida qilgan yurish, doskadagi to'q sariq chiziq kaliti bilan.
class _PlayedText extends StatelessWidget {
  const _PlayedText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Container(
          width: 14,
          height: 6,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: playedMoveColor,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

class _PreviewInfo extends StatelessWidget {
  const _PreviewInfo({required this.controller, required this.preview});

  final GameController controller;
  final LinePreview preview;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings, coach = strings.coach;
    final text = Theme.of(context).textTheme;
    final LinePreview(:line, :index, :step) = preview;
    final mine = step.mover == controller.userSide;
    final all = line.ideas(index);
    // Qaytarib olishda asosiy gap shu, oxirgi qadamda esa natija.
    final ideas = [
      ...all.where((i) => i.kind == IdeaKind.recapture),
      ...all.where((i) => i.kind != IdeaKind.recapture),
    ].take(preview.isFinished ? 1 : 2).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                index > preview.first
                    ? strings.bestContinuation(mine: mine)
                    : preview.isBetterMove
                    ? strings.betterMove(mine: mine)
                    : strings.bestReply(mine: mine),
                style: text.labelLarge?.copyWith(
                  color: onSurface(
                    context,
                    index.isEven ? betterMoveColor : replyMoveColor,
                  ),
                ),
              ),
            ),
            Text(
              '${preview.number} / ${preview.count}',
              style: text.labelLarge,
            ),
            IconButton(
              onPressed: controller.closePreview,
              tooltip: strings.backToGame,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
        Text(
          strings.movedBy(
            coach.suggestMove(preview.before, step.move!),
            mine: mine,
          ),
          style: text.titleMedium,
        ),
        if (ideas.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(strings.noClearIdea, style: text.bodyLarge),
          ),
        for (final idea in ideas)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(coach.idea(idea, mine: mine), style: text.bodyLarge),
          ),
        if (preview.isFinished) ...[
          const SizedBox(height: 8),
          Text(
            coach.lineResult(
              line,
              // Javob variantida yurgan tomon, aks holda raqibi yo'qotadi.
              mine: controller.isMine(controller.ply) != preview.isBetterMove,
              isBetter: controller.isPreviewGood,
            ),
            style: text.titleSmall,
          ),
        ],
        if (preview.number == 1 && !preview.isFinished) ...[
          const SizedBox(height: 8),
          Text(strings.previewText, style: text.bodySmall),
        ],
      ],
    );
  }
}
