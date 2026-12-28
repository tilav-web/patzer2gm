import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../news.dart';
import '../widgets/empty_page.dart';

/// Yangiliklar lentasi: admin yozgan postlar, yangisi tepada.
class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key, required this.news});

  final News news;

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  List<NewsPost>? _posts;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final posts = await widget.news.load();
      if (!mounted) return;
      widget.news.markRead(posts);
      setState(() {
        _posts = posts;
        _failed = false;
      });
    } on Exception {
      if (!mounted) return;
      setState(() => _failed = true);
      // Eski postlar ko'rinib turibdi, xato pastda aytiladi.
      if (_posts != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.strings.newsFailedText)));
      }
    }
  }

  void _retry() {
    setState(() => _failed = false);
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.strings.news)),
    body: SafeArea(child: _buildBody(context.strings)),
  );

  Widget _buildBody(Strings strings) {
    final posts = _posts;
    if (posts == null) {
      return _failed
          ? EmptyPage(
              icon: Icons.cloud_off,
              title: strings.newsFailed,
              text: strings.newsFailedText,
              action: strings.tryAgain,
              onAction: _retry,
            )
          : const Center(child: CircularProgressIndicator());
    }
    if (posts.isEmpty) {
      return EmptyPage(
        icon: Icons.campaign_outlined,
        title: strings.noNews,
        text: strings.noNewsText,
        action: strings.close,
        onAction: () => Navigator.of(context).pop(),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: posts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, index) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: _Watched(
              key: ValueKey(posts[index].id),
              onSeen: () => widget.news.seen(posts[index]),
              child: _PostCard(post: posts[index]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ichidagisi haqiqatan ko'rilganini biladi: kamida yarmi (uzun bo'lsa,
/// ekranning yarmicha qismi) bir soniyadan ko'p ekranda turishi kerak.
class _Watched extends StatefulWidget {
  const _Watched({super.key, required this.onSeen, required this.child});

  final VoidCallback onSeen;
  final Widget child;

  @override
  State<_Watched> createState() => _WatchedState();
}

class _WatchedState extends State<_Watched> {
  late final Timer _timer;
  bool _wasVisible = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final visible = _isVisible;
      if (visible && _wasVisible) {
        timer.cancel();
        widget.onSeen();
      }
      _wasVisible = visible;
    });
  }

  bool get _isVisible {
    // Ilova fonda yoki ustida boshqa sahifa turibdi.
    if (!WidgetsBinding.instance.framesEnabled) return false;
    if (ModalRoute.of(context)?.isCurrent == false) return false;
    final card = context.findRenderObject();
    final list = Scrollable.of(context).context.findRenderObject();
    if (card is! RenderBox || list is! RenderBox) return false;
    if (!card.hasSize || !list.hasSize) return false;
    final top = card.localToGlobal(Offset.zero, ancestor: list).dy;
    final bottom = top + card.size.height;
    final shown = min(bottom, list.size.height) - max(top, 0);
    return shown >= min(card.size.height, list.size.height) / 2;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post});

  final NewsPost post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (post.image case final image?)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: Image.network(
                image,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  post.title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SelectableText(post.text),
                Text(
                  context.strings.day(post.date),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
