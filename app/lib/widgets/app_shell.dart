import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app_settings.dart';
import '../l10n/strings.dart';
import '../theme.dart';

/// Har bir oynaning asosi: mavzu, matnlar va sahifalar.
///
/// Esc hamma joyda "ortga" tugmasidek ishlaydi.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.settings,
    required this.home,
    this.navigatorKey,
    this.builder,
    this.onClose,
  });

  final AppSettings settings;

  final Widget home;

  /// Sahifani tashqaridan ochish kerak bo'lsa beriladi.
  final GlobalKey<NavigatorState>? navigatorKey;

  /// Hamma sahifalar ustidan nimadir ko'rsatish uchun.
  final Widget Function(Widget child)? builder;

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
  late final _navigator = widget.navigatorKey ?? GlobalKey<NavigatorState>();

  Future<void> _goBack() async {
    final handled = await _navigator.currentState?.maybePop() ?? false;
    if (!handled && mounted) widget.onClose?.call();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.settings,
    builder: (_, _) => _buildApp(widget.settings),
  );

  Widget _buildApp(AppSettings settings) => MaterialApp(
    title: 'Patzer2GM',
    navigatorKey: _navigator,
    builder: (_, child) => StringsScope(
      strings: settings.language.strings,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(
            LogicalKeyboardKey.escape,
            includeRepeats: false,
          ): _goBack,
        },
        child: Actions(
          actions: {
            // Telefonda Flutter klaviaturani o'zi yopmaydi: matn maydonidan
            // tashqariga tegilsa, biz yopamiz.
            EditableTextTapOutsideIntent:
                CallbackAction<EditableTextTapOutsideIntent>(
                  onInvoke: (intent) {
                    intent.focusNode.unfocus();
                    return null;
                  },
                ),
          },
          child: widget.builder?.call(child!) ?? child!,
        ),
      ),
    ),
    theme: buildTheme(Brightness.light, board: settings.board),
    darkTheme: buildTheme(Brightness.dark, board: settings.board),
    themeMode: settings.themeMode,
    home: widget.home,
  );
}
