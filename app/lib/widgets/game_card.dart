import 'package:analysis_core/analysis_core.dart';
import 'package:chessground/chessground.dart';
import 'package:dartchess/dartchess.dart' show Side;
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

import '../app_store.dart';
import '../theme.dart';
import 'confirm_dialog.dart';
import 'favorite_button.dart';
import 'glyph_badge.dart';

/// Ro'yxatdagi bitta o'yin: tepada kim bilan va qanday tugagani, pastda
/// tahlil natijasi.
class GameCard extends StatelessWidget {
  const GameCard({
    super.key,
    required this.game,
    required this.side,
    required this.store,
    required this.onOpen,
    this.selected,
    this.showsYear = false,
  });

  /// Matn kattalashtirilmagandagi balandlik.
  static const height = 176.0;
  static const _footerHeight = 46.0;
  static const _boardSize = 92.0;

  final ChessGame game;

  /// Foydalanuvchi o'ynagan tomon.
  final Side side;
  final AppStore store;

  /// `null` bo'lsa, kartani bosib bo'lmaydi.
  final VoidCallback? onOpen;

  /// O'yinlar belgilanayotgan bo'lsa, shu o'yin belgilanganmi. Aks holda
  /// `null`.
  final bool? selected;

  /// Ro'yxat oylarga bo'linmagan bo'lsa, yil kartaning o'zida turadi.
  final bool showsYear;

  @override
  Widget build(BuildContext context) {
    final card = _buildCard(context);
    return onOpen == null ? Opacity(opacity: 0.45, child: card) : card;
  }

  Widget _buildCard(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      shape: selected == true
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: colors.tertiary, width: 2.5),
            )
          : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 12),
                child: Row(
                  children: [
                    if (game.lastFen case final fen?) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: StaticChessboard(
                          size: _boardSize,
                          orientation: side,
                          fen: fen,
                          settings: StaticChessboardSettings(
                            colorScheme: context.boardTheme.colors,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                    ],
                    Expanded(child: _buildInfo(context)),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: colors.outlineVariant),
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(_footerHeight),
              child: ListenableBuilder(
                listenable: store,
                builder: (context, _) => switch (store.summary(game.id)) {
                  null => _NotAnalysed(showsAction: selected == null),
                  final summary => _MyMoves(
                    summary.of(side),
                    onClear: selected != null
                        ? null
                        : () async {
                            if (await confirmClearAnalysis(context)) {
                              await store.deleteAnalyses([game.id]);
                            }
                          },
                  ),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfo(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final strings = context.strings;
    final colors = Theme.of(context).colorScheme;
    final opponent = side == Side.white ? game.black : game.white;
    final muted = text.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: strings.playerName(opponent),
                  children: [
                    if (opponent.rating case final rating?)
                      TextSpan(
                        text: ' ($rating)',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (selected case final selected?)
              Checkbox(
                value: selected,
                onChanged: onOpen == null ? null : (_) => onOpen!(),
              )
            else
              FavoriteButton(store: store, game: game),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Result(game: game, side: side),
              const SizedBox(height: 6),
              Text(
                [
                  if (game.speed.isNotEmpty) strings.speed(game.speed),
                  if (game.variant != 'standard') game.variant,
                  if (!game.rated) strings.unrated,
                  strings.moveCount((game.moves.length + 1) ~/ 2),
                  strings.day(game.createdAt, withYear: showsYear),
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: muted,
              ),
              if (game.openingName case final opening?)
                Text(
                  opening,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Natija rangli yorliqda, qanday tugagani yonida.
class _Result extends StatelessWidget {
  const _Result({required this.game, required this.side});

  final ChessGame game;
  final Side side;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).colorScheme;
    final neutral = (colors.surfaceContainerHighest, colors.onSurface);
    final (result, (background, foreground)) = switch (game.winner) {
      null when !game.wasPlayed => (context.strings.notPlayed, neutral),
      null => (context.strings.drawn, neutral),
      final winner when winner == side.name => (
        context.strings.won,
        dark
            ? (const Color(0xFF2F7D5B), Colors.white)
            : (const Color(0xFF1F6B4F), Colors.white),
      ),
      _ => (
        context.strings.lost,
        dark
            ? (const Color(0xFF7A2E2A), Colors.white)
            : (const Color(0xFFF9DAD4), const Color(0xFF8C1D18)),
      ),
    };
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            result,
            style: TextStyle(
              color: foreground,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (game.status != 'draw' && game.status.isNotEmpty) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              context.strings.gameStatus(game.status),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }
}

class _NotAnalysed extends StatelessWidget {
  const _NotAnalysed({required this.showsAction});

  final bool showsAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              context.strings.notAnalysed,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ),
          if (showsAction) ...[
            Text(
              context.strings.analyse,
              style: TextStyle(
                color: colors.secondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            Icon(Icons.chevron_right, size: 20, color: colors.secondary),
          ],
        ],
      ),
    );
  }
}

/// Tahlil qilingan o'yinda foydalanuvchining aniqligi va yurishlari soni.
class _MyMoves extends StatelessWidget {
  const _MyMoves(this.summary, {required this.onClear});

  static const _shown = [
    MoveGlyph.brilliant,
    MoveGlyph.great,
    MoveGlyph.best,
    MoveGlyph.miss,
    MoveGlyph.mistake,
    MoveGlyph.blunder,
  ];

  final SideSummary summary;

  /// `null` bo'lsa, menyu ko'rinmaydi.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox(width: 12),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            children: [
              if (summary.accuracy case final accuracy?) ...[
                _Accuracy(accuracy),
                const SizedBox(width: 16),
              ],
              for (final glyph in _shown)
                if (summary.count(glyph) case final count when count > 0) ...[
                  GlyphBadge(glyph, size: 20),
                  const SizedBox(width: 4),
                  Text(
                    '$count',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 12),
                ],
            ],
          ),
        ),
      ),
      if (onClear case final onClear?)
        PopupMenuButton<VoidCallback>(
          tooltip: context.strings.gameMenu,
          icon: Icon(
            Icons.more_vert,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          onSelected: (action) => action(),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: onClear,
              child: Text(context.strings.clearAnalysis),
            ),
          ],
        ),
    ],
  );
}

/// Aniqlik foizi va uni bir qarashda bildiradigan halqa.
class _Accuracy extends StatelessWidget {
  const _Accuracy(this.value);

  final double value;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.strings.yourAccuracy,
    child: Row(
      children: [
        SizedBox.square(
          dimension: 22,
          child: CircularProgressIndicator(
            value: value / 100,
            strokeWidth: 4,
            backgroundColor: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${value.round()}%',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}
