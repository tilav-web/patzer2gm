import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../screens/training_screen.dart';
import '../theme.dart';
import 'game_board.dart';
import 'glyph_badge.dart';

/// Hali ishlanmagan yoki takrorlash vaqti kelgan xatolar, yangisidan
/// eskisiga. Ishlangani takrorlash kunigacha chiqmaydi. Doskada xato
/// yurishning o'zi, yonida kimga qarshi va qanday xato qilingani.
///
/// Slaydlar o'zi almashib turadi, foydalanuvchi qo'l tekkizsa to'xtaydi.
class MistakeSlider extends StatefulWidget {
  const MistakeSlider({super.key, required this.services});

  static const interval = Duration(seconds: 6);

  final AppServices services;

  @override
  State<MistakeSlider> createState() => _MistakeSliderState();
}

class _MistakeSliderState extends State<MistakeSlider> {
  static const _spacing = 12.0;

  /// Keng oynada bir nechta slayd yonma-yon turadi.
  static const _maxSlide = 440.0;

  PageController? _pages;
  late final _timer = Timer.periodic(MistakeSlider.interval, (_) => _advance());
  late List<Exercise> _mistakes = _load();
  int _index = 0;
  bool _touched = false;

  List<Exercise> _load() {
    final now = DateTime.now();
    return [
      for (final e in widget.services.store.exercises)
        if (e.isDue(now)) e,
    ];
  }

  @override
  void initState() {
    super.initState();
    _timer;
    widget.services.store.addListener(_onStoreChanged);
  }

  @override
  void dispose() {
    widget.services.store.removeListener(_onStoreChanged);
    _timer.cancel();
    _pages?.dispose();
    super.dispose();
  }

  /// Yangi xatolar boshiga qo'shilsa ham, ko'rilayotgan slayd joyida qoladi.
  void _onStoreChanged() {
    final current = _mistakes.elementAtOrNull(_index)?.id;
    final mistakes = _load();
    final found = mistakes.indexWhere((e) => e.id == current);
    final index = found >= 0
        ? found
        : math.max(0, math.min(_index, mistakes.length - 1));
    final moved = index != _index;
    setState(() {
      _mistakes = mistakes;
      _index = index;
      if (mistakes.isEmpty) {
        // Keyingi slaydlar boshidan boshlansin.
        final old = _pages;
        _pages = null;
        WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
      }
    });
    if (!moved) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (_pages?.hasClients ?? false)) _pages!.jumpToPage(index);
    });
  }

  /// Sahifa ko'rinib turgandagina: ustida o'yin ochiq bo'lsa, kutadi.
  void _advance() {
    if (_touched || _mistakes.length < 2) return;
    final media = MediaQuery.of(context);
    if (media.disableAnimations || media.accessibleNavigation) return;
    if (!TickerMode.valuesOf(context).enabled) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _go(1);
  }

  void _go(int step) {
    final pages = _pages;
    if (pages == null || !pages.hasClients) return;
    final position = pages.position;
    // Keng oynada oxirgi slaydlar birga ko'rinadi: undan nariga yo'l yo'q.
    final atEnd = position.pixels >= position.maxScrollExtent - 1;
    pages.animateToPage(
      step > 0 && atEnd ? 0 : _index + step,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeInOutCubic,
    );
  }

  void _goByHand(int step) {
    _touched = true;
    _go(step);
  }

  void _open(Exercise exercise) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          TrainingScreen(services: widget.services, exercises: [exercise]),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    if (_mistakes.isEmpty) {
      return _Empty(done: widget.services.store.exercises.isNotEmpty);
    }
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                strings.myMistakes,
                style: theme.textTheme.titleLarge,
              ),
            ),
            if (_mistakes.length > 1) ...[
              IconButton(
                tooltip: strings.previousMistake,
                onPressed: _index == 0 ? null : () => _goByHand(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Text(
                '${_index + 1} / ${_mistakes.length}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              IconButton(
                tooltip: strings.nextMistake,
                onPressed: () => _goByHand(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ],
        ),
        SizedBox(height: _mistakes.length > 1 ? 4 : 10),
        LayoutBuilder(builder: (context, box) => _buildPages(box.maxWidth)),
      ],
    );
  }

  Widget _buildPages(double width) {
    // Telefonda keyingi slaydning cheti ko'rinib turadi: surish mumkinligi
    // bilinadi.
    final slide = _mistakes.length == 1
        ? math.min(width, _maxSlide)
        : math.min(width * 0.93, _maxSlide);
    final fraction = math.min(1.0, (slide + _spacing) / width);
    if (_pages?.viewportFraction != fraction) {
      final old = _pages;
      _pages = PageController(viewportFraction: fraction, initialPage: _index);
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
    final board = math.min(200.0, slide * 0.46);
    final text = MediaQuery.textScalerOf(context).scale(172);
    return SizedBox(
      height: math.max(board, text) + 2 * _Slide.padding,
      child: Listener(
        onPointerDown: (_) => _touched = true,
        child: ScrollConfiguration(
          // Kompyuterda sichqoncha bilan ham suriladi.
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: PointerDeviceKind.values.toSet(),
            scrollbars: false,
          ),
          child: PageView.builder(
            controller: _pages,
            padEnds: false,
            clipBehavior: Clip.none,
            onPageChanged: (index) => setState(() => _index = index),
            itemCount: _mistakes.length,
            itemBuilder: (context, i) => Padding(
              padding: EdgeInsets.only(right: fraction < 1 ? _spacing : 0),
              child: _Slide(
                exercise: _mistakes[i],
                board: board,
                onTap: () => _open(_mistakes[i]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({
    required this.exercise,
    required this.board,
    required this.onTap,
  });

  static const padding = 12.0;

  final Exercise exercise;
  final double board;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final e = exercise;
    final glyph = e.review.glyph;
    final kind = e.review.reason?.kind;
    return Material(
      color: pine,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(padding),
          child: Row(
            children: [
              ExcludeSemantics(
                child: IgnorePointer(
                  child: StaticChessboard(
                    size: board,
                    orientation: e.side,
                    fen: e.fen,
                    settings: StaticChessboardSettings(
                      colorScheme: context.boardTheme.colors,
                      borderRadius: const BorderRadius.all(Radius.circular(8)),
                    ),
                    shapes: {
                      ?moveArrow(e.position, e.playedMove, playedMoveColor),
                      glyphShape(shownTarget(e.position, e.playedMove), glyph),
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.against(
                        e.opponent.isEmpty ? strings.unknownPlayer : e.opponent,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: cream,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      strings.day(e.playedAt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: creamMuted, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: Text(
                              kind == null
                                  ? strings.coach.glyphTitle(glyph)
                                  : strings.coach.mistakeKind(kind),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: gold,
                                fontSize: 16,
                                height: 1.2,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            strings.coach.describeMove(
                              e.position,
                              e.playedMove,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: cream,
                              fontSize: 13.5,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: gold,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        strings.findRightMove,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: pine,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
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

/// Hali birorta xato topilmagan yoki hammasi ishlab bo'lingan.
class _Empty extends StatelessWidget {
  const _Empty({required this.done});

  final bool done;

  @override
  Widget build(BuildContext context) => Material(
    color: pine,
    borderRadius: BorderRadius.circular(18),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Icon(
            done ? Icons.check_circle_rounded : Icons.track_changes_rounded,
            color: gold,
            size: 40,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.strings.myMistakes,
                  style: const TextStyle(
                    color: cream,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  done
                      ? context.strings.allMistakesDone
                      : context.strings.trainingCardEmpty,
                  style: const TextStyle(color: creamMuted, fontSize: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
