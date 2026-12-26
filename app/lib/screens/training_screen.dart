import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../formatting.dart';
import '../plain_text.dart';
import '../theme.dart';
import '../training_controller.dart';
import '../widgets/game_board.dart';
import '../widgets/glyph_badge.dart';
import '../widgets/idea_text.dart';

/// Xatolar ustida mashg'ulot.
class TrainingScreen extends StatefulWidget {
  const TrainingScreen({super.key, required this.services, this.gameId});

  final AppServices services;

  /// Berilsa, faqat shu o'yin xatolari, muddatidan qat'i nazar.
  final String? gameId;

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  TrainingController? _controller;

  @override
  void initState() {
    super.initState();
    final store = widget.services.store;
    final exercises = widget.gameId == null
        ? store.dueExercises(DateTime.now())
        : store.exercisesOf(widget.gameId!);
    if (exercises.isNotEmpty) _controller = _session(exercises);
  }

  TrainingController _session(List<Exercise> exercises) => TrainingController(
    services: widget.services,
    exercises: exercises.take(TrainingController.sessionSize).toList(),
  );

  void _restart(List<Exercise> exercises) {
    final old = _controller;
    setState(() => _controller = _session(exercises));
    old?.dispose();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Xatolarim ustida mashq')),
      body: SafeArea(
        child: c == null
            ? _buildNothingDue()
            : ListenableBuilder(
                listenable: c,
                builder: (context, _) => c.phase == TrainingPhase.finished
                    ? _buildFinished(c)
                    : _Session(key: ObjectKey(c), controller: c),
              ),
      ),
    );
  }

  Widget _buildNothingDue() {
    final all = widget.services.store.exercises;
    if (all.isEmpty) {
      return _Message(
        icon: Icons.fitness_center,
        title: "Hali mashq yo'q",
        text:
            "O'yinlaringizdan birini tahlil qiling. Unda jiddiy xato topilsa, "
            "shu yerda mashq paydo bo'ladi: siz xato qilgan joyda to'g'ri "
            'yurishni topasiz.',
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text("O'yin tanlash"),
          ),
        ],
      );
    }
    final open = [
      for (final e in all)
        if (!e.isLearned) e,
    ];
    return _Message(
      icon: Icons.check_rounded,
      title: 'Bugungi mashqlar bajarildi',
      text: [
        "O'zlashtirildi: ${all.length - open.length} / ${all.length}.",
        _nextText(open),
      ].join(' '),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text("O'yinlarga qaytish"),
        ),
        OutlinedButton(
          onPressed: () => _restart(open.isEmpty ? all : open),
          child: const Text('Baribir mashq qilish'),
        ),
      ],
    );
  }

  Widget _buildFinished(TrainingController c) {
    final store = widget.services.store;
    final due = widget.gameId == null
        ? store.dueExercises(DateTime.now())
        : const <Exercise>[];
    final all = c.foundFirst == c.total;
    return _Message(
      icon: Icons.star_rounded,
      title: all ? "Zo'r! Hammasini topdingiz" : "Mashg'ulot tugadi",
      text:
          '${c.total} ta mashqdan ${c.foundFirst} tasini birinchi urinishda '
          'topdingiz. Ular ertaga va keyingi kunlarda yana chiqadi: shunda '
          'esda qoladi.',
      actions: [
        if (due.isNotEmpty)
          FilledButton(
            onPressed: () => _restart(due),
            child: Text('Davom etish (yana ${due.length} ta)'),
          ),
        due.isEmpty
            ? FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tugatish'),
              )
            : OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tugatish'),
              ),
      ],
    );
  }

  static String _nextText(List<Exercise> open) {
    final dates = [for (final e in open) ?e.due]..sort();
    if (dates.isEmpty) return "Yangi mashq uchun yana o'yin tahlil qiling.";
    final now = DateTime.now();
    final days = DateTime.utc(
      dates.first.year,
      dates.first.month,
      dates.first.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    return 'Keyingisi ${days <= 1 ? 'ertaga' : '$days kundan keyin'}.';
  }
}

class _Session extends StatefulWidget {
  const _Session({super.key, required this.controller});

  final TrainingController controller;

  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  late final _board = ChessboardController(game: _game());

  TrainingController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.addListener(_update);
  }

  @override
  void dispose() {
    _c.removeListener(_update);
    _board.dispose();
    super.dispose();
  }

  void _update() {
    if (_c.phase == TrainingPhase.finished) return;
    _board.updatePosition(_game());
  }

  GameData _game() {
    final (:position, :move) = _c.board;
    final solving = _c.phase == TrainingPhase.solving;
    return GameData(
      fen: position.fen,
      lastMove: move,
      playerSide: !solving
          ? PlayerSide.none
          : position.turn == Side.white
          ? PlayerSide.white
          : PlayerSide.black,
      sideToMove: position.turn,
      validMoves: solving ? makeLegalMoves(position) : const {},
      kingSquareInCheck: position.isCheck
          ? position.board.kingOf(position.turn)
          : null,
    );
  }

  Set<Shape> _shapes() {
    final e = _c.exercise;
    switch (_c.phase) {
      case TrainingPhase.solving:
        final best = e.bestMove;
        return {
          ?moveArrow(e.position, e.playedMove, playedMoveColor),
          if (_c.showsHint && best is NormalMove)
            Circle(color: betterMoveColor, orig: best.from),
        };
      case TrainingPhase.wrong:
        final verdict = _c.verdict;
        return {
          ?moveArrow(_c.board.position, verdict?.replyMove, replyMoveColor),
          glyphShape(_c.guess!.to, verdict?.glyph ?? MoveGlyph.inaccuracy),
        };
      case TrainingPhase.solved:
        // Variant o'ynalayotganda belgi xalaqit bermaydi.
        return _c.board.move == _c.guess
            ? {
                if (!_c.foundOther) ...ideaArrows(e.ideas),
                glyphShape(
                  _c.guess!.to,
                  _c.foundOther ? MoveGlyph.good : MoveGlyph.best,
                ),
              }
            : const {};
      case TrainingPhase.checking || TrainingPhase.finished:
        return const {};
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const padding = 12.0;
      final wide =
          box.maxWidth >= wideBreakpoint || box.maxWidth > box.maxHeight * 1.2;
      final panelWidth = (box.maxWidth * 0.38).clamp(280.0, 460.0);
      final size = wide
          ? math.min(
              box.maxWidth - panelWidth - 4 * padding,
              box.maxHeight - 2 * padding,
            )
          : math.min(box.maxWidth - 2 * padding, box.maxHeight * 0.58);
      final board = Chessboard(
        size: size,
        controller: _board,
        orientation: _c.exercise.side,
        onMove: (move, {viaDragAndDrop}) => _c.play(move),
        shapes: _shapes(),
        settings: const ChessboardSettings(
          colorScheme: boardColors,
          enablePremoves: false,
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      );
      final info = SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: _InfoCard(controller: _c),
      );
      final actions = _Actions(controller: _c);
      if (wide) {
        return Padding(
          padding: const EdgeInsets.all(padding),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              board,
              const SizedBox(width: 2 * padding),
              SizedBox(
                width: panelWidth,
                child: Column(
                  children: [
                    _Progress(controller: _c),
                    Expanded(child: info),
                    actions,
                  ],
                ),
              ),
            ],
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.fromLTRB(padding, padding, padding, 8),
        child: Column(
          children: [
            _Progress(controller: _c),
            const SizedBox(height: 10),
            board,
            Expanded(child: info),
            actions,
          ],
        ),
      );
    },
  );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final done = c.phase == TrainingPhase.solved ? c.number : c.number - 1;
    return Row(
      children: [
        Expanded(child: LinearProgressIndicator(value: done / c.count)),
        const SizedBox(width: 12),
        Text(
          '${c.number}/${c.count}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final e = c.exercise;
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final played = describeMove(e.position, e.playedMove);
    final best = describeMove(e.position, e.bestMove);
    final mistake = plainExplanation(
      e.review,
      _step(e, e.playedMove),
      mine: true,
    );
    final verdict = c.verdict;

    final (
      MoveGlyph? glyph,
      String title,
      List<Widget> body,
    ) = switch (c.phase) {
      TrainingPhase.solving => (
        null,
        c.isRepeat
            ? 'Yana bir bor urinib ko\'ring'
            : 'Yaxshiroq yurishni toping',
        [
          _PlayedMove(e.review.glyph, "O'yinda siz: $played"),
          if (c.showsHint) ...[
            const SizedBox(height: 8),
            Text(_hint(e), style: text.bodyLarge),
          ],
        ],
      ),
      TrainingPhase.checking => (
        null,
        'Tekshirilmoqda...',
        [const LinearProgressIndicator()],
      ),
      TrainingPhase.wrong => (
        verdict?.glyph ?? MoveGlyph.inaccuracy,
        c.guess == e.position.normalizeMove(e.playedMove)
            ? "Bu o'yindagi xatoning o'zi"
            : 'Bu yurish yaxshi emas',
        [
          Text(
            verdict == null
                ? 'Bundan kuchliroq yurish bor.'
                : plainExplanation(verdict, _step(e, c.guess!), mine: true),
            style: text.bodyLarge,
          ),
        ],
      ),
      TrainingPhase.solved || TrainingPhase.finished => (
        c.foundOther ? MoveGlyph.good : MoveGlyph.best,
        c.isRevealed
            ? "To'g'ri javob"
            : c.foundOther
            ? 'Bu ham yaxshi yurish!'
            : 'Barakalla, topdingiz!',
        [
          Text(
            c.foundOther ? 'Eng kuchlisi: $best.' : '$best.',
            style: text.bodyLarge,
          ),
          IdeaTexts(e.ideas, mine: true),
          const SizedBox(height: 10),
          _PlayedMove(e.review.glyph, "O'yinda: $played"),
          const SizedBox(height: 4),
          Text(mistake, style: text.bodyLarge),
        ],
      ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (glyph != null) ...[
                  GlyphBadge(glyph, size: 30),
                  const SizedBox(width: 10),
                ],
                Expanded(child: Text(title, style: text.titleLarge)),
              ],
            ),
            const SizedBox(height: 8),
            ...body,
            const SizedBox(height: 10),
            Text(
              [
                e.side == Side.white ? 'Siz oqlarda' : 'Siz qoralarda',
                if (e.opponent.isNotEmpty) 'raqib ${e.opponent}',
                formatDay(e.playedAt),
              ].join(' · '),
              style: text.bodySmall?.copyWith(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }

  static GameStep _step(Exercise e, Move move) => GameStep(
    position: e.position.playUnchecked(move),
    move: move,
    mover: e.side,
  );

  static String _hint(Exercise e) {
    final best = e.bestMove, score = e.before.first.score;
    final piece = best is NormalMove
        ? e.position.board.roleAt(best.from)
        : null;
    return [
      if (piece != null) 'Belgilangan donani yuring: ${pieceName(piece)}.',
      if (score.isMateFor(e.side)) 'Bu yerda mat bor!',
    ].join(' ');
  }
}

/// O'yindagi xato yurish va uning belgisi.
class _PlayedMove extends StatelessWidget {
  const _PlayedMove(this.glyph, this.text);

  final MoveGlyph glyph;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      GlyphBadge(glyph, size: 22),
      const SizedBox(width: 8),
      Expanded(
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    ],
  );
}

class _Actions extends StatelessWidget {
  const _Actions({required this.controller});

  final TrainingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final (secondary, primary) = switch (c.phase) {
      TrainingPhase.solving => (
        OutlinedButton(
          onPressed: c.reveal,
          child: const _Label("Javobni ko'rsat"),
        ),
        FilledButton(
          onPressed: c.showsHint ? null : c.showHint,
          child: const _Label('Maslahat'),
        ),
      ),
      TrainingPhase.checking || TrainingPhase.wrong => (
        OutlinedButton(
          onPressed: c.phase == TrainingPhase.wrong ? c.reveal : null,
          child: const _Label("Javobni ko'rsat"),
        ),
        FilledButton(
          onPressed: c.phase == TrainingPhase.wrong ? c.retry : null,
          child: const _Label('Qayta urinish'),
        ),
      ),
      TrainingPhase.solved || TrainingPhase.finished => (
        OutlinedButton(
          onPressed: c.isPlayingLine ? null : c.showLine,
          child: const _Label("Davomini ko'rsat"),
        ),
        FilledButton(
          onPressed: c.next,
          child: _Label(c.number == c.count ? 'Yakunlash' : 'Keyingi'),
        ),
      ),
    };
    return Row(
      children: [
        Expanded(child: secondary),
        const SizedBox(width: 10),
        Expanded(child: primary),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text));
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    required this.actions,
  });

  final IconData icon;
  final String title;
  final String text;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: pine,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Icon(icon, size: 60, color: gold),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            for (final action in actions)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SizedBox(width: double.infinity, child: action),
              ),
          ],
        ),
      ),
    ),
  );
}
