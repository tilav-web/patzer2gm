import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme.dart';

/// Har bir oynaning asosi: mavzu, matnlar va sahifalar.
///
/// Esc hamma joyda "ortga" tugmasidek ishlaydi.
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.home, this.onClose});

  final Widget home;

  /// Birinchi sahifada Esc bosilganda oynani yopadi. Asosiy oynada `null`:
  /// ilova Esc bilan yopilib qolmasin.
  final VoidCallback? onClose;

  /// Oldingi sahifaga qaytadi yoki o'yin oynasini yopadi.
  static void goBack(BuildContext context) =>
      context.findAncestorStateOfType<_AppShellState>()?._goBack();

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _navigator = GlobalKey<NavigatorState>();

  Future<void> _goBack() async {
    final handled = await _navigator.currentState?.maybePop() ?? false;
    if (!handled && mounted) widget.onClose?.call();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Patzer2GM',
    navigatorKey: _navigator,
    builder: (_, child) => StringsScope(
      strings: const Strings(),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(
            LogicalKeyboardKey.escape,
            includeRepeats: false,
          ): _goBack,
        },
        child: child!,
      ),
    ),
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: widget.home,
  );
}
