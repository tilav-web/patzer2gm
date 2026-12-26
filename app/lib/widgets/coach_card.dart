import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game_controller.dart';
import '../l10n/coach_strings.dart';
import '../l10n/strings.dart';
import '../screens/training_screen.dart';
import 'analysis_summary.dart';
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
      child = Text(
        controller.isRunning
            ? context.strings.moveComputing
            : _describe(context, controller, controller.ply),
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
String _describe(BuildContext context, GameController c, int ply) => context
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
      return Column(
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
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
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
        const SizedBox(height: 6),
        Text(_summary(context.strings, mine), style: text.bodyLarge),
        const SizedBox(height: 12),
        AnalysisSummary(summary),
        if (!controller.isRunning) _PracticeButton(controller),
      ],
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GlyphBadge(review.glyph, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.coach.glyphTitle(review.glyph),
                    style: text.titleMedium,
                  ),
                  Text(
                    strings.movedBy(_describe(context, c, ply), mine: mine),
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            if (after != null) ...[
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    strings.coach.advantage(Advantage.of(after, c.userSide)),
                    style: text.labelMedium,
                  ),
                  Text(
                    [?before?.text, after.text].join(' → '),
                    style: text.bodySmall,
                  ),
                ],
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Text(
          strings.coach.explanation(review, step, mine: mine),
          style: text.bodyLarge,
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
            color: betterMoveColor,
            onPressed: () => c.showLine(betterMove: true),
            ideas: IdeaTexts(
              c.betterIdeas,
              mine: mine,
              color: _onSurface(context, betterMoveColor),
            ),
          ),
        if (review.replyMove case final reply?)
          _LineTile(
            label: strings.bestReply(mine: !mine),
            move: strings.coach.suggestMove(step.position, reply),
            line: review.replyLine,
            color: replyMoveColor,
            note: c.playedBestReply ? strings.playedBest : null,
            onPressed: () => c.showLine(betterMove: false),
            ideas: IdeaTexts(
              c.replyIdeas,
              mine: !mine,
              color: _onSurface(context, replyMoveColor),
            ),
          ),
        // O'z yurishi kartaning tepasida yozilgan, tavsiya bilan bir xili esa
        // tavsiyaning o'zida: takrorlanmaydi.
        if (c.playedPly case final played? when !mine && !c.playedBestReply)
          _PlayedText(strings.youPlayed(_describe(context, c, played))),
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

/// Chiziq rangi karta ustida ham o'qiladigan qilib, qorong'ida ochroq.
Color _onSurface(BuildContext context, Color color) =>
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
    this.note,
  });

  final String label;
  final String move;

  /// Davomi shaxmat yozuvida.
  final String? line;
  final Color color;
  final VoidCallback onPressed;
  final Widget ideas;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = _onSurface(context, color);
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
                        if (line case final line?)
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
    final text = Theme.of(context).textTheme;
    final color = preview.isBetterMove ? betterMoveColor : replyMoveColor;
    final mine = controller.isMine(controller.ply);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          preview.isBetterMove
              ? context.strings.betterMove(mine: mine)
              : context.strings.bestReply(mine: !mine),
          style: text.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(context.strings.previewText),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: preview.index / (preview.steps.length - 1),
          color: color,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: controller.closePreview,
              icon: const Icon(Icons.undo),
              label: Text(context.strings.backToGame),
            ),
            OutlinedButton.icon(
              onPressed: controller.replayPreview,
              icon: const Icon(Icons.replay),
              label: Text(context.strings.replay),
            ),
          ],
        ),
      ],
    );
  }
}
