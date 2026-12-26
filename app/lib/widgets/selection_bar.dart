import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// O'yinlar belgilanayotganda ekran pastida turadi.
class SelectionBar extends StatelessWidget {
  const SelectionBar({
    super.key,
    required this.title,
    this.subtitle,
    required this.action,
    required this.onCancel,
    required this.onAction,
  });

  final String title;
  final String? subtitle;
  final String action;
  final VoidCallback onCancel;

  /// Hech narsa belgilanmagan bo'lsa `null`.
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerHigh,
      shape: Border(top: BorderSide(color: colors.outlineVariant)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              IconButton(
                tooltip: context.strings.cancel,
                onPressed: onCancel,
                icon: const Icon(Icons.close),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    if (subtitle case final subtitle?) Text(subtitle),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(onPressed: onAction, child: Text(action)),
            ],
          ),
        ),
      ),
    );
  }
}
