import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// Aylanadigan sahifa ustida "tepaga qaytish" tugmasi. Bir ekrandan ko'proq
/// pastga tushilganda ko'rinadi.
class TopButton extends StatefulWidget {
  const TopButton({super.key, required this.child});

  /// Tugma oxirgi qatorni to'smasligi uchun ro'yxat oxirida qoladigan joy.
  static const space = 72.0;

  final Widget child;

  @override
  State<TopButton> createState() => _TopButtonState();
}

class _TopButtonState extends State<TopButton> {
  ScrollPosition? _position;
  bool _visible = false;

  bool _update(Notification notification) {
    final (depth, context) = switch (notification) {
      final ScrollNotification n => (n.depth, n.context),
      final ScrollMetricsNotification n => (n.depth, n.context),
      _ => (-1, null),
    };
    if (depth != 0 || context == null) return false;
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || position.axis != Axis.vertical) return false;
    _position = position;
    final visible = position.pixels > position.viewportDimension;
    if (visible != _visible) setState(() => _visible = visible);
    return false;
  }

  void _goUp() {
    final position = _position;
    if (position == null) return;
    // Uzoqdan kelganda oradagi yuzlab karta behuda chizilmasin.
    final near = position.viewportDimension * 2;
    if (position.pixels > near) position.jumpTo(near);
    position.animateTo(
      0,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) => NotificationListener<Notification>(
    onNotification: _update,
    child: Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        Align(
          alignment: Alignment.bottomRight,
          child: SafeArea(
            minimum: const EdgeInsets.all(16),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: !_visible
                  ? null
                  : FloatingActionButton.small(
                      heroTag: null,
                      tooltip: context.strings.toTop,
                      onPressed: _goUp,
                      child: const Icon(Icons.arrow_upward),
                    ),
            ),
          ),
        ),
      ],
    ),
  );
}
