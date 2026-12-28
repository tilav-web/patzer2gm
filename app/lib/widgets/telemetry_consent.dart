import 'package:material_ui/material_ui.dart';

import '../l10n/language.dart';
import '../l10n/strings.dart';
import '../remote/telemetry.dart';
import 'open_link.dart';

/// Loyiha saytidagi maxfiylik sahifasi, foydalanuvchi tilida.
Uri privacyPolicy(AppLanguage language) =>
    Uri.https('patzer2gm.uz', '/privacy.html', {'lang': language.name});

/// Statistikaga rozilik so'raydi. Ikkala javob bir xil ko'rinadi.
Future<void> askTelemetryConsent(
  BuildContext context,
  Telemetry telemetry,
) async {
  final allowed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) {
      final strings = context.strings;
      return AlertDialog(
        scrollable: true,
        title: Text(strings.consentTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Text(strings.consentText),
            Text(strings.consentNever),
            Text(strings.consentLater),
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: () =>
                  openLink(context, privacyPolicy(telemetry.language)),
              child: Text(strings.privacyPolicy),
            ),
          ],
        ),
        actions: [
          Row(
            spacing: 12,
            children: [
              for (final (allowed, label) in [
                (false, strings.consentDecline),
                (true, strings.consentAccept),
              ])
                Expanded(
                  child: FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () => Navigator.of(context).pop(allowed),
                    child: Text(label, textAlign: TextAlign.center),
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
  // Tizimning "orqaga" tugmasi javob emas: keyingi safar yana so'raladi.
  if (allowed != null) await telemetry.choose(allowed: allowed);
}
