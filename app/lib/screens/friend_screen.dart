import 'dart:async';
import 'dart:math' as math;

import 'package:analysis_core/analysis_core.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../app_store.dart';
import '../friend.dart';
import '../friend_studies.dart';
import '../game_analysis.dart';
import '../l10n/strings.dart';
import '../theme.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/mistake_charts.dart';
import '../widgets/section_card.dart';
import '../widgets/study_progress.dart';
import 'coach_screen.dart';

/// Bitta do'st: uning uslubidagi raqib bilan o'yin va zaif joylari.
class FriendScreen extends StatefulWidget {
  const FriendScreen({
    super.key,
    required this.services,
    required this.profile,
  });

  final AppServices services;
  final ChessProfile profile;

  @override
  State<FriendScreen> createState() => _FriendScreenState();
}

class _FriendScreenState extends State<FriendScreen> {
  /// `null`: farqi yo'q.
  Side? _side = Side.white;
  bool _warns = true;
  bool _refreshing = false;

  Map<String, String>? _names;

  /// Shu o'yinlar bo'yicha hisoblangan.
  List<ChessGame>? _counted;
  OpeningStats? _openings;

  AppStore get _store => widget.services.store;
  FriendStudies get _studies => widget.services.friends;

  @override
  void initState() {
    super.initState();
    unawaited(_loadNames());
  }

  Future<void> _loadNames() async {
    final names = await loadOpeningNames();
    if (mounted) setState(() => _names = names);
  }

  OpeningStats? _openingsOf(Friend friend) {
    final names = _names;
    if (names == null || identical(_counted, friend.games)) return _openings;
    _counted = friend.games;
    return _openings = OpeningStats(
      games: friend.games,
      sideOf: (game) => game.sideOf(friend.profile.username),
      names: names,
      analysed: MistakeStats(games: const [], mistakes: const []),
    );
  }

  Future<void> _start({Side? side, List<GameStep>? from}) async {
    final unfinished = _store.friendGame(widget.profile);
    if (!await confirmNewGame(context, unfinished: unfinished) || !mounted) {
      return;
    }
    _openGame(
      CoachGame(
        side:
            side ??
            _side ??
            (math.Random().nextBool() ? Side.white : Side.black),
        start: from,
        friend: widget.profile,
        warns: _warns,
      ),
    );
  }

  void _openGame(CoachGame game) =>
      openFriendGame(context, services: widget.services, game: game);

  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    String? error;
    final strings = context.strings;
    try {
      await _studies.fetch(widget.profile);
    } on Object catch (e) {
      error = e is NoGamesException
          ? strings.noFriendGames
          : strings.networkError(e, widget.profile.site);
    }
    if (!mounted) return;
    setState(() => _refreshing = false);
    if (error == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
  }

  Future<void> _remove(Friend friend) async {
    final strings = context.strings;
    final accepted = await confirm(
      context,
      title: strings.removeFriendTitle(friend.profile.username),
      text: strings.removeFriendText,
      action: strings.delete,
    );
    if (!accepted || !mounted) return;
    Navigator.of(context).pop();
    await _studies.remove(friend);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_store, _studies]),
    builder: (context, _) {
      final strings = context.strings;
      final friend = _store.friend(widget.profile.id);
      return Scaffold(
        appBar: AppBar(
          title: Text(strings.friendStyle(widget.profile.username)),
          actions: [
            if (friend != null) ...[
              IconButton(
                onPressed: _refreshing ? null : _refresh,
                tooltip: strings.refreshGames,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                onPressed: () => _remove(friend),
                tooltip: strings.removeFriend,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ],
        ),
        // O'chirilganda sahifa yopilguncha bir lahza bo'sh turadi.
        body: friend == null
            ? const SizedBox.shrink()
            : SafeArea(child: _buildBody(context, friend)),
      );
    },
  );

  Widget _buildBody(BuildContext context, Friend friend) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= wideBreakpoint;
      final left = [_buildPlay(context, friend), _buildLikeness(context)];
      final right = [
        ?_buildOpenings(context, friend),
        ..._buildMistakes(context, friend),
      ];
      return SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 1100 : 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildBasis(context, friend),
                const SizedBox(height: 12),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _column(left)),
                      const SizedBox(width: 12),
                      Expanded(child: _column(right)),
                    ],
                  )
                else
                  _column([...left, ...right]),
              ],
            ),
          ),
        ),
      );
    },
  );

  static Widget _column(List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: children,
  );

  Widget _buildBasis(BuildContext context, Friend friend) {
    final user = _store.user;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          context.strings.friendBasis(
            friend.games.length,
            user == null ? 0 : friend.gamesWith(user),
          ),
        ),
        StudyProgress(friend: friend, studies: _studies, explains: true),
      ],
    );
  }

  Widget _buildPlay(BuildContext context, Friend friend) {
    final strings = context.strings;
    final unfinished = _store.friendGame(friend.profile);
    final past = _store.coachGames(friend.profile).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (unfinished != null) ...[
              FilledButton(
                onPressed: () => _openGame(unfinished),
                child: Text(strings.resumeGame(unfinished.position.fullmoves)),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              strings.coachSide,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            SegmentedButton<Side?>(
              showSelectedIcon: false,
              segments: [
                for (final (side, label) in [
                  (Side.white, strings.whiteSide),
                  (Side.black, strings.blackSide),
                  (null, strings.randomSide),
                ])
                  ButtonSegment(
                    value: side,
                    label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
                  ),
              ],
              selected: {_side},
              onSelectionChanged: (chosen) =>
                  setState(() => _side = chosen.single),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(strings.coachWarns),
              subtitle: Text(strings.coachWarnsText),
              value: _warns,
              onChanged: (value) => setState(() => _warns = value),
            ),
            const SizedBox(height: 8),
            if (unfinished == null)
              FilledButton(onPressed: _start, child: Text(strings.startGame))
            else
              OutlinedButton(onPressed: _start, child: Text(strings.newGame)),
            if (past > 0)
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PastGamesScreen(
                      services: widget.services,
                      user: _store.user!,
                      friend: friend.profile,
                    ),
                  ),
                ),
                child: Text(strings.pastCoachGames(past)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildLikeness(BuildContext context) {
    final strings = context.strings;
    return SectionCard(
      title: strings.likenessTitle,
      child: Column(
        children: [
          for (final (icon, text) in [
            (Icons.menu_book_rounded, strings.likenessOpening),
            (Icons.speed_rounded, strings.likenessStrength),
            (Icons.help_outline_rounded, strings.likenessRest),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(text)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget? _buildOpenings(BuildContext context, Friend friend) {
    final stats = _openingsOf(friend);
    if (stats == null || stats.games < MistakeStats.reliableGames) return null;
    final strings = context.strings;
    final theme = Theme.of(context);
    final weakest = [
      for (final record in stats.weakest.take(3))
        if (openingStart(record, _names!) case final start?) (record, start),
    ];
    return SectionCard(
      title: strings.weakOpenings,
      hint: weakest.isEmpty ? null : strings.weakOpeningsHint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (weakest.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(strings.noWeakOpenings),
            ),
          for (final (record, start) in weakest)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          strings.weakOpening(
                            record.side,
                            record.games.length,
                            (record.score * 100).round(),
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: () =>
                        _start(side: record.side.opposite, from: start),
                    child: Text(strings.play),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Bundan kam yurishda xatolar ulushi tasodifiy bo'ladi.
  static const _minPhaseMoves = 60;

  List<Widget> _buildMistakes(BuildContext context, Friend friend) {
    final skill = friend.skill;
    if (skill == null || skill.samples < SkillStudy.reliableMoves) {
      return const [];
    }
    final strings = context.strings;
    final rates = {
      for (final phase in GamePhase.values)
        phase: switch (skill.phases[phase]) {
          (:final moves, :final mistakes) when moves >= _minPhaseMoves =>
            100 * mistakes / moves,
          _ => null,
        },
    };
    final worst = rates.values.nonNulls.fold(0.0, math.max);
    final kinds = skill.kinds.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.index.compareTo(b.key.index);
      });
    return [
      SectionCard(
        title: strings.phases,
        hint: strings.friendPhasesHint,
        child: Column(
          children: [
            for (final MapEntry(key: phase, value: rate) in rates.entries)
              BarRow(
                label: strings.phase(phase),
                value: rate == null
                    ? strings.littleData
                    : strings.perGame(rate),
                fraction: rate == null || worst == 0 ? 0 : rate / worst,
              ),
          ],
        ),
      ),
      if (kinds.isNotEmpty)
        SectionCard(
          title: strings.friendMistakes,
          hint: strings.friendMistakesBasis(skill.samples),
          child: Column(
            children: [
              for (final MapEntry(key: kind, value: count) in kinds)
                BarRow(
                  label: strings.coach.mistakeKind(kind),
                  value: '$count',
                  fraction: count / kinds.first.value,
                ),
            ],
          ),
        ),
    ];
  }
}
