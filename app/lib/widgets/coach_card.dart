import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../game_controller.dart';
import '../plain_text.dart';
import '../screens/training_screen.dart';
import 'analysis_summary.dart';
import 'glyph_badge.dart';
import 'idea_text.dart';

/// Joriy yurish izohi yoki o'yin boshida umumiy xulosa.
class CoachCard extends StatelessWidget {
  const CoachCard({
    super.key,
    required this.controller,
    required this.detailed,
  });

  final GameController controller;

  /// Baho, foiz va variantlar yozuvi ham ko'rsatiladi.
  final bool detailed;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (controller.preview case final preview?) {
      child = _PreviewInfo(controller: controller, preview: preview);
    } else if (controller.ply == 0) {
      child = _Overview(controller: controller, detailed: detailed);
    } else if (controller.review case final review?) {
      child = _Review(
        controller: controller,
        review: review,
        detailed: detailed,
      );
    } else {
      child = Text(
        controller.isRunning
            ? 'Bu yurish hali hisoblanmoqda...'
            : controller.describe(controller.ply),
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

class _Overview extends StatelessWidget {
  const _Overview({required this.controller, required this.detailed});

  final GameController controller;
  final bool detailed;

  String _summary(SideSummary mine) {
    final blunders = mine.count(MoveGlyph.blunder);
    final mistakes = mine.count(MoveGlyph.mistake) + mine.count(MoveGlyph.miss);
    final good =
        mine.count(MoveGlyph.brilliant) +
        mine.count(MoveGlyph.great) +
        mine.count(MoveGlyph.best) +
        mine.count(MoveGlyph.excellent);
    final errors = [
      if (blunders > 0) "$blunders ta qo'pol xato",
      if (mistakes > 0) '$mistakes ta xato',
    ].join(' va ');
    return errors.isEmpty
        ? "Zo'r o'yin! Katta xato qilmadingiz va $good ta kuchli yurish topdingiz."
        : 'Siz $good ta kuchli yurish topdingiz. $errors ham bor, '
              "ularni birga ko'rib chiqamiz.";
  }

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
          Text("O'yin", style: text.titleMedium),
          const SizedBox(height: 4),
          Text(
            controller.isRunning
                ? "Stockfish o'yiningizni ko'rib chiqmoqda. Kutmasdan yurishlarni "
                      "ko'rishni boshlashingiz mumkin."
                : "Yurishlarni pastdagi tugmalar bilan ko'rib chiqing.",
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
              child: Text("O'yiningiz aniqligi", style: text.titleMedium),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(_summary(mine), style: text.bodyLarge),
        if (detailed) ...[const SizedBox(height: 12), AnalysisSummary(summary)],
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
            label: Text('Xatolarni mashq qilish ($count)'),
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
    required this.detailed,
  });

  final GameController controller;
  final MoveReview review;
  final bool detailed;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ply = controller.ply;
    final step = controller.step;
    final mine = controller.isMine(ply);
    final before = controller.analysis?.scoreAt(ply - 1);
    final after = controller.analysis?.scoreAt(ply);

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
                  Text(review.glyph.title, style: text.titleMedium),
                  Text(
                    '${mine ? 'Siz' : 'Raqib'}: '
                    '${detailed ? step.san : controller.describe(ply)}',
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
            if (after != null)
              Text(
                detailed
                    ? '${before?.text} → ${after.text}'
                    : advantageText(after, controller.userSide),
                style: text.labelMedium,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          detailed
              ? review.explanation
              : plainExplanation(review, step, mine: mine),
          style: detailed ? text.bodyMedium : text.bodyLarge,
        ),
        if (controller.ideas case final ideas when ideas.isNotEmpty) ...[
          if (!mine)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text("Raqibning g'oyasi", style: text.titleSmall),
                if (controller.hasIdeaArrows)
                  TextButton.icon(
                    onPressed: controller.toggleIdeas,
                    icon: Icon(
                      controller.showsIdeas
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                    label: Text(
                      controller.showsIdeas ? 'Yashirish' : "Doskada ko'rsat",
                    ),
                  ),
              ],
            ),
          IdeaTexts(ideas, mine: mine),
        ],
        if (controller.playedPly case final played?)
          _LineText(
            played == ply ? 'Siz shunday yurdingiz' : "O'yinda siz yurdingiz",
            detailed
                ? controller.steps[played].san!
                : controller.describe(played),
            playedMoveColor,
          ),
        if (!detailed && mine && review.showsBetterMove)
          if (review.bestMove case final best?)
            _LineText(
              "Yaxshirog'i",
              describeMove(controller.steps[ply - 1].position, best),
              betterMoveColor,
            ),
        if (detailed) ...[
          if (review.showsBetterMove && review.bestLine != null)
            _LineText("Yaxshirog'i", review.bestLine!, betterMoveColor),
          if (review.replyLine != null)
            _LineText('Eng yaxshi javob', review.replyLine!, replyMoveColor),
        ],
        if (mine) IdeaTexts(controller.betterIdeas, mine: true),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (review.showsBetterMove && review.bestMove != null)
              _LineButton(
                label: "Yaxshirog'i",
                color: betterMoveColor,
                onPressed: () => controller.showLine(betterMove: true),
              ),
            if (review.replyMove != null)
              _LineButton(
                label: mine ? 'Raqib javobi' : 'Mening javobim',
                color: replyMoveColor,
                onPressed: () => controller.showLine(betterMove: false),
              ),
          ],
        ),
      ],
    );
  }
}

/// Doskadagi chiziq bilan bir xil rangli tugma: bosilsa, variant o'ynaladi.
class _LineButton extends StatelessWidget {
  const _LineButton({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 14),
    ),
    icon: const Icon(Icons.play_arrow),
    label: Text(label),
  );
}

class _LineText extends StatelessWidget {
  const _LineText(this.label, this.moves, this.color);

  final String label;
  final String moves;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              width: 14,
              height: 6,
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          TextSpan(text: moves),
        ],
      ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          preview.isBetterMove
              ? "Shunday yurish yaxshiroq bo'lardi"
              : "O'yin shunday davom etishi mumkin",
          style: text.titleMedium,
        ),
        const SizedBox(height: 4),
        const Text("Doskaga qarang: bu taxminiy variant, haqiqiy o'yin emas."),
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
              label: const Text("O'yinga qaytish"),
            ),
            OutlinedButton.icon(
              onPressed: controller.replayPreview,
              icon: const Icon(Icons.replay),
              label: const Text("Yana ko'rsat"),
            ),
          ],
        ),
      ],
    );
  }
}
