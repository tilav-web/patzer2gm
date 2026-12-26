import 'package:analysis_core/analysis_core.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import '../app_store.dart';
import '../friend.dart';
import '../friend_studies.dart';
import '../l10n/strings.dart';
import '../widgets/study_progress.dart';
import 'friend_screen.dart';

/// Uslubida o'ynaladigan do'stlar va yangisini qo'shish.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({
    super.key,
    required this.services,
    this.recent = const [],
  });

  final AppServices services;

  /// Foydalanuvchining oxirgi o'yinlari: tez-tez uchragan raqiblar taklif
  /// qilinadi.
  final List<ChessGame> recent;

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  static const _suggestions = 6;

  final _name = TextEditingController();
  late ChessSite _site = _store.user?.site ?? ChessSite.lichess;
  bool _loading = false;
  String? _error;

  AppStore get _store => widget.services.store;
  FriendStudies get _studies => widget.services.friends;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _add([String? name]) async {
    if (_loading) return;
    final strings = context.strings;
    final input = parseUsername(name ?? _name.text);
    if (input == null) {
      setState(() => _error = strings.usernameInvalid);
      return;
    }
    final site = name != null ? _store.user!.site : input.site ?? _site;
    setState(() {
      _site = site;
      _loading = true;
      _error = null;
    });
    try {
      final friend = await _studies.fetch(
        ChessProfile(site: site, username: input.username),
      );
      if (!mounted) return;
      _name.clear();
      setState(() => _loading = false);
      _open(friend);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is NoGamesException
            ? strings.noFriendGames
            : strings.networkError(e, site);
      });
    }
  }

  void _open(Friend friend) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          FriendScreen(services: widget.services, profile: friend.profile),
    ),
  );

  /// Kamida ikki marta uchragan, hali qo'shilmagan raqiblar.
  List<String> get _frequent {
    final user = _store.user;
    if (user == null) return const [];
    final counts = <String, int>{};
    for (final game in widget.recent) {
      if (!PlayerModel.accepts(game)) continue;
      final side = game.sideOf(user.username);
      final name = (side.name == 'white' ? game.black : game.white).name;
      if (name != null) counts[name] = (counts[name] ?? 0) + 1;
    }
    final names = [
      for (final MapEntry(key: name, value: count) in counts.entries)
        if (count > 1 &&
            _store.friend(ChessProfile(site: user.site, username: name).id) ==
                null)
          name,
    ]..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return names.take(_suggestions).toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.friendsTitle)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([_store, _studies]),
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: _buildContent(context),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _buildContent(BuildContext context) {
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    final friends = _store.friends;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(strings.friendsIntro, style: text.bodyLarge),
        for (final friend in friends) ...[
          const SizedBox(height: 12),
          _FriendTile(
            friend: friend,
            studies: _studies,
            user: _store.user,
            onTap: () => _open(friend),
          ),
        ],
        const SizedBox(height: 24),
        Text(strings.addFriend, style: text.titleMedium),
        const SizedBox(height: 10),
        if (friends.length >= AppStore.maxFriends)
          Text(strings.friendsFull(AppStore.maxFriends))
        else
          ..._buildForm(context),
      ],
    );
  }

  List<Widget> _buildForm(BuildContext context) {
    final strings = context.strings;
    final text = Theme.of(context).textTheme;
    final frequent = _frequent;
    return [
      SegmentedButton<ChessSite>(
        showSelectedIcon: false,
        segments: [
          for (final site in ChessSite.values)
            ButtonSegment(value: site, label: Text(site.title)),
        ],
        selected: {_site},
        onSelectionChanged: _loading
            ? null
            : (chosen) => setState(() {
                _site = chosen.single;
                _error = null;
              }),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _name,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.go,
        onSubmitted: (_) => _add(),
        decoration: InputDecoration(
          labelText: strings.usernameLabel(_site),
          prefixIcon: const Icon(Icons.person_search_outlined),
          errorText: _error,
          errorMaxLines: 3,
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _loading ? null : _add,
        child: Text(_loading ? strings.loading : strings.add),
      ),
      const SizedBox(height: 8),
      Text(strings.friendsPrivacy, style: text.bodySmall),
      if (frequent.isNotEmpty) ...[
        const SizedBox(height: 20),
        Text(strings.frequentOpponents, style: text.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in frequent)
              ActionChip(
                avatar: const Icon(Icons.person_add_alt, size: 18),
                label: Text(name),
                onPressed: _loading ? null : () => _add(name),
              ),
          ],
        ),
      ],
    ];
  }
}

class _FriendTile extends StatelessWidget {
  const _FriendTile({
    required this.friend,
    required this.studies,
    required this.user,
    required this.onTap,
  });

  final Friend friend;
  final FriendStudies studies;
  final ChessProfile? user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final theme = Theme.of(context);
    final mutual = user == null ? 0 : friend.gamesWith(user!);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                Icons.person_rounded,
                color: theme.colorScheme.secondary,
                size: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      friend.profile.username,
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${friend.profile.site.title} · '
                      '${strings.friendBasis(friend.games.length, mutual)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    StudyProgress(friend: friend, studies: studies),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: theme.colorScheme.secondary),
            ],
          ),
        ),
      ),
    );
  }
}
