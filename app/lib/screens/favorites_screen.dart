import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../theme.dart';
import '../widgets/game_list.dart';

/// Yulduzcha bilan belgilangan o'yinlar.
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({
    super.key,
    required this.services,
    required this.user,
  });

  final AppServices services;
  final LichessUser user;

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    final store = widget.services.store;
    store.loadSummaries(store.favorites.map((g) => g.id));
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.services.store;
    return Scaffold(
      appBar: AppBar(title: const Text("Sevimli o'yinlar")),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => store.favorites.isEmpty
              ? _buildEmpty(context)
              : GameList(
                  games: [...store.favorites]
                    ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
                  user: widget.user,
                  services: widget.services,
                ),
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Column(
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: pine,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: const Icon(Icons.star_rounded, size: 64, color: gold),
              ),
              const SizedBox(height: 20),
              Text(
                "Hali sevimli o'yin yo'q",
                textAlign: TextAlign.center,
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                "O'yin yonidagi yulduzchani bosing. O'yin shu yerda turadi, "
                "eski tahlillar tozalanganda ham tahlili o'chmaydi.",
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text("O'yin tanlash"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
