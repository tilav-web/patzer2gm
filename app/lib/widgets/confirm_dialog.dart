import 'package:material_ui/material_ui.dart';

import '../l10n/strings.dart';

/// Qaytarib bo'lmaydigan yoki muhim amaldan oldin so'raydi.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String text,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(context.strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<bool> confirmClearAnalysis(BuildContext context) => confirm(
  context,
  title: context.strings.clearAnalysisTitle,
  text: context.strings.clearAnalysisText,
  action: context.strings.delete,
);
