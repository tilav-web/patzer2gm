import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../widgets/game_list.dart';

/// Bitta debyutdagi o'yinlar.
class OpeningGamesScreen extends StatelessWidget {
  const OpeningGamesScreen({
    super.key,
    required this.services,
    required this.user,
    required this.record,
  });

  final AppServices services;
  final ChessProfile user;
  final OpeningRecord record;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(record.name)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: services.store,
        builder: (context, _) =>
            GameList(games: record.games, user: user, services: services),
      ),
    ),
  );
}
