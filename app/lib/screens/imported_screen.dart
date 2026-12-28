import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../l10n/strings.dart';
import '../remote/remote_config.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_page.dart';
import '../widgets/game_list.dart';
import '../widgets/selection_bar.dart';
import 'pgn_import_screen.dart';

/// PGN'dan qo'shilgan o'yinlar.
class ImportedScreen extends StatefulWidget {
  const ImportedScreen({super.key, required this.services, required this.user});

  final AppServices services;
  final ChessProfile user;

  @override
  State<ImportedScreen> createState() => _ImportedScreenState();
}

class _ImportedScreenState extends State<ImportedScreen> {
  late final _store = widget.services.store;

  /// O'chirish uchun belgilanganlar. Belgilash rejimida bo'lmasa `null`.
  Set<ChessGame>? _selected;

  @override
  void initState() {
    super.initState();
    _store.loadSummaries(_store.imported.map((g) => g.id));
  }

  /// O'chirib qo'yilsa ham, qo'shilgan o'yinlar shu yerda turaveradi.
  bool get _canAdd => widget.services.config.isOn(Feature.pgnImport);

  Future<void> _add() async {
    final added = await Navigator.of(context).push(
      MaterialPageRoute<int>(
        builder: (_) => PgnImportScreen(store: _store, user: widget.user),
      ),
    );
    if (added == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.strings.pgnAdded(added))));
  }

  Future<void> _remove() async {
    final ids = {for (final game in _selected!) game.id};
    final accepted = await confirm(
      context,
      title: context.strings.removeGamesTitle(ids.length),
      text: context.strings.removeGamesText,
      action: context.strings.delete,
    );
    if (!accepted) return;
    await _store.removeImported(ids);
    if (mounted) setState(() => _selected = null);
  }

  VoidCallback _toggleFor(ChessGame game) =>
      () => setState(() {
        if (!_selected!.remove(game)) _selected!.add(game);
      });

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final selected = _selected;
    return PopScope(
      canPop: selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _selected = null);
      },
      child: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final games = _store.imported;
          return Scaffold(
            appBar: AppBar(
              title: Text(strings.pgnGames),
              actions: [
                if (games.isNotEmpty && selected == null) ...[
                  IconButton(
                    tooltip: strings.delete,
                    onPressed: () => setState(() => _selected = {}),
                    icon: const Icon(Icons.delete_outline),
                  ),
                  if (_canAdd)
                    IconButton(
                      tooltip: strings.addPgn,
                      onPressed: _add,
                      icon: const Icon(Icons.add),
                    ),
                  const SizedBox(width: 4),
                ],
              ],
            ),
            bottomNavigationBar: selected == null
                ? null
                : SelectionBar(
                    title: strings.selectedCount(selected.length),
                    action: strings.delete,
                    onCancel: () => setState(() => _selected = null),
                    onAction: selected.isEmpty ? null : _remove,
                  ),
            body: SafeArea(
              child: games.isEmpty
                  ? EmptyPage(
                      icon: Icons.note_add_rounded,
                      title: _canAdd
                          ? strings.noPgnGamesTitle
                          : strings.featureOffTitle,
                      text: _canAdd
                          ? strings.noPgnGamesText
                          : strings.featureOffText,
                      action: _canAdd ? strings.addPgn : null,
                      onAction: _add,
                    )
                  : GameList(
                      games: games,
                      user: widget.user,
                      services: widget.services,
                      selected: selected,
                      onToggle: _toggleFor,
                    ),
            ),
          );
        },
      ),
    );
  }
}
