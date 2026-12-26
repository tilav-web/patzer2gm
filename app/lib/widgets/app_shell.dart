import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';
import '../theme.dart';

/// Har bir oynaning asosi: mavzu, matnlar va sahifalar.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Patzer2GM',
    builder: (_, child) =>
        StringsScope(strings: const Strings(), child: child!),
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    home: home,
  );
}
